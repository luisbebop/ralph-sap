# frozen_string_literal: true

module Fiscal
  module Nfe
    # AuthorizationWorkflowService handles the complete NFe lifecycle
    # from draft through authorization, cancellation, and event registration.
    #
    # This service orchestrates the entire NFe workflow:
    # 1. Validation of document data
    # 2. NFe key generation
    # 3. XML generation
    # 4. XML signing with A1 certificate
    # 5. Submission to SEFAZ for authorization
    # 6. Handling of synchronous and asynchronous responses
    # 7. Cancellation workflow with signed event
    # 8. Retry mechanism for transient failures
    #
    # Usage:
    #   service = Fiscal::Nfe::AuthorizationWorkflowService.new(fiscal_document)
    #   result = service.authorize
    #   result = service.cancel(reason: "Erro de digitacao nos dados do cliente")
    #   result = service.retry_authorization
    #
    class AuthorizationWorkflowService
      # Maximum time (in hours) after authorization that cancellation is allowed
      CANCELLATION_DEADLINE_HOURS = 24

      # Maximum retries for transient failures
      MAX_RETRIES = 3

      # Delay between retries (seconds)
      RETRY_DELAY = 5

      # Result struct for all operations
      Result = Struct.new(
        :success?,
        :status_code,
        :status_message,
        :protocol,
        :nfe_key,
        :errors,
        :warnings,
        keyword_init: true
      )

      # BatchResult for asynchronous processing
      BatchResult = Struct.new(
        :success?,
        :batch_received?,
        :receipt_number,
        :status_code,
        :status_message,
        :errors,
        keyword_init: true
      )

      def initialize(fiscal_document, environment: nil)
        @document = fiscal_document
        @company = fiscal_document.company
        @environment = environment || (@company.nfe_production? ? :producao : :homologacao)
        @errors = []
        @warnings = []
      end

      # Complete authorization workflow
      # Validates, generates XML, signs, and submits to SEFAZ
      def authorize
        return failure_result("Documento nao encontrado") if @document.nil?
        return failure_result("Documento ja autorizado") if @document.authorized?
        return failure_result("Documento cancelado") if @document.cancelled?

        # Step 1: Validate document can be sent
        validate_for_authorization
        return failure_result if @errors.any?

        # Step 2: Generate NFe key if not present
        generate_nfe_key unless @document.nfe_key.present?

        # Step 3: Generate XML if not present
        generate_xml unless @document.xml_content.present?
        return failure_result if @errors.any?

        # Step 4: Sign XML if not signed
        sign_xml unless @document.xml_signed.present?
        return failure_result if @errors.any?

        # Step 5: Submit to SEFAZ with retry logic
        submit_with_retry
      end

      # Retry authorization for documents that failed or are pending
      def retry_authorization
        return failure_result("Documento nao encontrado") if @document.nil?
        return failure_result("Documento ja autorizado") if @document.authorized?
        return failure_result("Documento cancelado") if @document.cancelled?

        if @document.sent_to_sefaz?
          # Try to query the result first
          query_authorization_result
        else
          # Re-attempt full authorization
          authorize
        end
      end

      # Cancel an authorized NFe
      def cancel(reason:)
        return failure_result("Documento nao encontrado") if @document.nil?
        return failure_result("NFe ja foi cancelada") if @document.cancelled?
        return failure_result("NFe deve estar autorizada para cancelar") unless @document.authorized?

        # Validate cancellation reason
        validate_cancellation_reason(reason)
        return failure_result if @errors.any?

        # Check cancellation deadline
        check_cancellation_deadline
        return failure_result if @errors.any?

        # Build and sign cancellation event
        event_xml = build_signed_cancellation_event(reason)
        return failure_result if @errors.any?

        # Submit cancellation to SEFAZ
        submit_cancellation(event_xml, reason)
      end

      # Query authorization result for asynchronous processing
      def query_authorization_result(receipt_number = nil)
        return failure_result("Documento nao encontrado") if @document.nil?

        if receipt_number.present?
          # Query by batch receipt number
          client = SefazClient.new(@document, environment: @environment)
          result = client.query_batch(receipt_number)
        elsif @document.nfe_key.present?
          # Query by NFe key
          client = SefazClient.new(@document, environment: @environment)
          result = client.query_by_key
        else
          return failure_result("Chave NFe ou recibo necessario para consulta")
        end

        if result.success?
          success_result(
            status_code: result.status_code,
            status_message: result.status_message,
            protocol: result.protocol,
            nfe_key: @document.nfe_key
          )
        else
          failure_result(result.errors.join(", "))
        end
      end

      # Full workflow: validate, generate, sign, and prepare (without submitting)
      def prepare_for_submission
        return failure_result("Documento nao encontrado") if @document.nil?
        return failure_result("Documento ja autorizado") if @document.authorized?

        validate_for_authorization
        return failure_result if @errors.any?

        generate_nfe_key unless @document.nfe_key.present?
        generate_xml unless @document.xml_content.present?
        return failure_result if @errors.any?

        sign_xml unless @document.xml_signed.present?
        return failure_result if @errors.any?

        success_result(
          status_message: "Documento preparado para envio ao SEFAZ",
          nfe_key: @document.nfe_key
        )
      end

      # Check if cancellation is still allowed (within deadline)
      def cancellation_allowed?
        return false unless @document.authorized?
        return false if @document.cancelled?
        return false unless @document.authorization_date.present?

        hours_since_authorization = ((Time.current - @document.authorization_date) / 1.hour).round
        hours_since_authorization <= CANCELLATION_DEADLINE_HOURS
      end

      # Get hours remaining for cancellation
      def cancellation_hours_remaining
        return 0 unless cancellation_allowed?

        hours_since = ((Time.current - @document.authorization_date) / 1.hour).round
        [CANCELLATION_DEADLINE_HOURS - hours_since, 0].max
      end

      private

      def validate_for_authorization
        # Document must be in valid status
        unless @document.draft? || @document.validated? || @document.rejected?
          @errors << "Documento deve estar em rascunho, validado ou rejeitado para autorizar"
        end

        # Must have items
        if @document.items.empty?
          @errors << "Documento deve ter pelo menos um item"
        end

        # Company certificate validation
        unless @company.certificate_valid?
          @errors << "Certificado digital invalido ou expirado"
        end

        # Entity validation
        unless @document.entity.present?
          @errors << "Destinatario/Remetente e obrigatorio"
        end

        # Required fields
        @errors << "Natureza da operacao e obrigatoria" if @document.nature_of_operation.blank?
        @errors << "Data de emissao e obrigatoria" if @document.issue_date.blank?
        @errors << "Serie e obrigatoria" if @document.series.blank?

        # Validate items
        @document.items.each_with_index do |item, index|
          validate_item(item, index + 1)
        end
      end

      def validate_item(item, number)
        prefix = "Item #{number}:"
        @errors << "#{prefix} Codigo do produto e obrigatorio" if item.product_code.blank?
        @errors << "#{prefix} Descricao do produto e obrigatoria" if item.product_description.blank?
        @errors << "#{prefix} NCM e obrigatorio" if item.ncm_code.blank?
        @errors << "#{prefix} CFOP e obrigatorio" if item.cfop_code.blank?
        @errors << "#{prefix} Quantidade deve ser maior que zero" if item.quantity.to_d <= 0
        @errors << "#{prefix} Valor unitario deve ser maior que zero" if item.unit_price.to_d <= 0
      end

      def generate_nfe_key
        @document.generate_nfe_key
        @document.save!
      rescue StandardError => e
        @errors << "Erro ao gerar chave NFe: #{e.message}"
      end

      def generate_xml
        result = XmlBuilder.new(@document).call

        if result.success?
          @document.reload
        else
          @errors.concat(result.errors)
        end
      end

      def sign_xml
        result = XmlSigner.new(@document).call

        if result.success?
          @document.reload
        else
          @errors.concat(result.errors)
        end
      end

      def submit_with_retry
        retries = 0
        last_error = nil

        while retries < MAX_RETRIES
          begin
            client = SefazClient.new(@document, environment: @environment)
            result = client.authorize

            if result.success?
              return success_result(
                status_code: result.status_code,
                status_message: result.status_message,
                protocol: result.protocol,
                nfe_key: @document.nfe_key
              )
            elsif result.receipt_number.present?
              # Asynchronous processing - batch received
              return BatchResult.new(
                success?: false,
                batch_received?: true,
                receipt_number: result.receipt_number,
                status_code: result.status_code,
                status_message: result.status_message,
                errors: []
              )
            else
              # Check if it's a transient error that can be retried
              if transient_error?(result.status_code)
                retries += 1
                last_error = result.errors.join(", ")
                sleep(RETRY_DELAY) if retries < MAX_RETRIES
              else
                # Permanent error
                return failure_result(result.errors.join(", "))
              end
            end
          rescue Net::OpenTimeout, Net::ReadTimeout => e
            retries += 1
            last_error = "Timeout: #{e.message}"
            sleep(RETRY_DELAY) if retries < MAX_RETRIES
          rescue StandardError => e
            return failure_result("Erro inesperado: #{e.message}")
          end
        end

        failure_result("Falha apos #{MAX_RETRIES} tentativas: #{last_error}")
      end

      def transient_error?(status_code)
        # Error codes that indicate transient issues
        [108, 109, 999].include?(status_code.to_i)
      end

      def validate_cancellation_reason(reason)
        if reason.blank?
          @errors << "Motivo do cancelamento e obrigatorio"
        elsif reason.length < 15
          @errors << "Motivo do cancelamento deve ter no minimo 15 caracteres"
        elsif reason.length > 255
          @errors << "Motivo do cancelamento deve ter no maximo 255 caracteres"
        end
      end

      def check_cancellation_deadline
        return if @document.authorization_date.blank?

        hours_since = ((Time.current - @document.authorization_date) / 1.hour).round

        if hours_since > CANCELLATION_DEADLINE_HOURS
          @errors << "Prazo para cancelamento expirado (#{CANCELLATION_DEADLINE_HOURS}h). " \
                     "NFe foi autorizada ha #{hours_since} horas."
          @warnings << "Considere emitir uma NFe de estorno ou carta de correcao"
        end
      end

      def build_signed_cancellation_event(reason)
        # Build the cancellation event XML
        event_xml = build_cancellation_event_xml(reason)

        # Sign the event
        signed_event = sign_event_xml(event_xml)

        if @errors.any?
          nil
        else
          signed_event
        end
      end

      def build_cancellation_event_xml(reason)
        tpamb = @environment == :producao ? "1" : "2"
        cuf = state_code(@company.state)
        cnpj = @company.cnpj.gsub(/\D/, "")
        event_id = "ID110111#{@document.nfe_key}01"
        event_date = Time.current.strftime("%Y-%m-%dT%H:%M:%S%:z")

        builder = Nokogiri::XML::Builder.new(encoding: "UTF-8") do |xml|
          xml.evento(xmlns: SefazClient::NFE_NAMESPACE, versao: "1.00") do
            xml.infEvento(Id: event_id) do
              xml.cOrgao cuf
              xml.tpAmb tpamb
              xml.CNPJ cnpj
              xml.chNFe @document.nfe_key
              xml.dhEvento event_date
              xml.tpEvento "110111" # Cancellation event type
              xml.nSeqEvento "1"
              xml.verEvento "1.00"
              xml.detEvento(versao: "1.00") do
                xml.descEvento "Cancelamento"
                xml.nProt @document.protocol_number
                xml.xJust reason
              end
            end
          end
        end

        builder.to_xml
      end

      def sign_event_xml(event_xml)
        begin
          # Parse the event XML
          doc = Nokogiri::XML(event_xml)
          inf_evento = doc.at_xpath("//*[local-name()='infEvento']")

          return nil unless inf_evento

          # Load certificate
          pkcs12 = load_certificate
          return nil if @errors.any?

          private_key = pkcs12.key
          certificate = pkcs12.certificate

          # Canonicalize the infEvento element
          canonicalized = canonicalize_element(inf_evento)

          # Calculate digest
          digest = OpenSSL::Digest::SHA1.digest(canonicalized)
          digest_value = Base64.strict_encode64(digest)

          # Build SignedInfo
          signed_info = build_signed_info(inf_evento["Id"], digest_value)

          # Sign SignedInfo
          canonicalized_signed_info = canonicalize_element(signed_info)
          signature_value = Base64.strict_encode64(
            private_key.sign(OpenSSL::Digest::SHA1.new, canonicalized_signed_info)
          )

          # Build complete Signature element
          signature = build_signature_element(signed_info, signature_value, certificate)

          # Insert signature after infEvento
          inf_evento.add_next_sibling(signature)

          doc.to_xml
        rescue StandardError => e
          @errors << "Erro ao assinar evento: #{e.message}"
          nil
        end
      end

      def load_certificate
        begin
          certificate_data = @company.certificate_data
          password = @company.certificate_password

          begin
            OpenSSL::PKCS12.new(certificate_data, password)
          rescue OpenSSL::PKCS12::PKCS12Error
            decoded = Base64.decode64(certificate_data)
            OpenSSL::PKCS12.new(decoded, password)
          end
        rescue StandardError => e
          @errors << "Erro ao carregar certificado: #{e.message}"
          nil
        end
      end

      def canonicalize_element(element)
        # Use exclusive canonicalization without comments (C14N)
        element.canonicalize(Nokogiri::XML::XML_C14N_EXCLUSIVE_1_0)
      end

      def build_signed_info(reference_id, digest_value)
        Nokogiri::XML::Builder.new do |xml|
          xml.SignedInfo(xmlns: "http://www.w3.org/2000/09/xmldsig#") do
            xml.CanonicalizationMethod(Algorithm: "http://www.w3.org/2001/10/xml-exc-c14n#")
            xml.SignatureMethod(Algorithm: "http://www.w3.org/2000/09/xmldsig#rsa-sha1")
            xml.Reference(URI: "##{reference_id}") do
              xml.Transforms do
                xml.Transform(Algorithm: "http://www.w3.org/2000/09/xmldsig#enveloped-signature")
                xml.Transform(Algorithm: "http://www.w3.org/2001/10/xml-exc-c14n#")
              end
              xml.DigestMethod(Algorithm: "http://www.w3.org/2000/09/xmldsig#sha1")
              xml.DigestValue digest_value
            end
          end
        end.doc.root
      end

      def build_signature_element(signed_info, signature_value, certificate)
        cert_base64 = Base64.strict_encode64(certificate.to_der)

        Nokogiri::XML::Builder.new do |xml|
          xml.Signature(xmlns: "http://www.w3.org/2000/09/xmldsig#") do
            xml.parent << signed_info.to_xml
            xml.SignatureValue signature_value
            xml.KeyInfo do
              xml.X509Data do
                xml.X509Certificate cert_base64
              end
            end
          end
        end.doc.root
      end

      def submit_cancellation(event_xml, reason)
        begin
          # Build SOAP envelope for event
          request_xml = build_event_request(event_xml)

          # Get endpoint URL
          client = SefazClient.new(@document, environment: @environment)
          url = client.send(:get_service_url, :recepcao_evento)

          # Send to SEFAZ
          response = send_soap_request(url, SefazClient::SERVICE_ACTIONS[:recepcao_evento], request_xml)

          # Parse response
          parse_cancellation_response(response, reason)
        rescue StandardError => e
          failure_result("Erro ao cancelar NFe: #{e.message}")
        end
      end

      def build_event_request(event_xml)
        builder = Nokogiri::XML::Builder.new(encoding: "UTF-8") do |xml|
          xml.send("soap:Envelope",
                   "xmlns:soap" => SefazClient::SOAP_NAMESPACE,
                   "xmlns:nfe" => SefazClient::NFE_NAMESPACE) do
            xml.send("soap:Body") do
              xml.send("nfe:nfeDadosMsg") do
                xml.envEvento(xmlns: SefazClient::NFE_NAMESPACE, versao: "1.00") do
                  xml.idLote Time.current.strftime("%Y%m%d%H%M%S%L")
                  xml.parent << Nokogiri::XML(event_xml).root.to_xml
                end
              end
            end
          end
        end
        builder.to_xml
      end

      def send_soap_request(url, action, request_xml)
        uri = URI.parse(url)

        pkcs12 = load_certificate
        return nil if @errors.any?

        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl = true
        http.verify_mode = OpenSSL::SSL::VERIFY_PEER
        http.cert = pkcs12.certificate
        http.key = pkcs12.key
        http.open_timeout = 30
        http.read_timeout = 60

        request = Net::HTTP::Post.new(uri.request_uri)
        request["Content-Type"] = "application/soap+xml; charset=utf-8"
        request["SOAPAction"] = action
        request.body = request_xml

        http.request(request)
      end

      def parse_cancellation_response(response, reason)
        return failure_result("Falha na comunicacao com SEFAZ") if response.nil?
        return failure_result("HTTP Error: #{response.code}") unless response.code == "200"

        xml = Nokogiri::XML(response.body)
        xml.remove_namespaces!

        ret_evento = xml.at_xpath("//retEvento/infEvento")
        return failure_result("Resposta invalida do SEFAZ") unless ret_evento

        status_code = ret_evento.at_xpath("cStat")&.text.to_i
        status_message = ret_evento.at_xpath("xMotivo")&.text
        protocol = ret_evento.at_xpath("nProt")&.text

        # Success codes for cancellation: 135 (event registered) or 101 (cancellation approved)
        if [135, 101].include?(status_code)
          # Update document
          @document.cancel!(
            user: Current.user,
            reason: reason,
            protocol: protocol
          )

          success_result(
            status_code: status_code,
            status_message: status_message,
            protocol: protocol,
            nfe_key: @document.nfe_key
          )
        else
          failure_result("#{status_code}: #{status_message}")
        end
      end

      def state_code(state)
        state_codes = {
          "AC" => "12", "AL" => "27", "AM" => "13", "AP" => "16",
          "BA" => "29", "CE" => "23", "DF" => "53", "ES" => "32",
          "GO" => "52", "MA" => "21", "MG" => "31", "MS" => "50",
          "MT" => "51", "PA" => "15", "PB" => "25", "PE" => "26",
          "PI" => "22", "PR" => "41", "RJ" => "33", "RN" => "24",
          "RO" => "11", "RR" => "14", "RS" => "43", "SC" => "42",
          "SE" => "28", "SP" => "35", "TO" => "17"
        }
        state_codes[state] || "35"
      end

      def success_result(status_code: nil, status_message: nil, protocol: nil, nfe_key: nil)
        Result.new(
          success?: true,
          status_code: status_code,
          status_message: status_message,
          protocol: protocol,
          nfe_key: nfe_key,
          errors: [],
          warnings: @warnings
        )
      end

      def failure_result(message = nil)
        errors = message ? [message] : @errors
        Result.new(
          success?: false,
          errors: errors,
          warnings: @warnings
        )
      end
    end
  end
end
