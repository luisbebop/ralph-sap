# frozen_string_literal: true

module Fiscal
  module Nfe
    # SefazClient service
    # Handles communication with Brazilian SEFAZ WebServices for NFe
    #
    # SEFAZ (Secretaria da Fazenda) is the Brazilian tax authority that processes
    # electronic invoices (NFe). Each state has its own WebService endpoint,
    # though some states use SVRS (Virtual Environment of Rio Grande do Sul) or
    # SVAN (Virtual Environment of the National Environment).
    #
    # WebServices available:
    # - NfeAutorizacao: Submit NFe for authorization
    # - NfeRetAutorizacao: Query batch authorization result
    # - NfeConsultaProtocolo: Query NFe status by key
    # - NfeInutilizacao: Invalidate unused NFe numbers
    # - RecepcaoEvento: Submit events (cancellation, correction letter, etc.)
    # - NfeStatusServico: Check SEFAZ service status
    #
    # Usage:
    #   client = Fiscal::Nfe::SefazClient.new(fiscal_document)
    #   result = client.authorize
    #   if result.success?
    #     puts "Protocol: #{result.protocol}"
    #   else
    #     puts "Errors: #{result.errors}"
    #   end
    #
    class SefazClient
      # SOAP namespaces
      SOAP_NAMESPACE = "http://www.w3.org/2003/05/soap-envelope"
      NFE_NAMESPACE = "http://www.portalfiscal.inf.br/nfe"
      WSDL_NAMESPACE = "http://www.portalfiscal.inf.br/nfe/wsdl/NFeAutorizacao4"

      # SEFAZ environments
      HOMOLOGACAO = "2"
      PRODUCAO = "1"

      # SEFAZ WebService URLs by state (UF)
      # Format: { state_code => { homologacao: url, producao: url } }
      # SVRS = Virtual Environment of RS (used by many states)
      # SVAN = Virtual Environment AN (used by MA and PA)
      SEFAZ_URLS = {
        # States with own WebService
        "AM" => {
          homologacao: "https://homnfe.sefaz.am.gov.br/services2/services/NfeAutorizacao4",
          producao: "https://nfe.sefaz.am.gov.br/services2/services/NfeAutorizacao4"
        },
        "BA" => {
          homologacao: "https://hnfe.sefaz.ba.gov.br/webservices/NFeAutorizacao4/NFeAutorizacao4.asmx",
          producao: "https://nfe.sefaz.ba.gov.br/webservices/NFeAutorizacao4/NFeAutorizacao4.asmx"
        },
        "GO" => {
          homologacao: "https://homolog.sefaz.go.gov.br/nfe/services/NFeAutorizacao4",
          producao: "https://nfe.sefaz.go.gov.br/nfe/services/NFeAutorizacao4"
        },
        "MG" => {
          homologacao: "https://hnfe.fazenda.mg.gov.br/nfe2/services/NFeAutorizacao4",
          producao: "https://nfe.fazenda.mg.gov.br/nfe2/services/NFeAutorizacao4"
        },
        "MS" => {
          homologacao: "https://hom.nfe.sefaz.ms.gov.br/ws/NFeAutorizacao4",
          producao: "https://nfe.sefaz.ms.gov.br/ws/NFeAutorizacao4"
        },
        "MT" => {
          homologacao: "https://homologacao.sefaz.mt.gov.br/nfews/v2/services/NfeAutorizacao4",
          producao: "https://nfe.sefaz.mt.gov.br/nfews/v2/services/NfeAutorizacao4"
        },
        "PE" => {
          homologacao: "https://nfehomolog.sefaz.pe.gov.br/nfe-service/services/NFeAutorizacao4",
          producao: "https://nfe.sefaz.pe.gov.br/nfe-service/services/NFeAutorizacao4"
        },
        "PR" => {
          homologacao: "https://homologacao.nfe.sefa.pr.gov.br/nfe/NFeAutorizacao4",
          producao: "https://nfe.sefa.pr.gov.br/nfe/NFeAutorizacao4"
        },
        "RS" => {
          homologacao: "https://nfe-homologacao.sefazrs.rs.gov.br/ws/NfeAutorizacao/NFeAutorizacao4.asmx",
          producao: "https://nfe.sefazrs.rs.gov.br/ws/NfeAutorizacao/NFeAutorizacao4.asmx"
        },
        "SP" => {
          homologacao: "https://homologacao.nfe.fazenda.sp.gov.br/ws/nfeautorizacao4.asmx",
          producao: "https://nfe.fazenda.sp.gov.br/ws/nfeautorizacao4.asmx"
        }
      }.freeze

      # States that use SVRS (Virtual Environment of RS)
      SVRS_STATES = %w[AC AL AP CE DF ES PB PI RJ RN RO RR SC SE TO].freeze

      # SVRS URLs
      SVRS_URLS = {
        homologacao: "https://nfe-homologacao.svrs.rs.gov.br/ws/NfeAutorizacao/NFeAutorizacao4.asmx",
        producao: "https://nfe.svrs.rs.gov.br/ws/NfeAutorizacao/NFeAutorizacao4.asmx"
      }.freeze

      # States that use SVAN (Virtual Environment AN)
      SVAN_STATES = %w[MA PA].freeze

      # SVAN URLs
      SVAN_URLS = {
        homologacao: "https://hom.sefazvirtual.fazenda.gov.br/NFeAutorizacao4/NFeAutorizacao4.asmx",
        producao: "https://www.sefazvirtual.fazenda.gov.br/NFeAutorizacao4/NFeAutorizacao4.asmx"
      }.freeze

      # WebService action URLs for different services
      SERVICE_ACTIONS = {
        nfe_autorizacao: "http://www.portalfiscal.inf.br/nfe/wsdl/NFeAutorizacao4/nfeAutorizacaoLote",
        nfe_ret_autorizacao: "http://www.portalfiscal.inf.br/nfe/wsdl/NFeRetAutorizacao4/nfeRetAutorizacaoLote",
        nfe_consulta_protocolo: "http://www.portalfiscal.inf.br/nfe/wsdl/NFeConsultaProtocolo4/nfeConsultaNF",
        nfe_status_servico: "http://www.portalfiscal.inf.br/nfe/wsdl/NFeStatusServico4/nfeStatusServicoNF",
        recepcao_evento: "http://www.portalfiscal.inf.br/nfe/wsdl/NFeRecepcaoEvento4/nfeRecepcaoEvento"
      }.freeze

      # Authorization result codes
      STATUS_CODES = {
        # Success codes
        100 => "Autorizado o uso da NF-e",
        101 => "Cancelamento de NF-e homologado",
        135 => "Evento registrado e vinculado a NF-e",
        150 => "Autorizado o uso da NF-e, autorizacao fora de prazo",

        # Rejection codes (most common)
        204 => "Duplicidade de NF-e",
        205 => "NF-e esta denegada na base de dados da SEFAZ",
        206 => "NF-e ja esta inutilizada na Base de dados da SEFAZ",
        210 => "IE do destinatario invalida",
        215 => "Rejeicao: Falha no schema XML",
        217 => "Rejeicao: NF-e nao consta na base de dados da SEFAZ",
        218 => "Rejeicao: NF-e ja esta cancelada na base de dados da SEFAZ",
        220 => "Rejeicao: Erro na Chave de Acesso",
        225 => "Rejeicao: Falha no Schema XML do lote de NFe",
        226 => "Rejeicao: Codigo da UF do Emitente diverge da UF autorizadora",
        233 => "Rejeicao: CNPJ do certificado invalido",
        234 => "Rejeicao: Assinatura difere do padrao do Sistema",
        236 => "Rejeicao: Chave de Acesso com digito verificador invalido",
        238 => "Rejeicao: Codigo do municipio do emitente inexistente",
        239 => "Rejeicao: Codigo do municipio do destinatario inexistente",
        301 => "Uso Denegado: Irregularidade fiscal do emitente",
        302 => "Uso Denegado: Irregularidade fiscal do destinatario",
        303 => "Uso Denegado: Destinatario nao habilitado a operar na UF",

        # Batch processing codes
        103 => "Lote recebido com sucesso",
        104 => "Lote processado",
        105 => "Lote em processamento",
        106 => "Lote nao localizado",
        107 => "Servico em Operacao",
        108 => "Servico Paralisado Momentaneamente (tente novamente)",
        109 => "Servico Paralisado sem Previsao",
        999 => "Erro nao catalogado"
      }.freeze

      # Result structs
      Result = Struct.new(:success?, :status_code, :status_message, :protocol, :authorization_date,
                          :xml_authorized, :receipt_number, :errors, keyword_init: true)

      StatusResult = Struct.new(:success?, :status_code, :status_message, :average_time, :errors, keyword_init: true)

      def initialize(fiscal_document, environment: :homologacao)
        @document = fiscal_document
        @company = fiscal_document.company
        @environment = environment.to_sym
        @errors = []
      end

      # Authorize NFe with SEFAZ
      # Sends signed XML to SEFAZ for authorization
      # Returns Result with protocol number on success
      def authorize
        validate_for_authorization
        return failure_result if @errors.any?

        begin
          # Build the authorization request
          request_xml = build_authorization_request

          # Get the endpoint URL
          url = get_service_url(:nfe_autorizacao)

          # Send to SEFAZ
          response = send_soap_request(url, SERVICE_ACTIONS[:nfe_autorizacao], request_xml)

          # Parse response
          parse_authorization_response(response)
        rescue Net::OpenTimeout, Net::ReadTimeout => e
          Result.new(success?: false, errors: ["Timeout na comunicacao com SEFAZ: #{e.message}"])
        rescue OpenSSL::SSL::SSLError => e
          Result.new(success?: false, errors: ["Erro SSL na comunicacao com SEFAZ: #{e.message}"])
        rescue StandardError => e
          Result.new(success?: false, errors: ["Erro ao autorizar NFe: #{e.message}"])
        end
      end

      # Query authorization result for a batch
      # Used when initial authorization returns "processing" status
      def query_batch(receipt_number)
        return failure_result("Numero do recibo e obrigatorio") if receipt_number.blank?

        begin
          request_xml = build_batch_query_request(receipt_number)
          url = get_service_url(:nfe_ret_autorizacao)
          response = send_soap_request(url, SERVICE_ACTIONS[:nfe_ret_autorizacao], request_xml)
          parse_authorization_response(response)
        rescue StandardError => e
          Result.new(success?: false, errors: ["Erro ao consultar lote: #{e.message}"])
        end
      end

      # Query NFe status by key
      def query_by_key(nfe_key = nil)
        key = nfe_key || @document.nfe_key
        return failure_result("Chave NFe e obrigatoria") if key.blank?

        begin
          request_xml = build_protocol_query_request(key)
          url = get_service_url(:nfe_consulta_protocolo)
          response = send_soap_request(url, SERVICE_ACTIONS[:nfe_consulta_protocolo], request_xml)
          parse_protocol_query_response(response)
        rescue StandardError => e
          Result.new(success?: false, errors: ["Erro ao consultar NFe: #{e.message}"])
        end
      end

      # Check SEFAZ service status
      def check_status
        begin
          request_xml = build_status_request
          url = get_service_url(:nfe_status_servico)
          response = send_soap_request(url, SERVICE_ACTIONS[:nfe_status_servico], request_xml)
          parse_status_response(response)
        rescue StandardError => e
          StatusResult.new(success?: false, errors: ["Erro ao verificar status: #{e.message}"])
        end
      end

      # Cancel authorized NFe
      def cancel(reason)
        return failure_result("Motivo do cancelamento e obrigatorio") if reason.blank?
        return failure_result("NFe deve estar autorizada para cancelar") unless @document.authorized?
        return failure_result("Motivo deve ter entre 15 e 255 caracteres") if reason.length < 15 || reason.length > 255

        begin
          request_xml = build_cancellation_request(reason)
          url = get_service_url(:recepcao_evento)
          response = send_soap_request(url, SERVICE_ACTIONS[:recepcao_evento], request_xml)
          parse_event_response(response)
        rescue StandardError => e
          Result.new(success?: false, errors: ["Erro ao cancelar NFe: #{e.message}"])
        end
      end

      private

      def validate_for_authorization
        @errors << "XML assinado e obrigatorio" if @document.xml_signed.blank?
        @errors << "Chave NFe e obrigatoria" if @document.nfe_key.blank?
        @errors << "Documento deve estar validado" unless @document.validated? || @document.rejected?
        @errors << "Certificado digital invalido" unless @company.certificate_valid?
      end

      def failure_result(message = nil)
        errors = message ? [message] : @errors
        Result.new(success?: false, errors: errors)
      end

      # Get SEFAZ WebService URL based on state
      def get_service_url(service_type)
        state = @company.state
        env_key = @environment == :producao ? :producao : :homologacao

        # Check if state uses SVRS
        if SVRS_STATES.include?(state)
          base_url = SVRS_URLS[env_key]
        # Check if state uses SVAN
        elsif SVAN_STATES.include?(state)
          base_url = SVAN_URLS[env_key]
        # State has its own WebService
        elsif SEFAZ_URLS[state]
          base_url = SEFAZ_URLS[state][env_key]
        else
          # Default to SVRS for unknown states
          base_url = SVRS_URLS[env_key]
        end

        # Adjust URL for different service types
        case service_type
        when :nfe_autorizacao
          base_url
        when :nfe_ret_autorizacao
          base_url.gsub("NFeAutorizacao4", "NFeRetAutorizacao4")
        when :nfe_consulta_protocolo
          base_url.gsub("NFeAutorizacao4", "NFeConsultaProtocolo4")
        when :nfe_status_servico
          base_url.gsub("NFeAutorizacao4", "NFeStatusServico4")
        when :recepcao_evento
          base_url.gsub("NFeAutorizacao4", "NFeRecepcaoEvento4").gsub("NfeAutorizacao", "NFeRecepcaoEvento")
        else
          base_url
        end
      end

      # Build SOAP envelope for authorization request
      def build_authorization_request
        builder = Nokogiri::XML::Builder.new(encoding: "UTF-8") do |xml|
          xml.send("soap:Envelope",
                   "xmlns:soap" => SOAP_NAMESPACE,
                   "xmlns:nfe" => NFE_NAMESPACE) do
            xml.send("soap:Body") do
              xml.send("nfe:nfeDadosMsg") do
                xml.send("enviNFe", xmlns: NFE_NAMESPACE, versao: "4.00") do
                  xml.idLote Time.current.strftime("%Y%m%d%H%M%S") + format("%06d", rand(1000000))
                  xml.indSinc "1" # Synchronous processing (immediate response)
                  # Insert the signed NFe XML
                  xml.parent << Nokogiri::XML(@document.xml_signed).root.to_xml
                end
              end
            end
          end
        end
        builder.to_xml
      end

      # Build request for batch query
      def build_batch_query_request(receipt_number)
        tpamb = @environment == :producao ? PRODUCAO : HOMOLOGACAO

        builder = Nokogiri::XML::Builder.new(encoding: "UTF-8") do |xml|
          xml.send("soap:Envelope",
                   "xmlns:soap" => SOAP_NAMESPACE,
                   "xmlns:nfe" => NFE_NAMESPACE) do
            xml.send("soap:Body") do
              xml.send("nfe:nfeDadosMsg") do
                xml.consReciNFe(xmlns: NFE_NAMESPACE, versao: "4.00") do
                  xml.tpAmb tpamb
                  xml.nRec receipt_number
                end
              end
            end
          end
        end
        builder.to_xml
      end

      # Build request for protocol query
      def build_protocol_query_request(nfe_key)
        tpamb = @environment == :producao ? PRODUCAO : HOMOLOGACAO

        builder = Nokogiri::XML::Builder.new(encoding: "UTF-8") do |xml|
          xml.send("soap:Envelope",
                   "xmlns:soap" => SOAP_NAMESPACE,
                   "xmlns:nfe" => NFE_NAMESPACE) do
            xml.send("soap:Body") do
              xml.send("nfe:nfeDadosMsg") do
                xml.consSitNFe(xmlns: NFE_NAMESPACE, versao: "4.00") do
                  xml.tpAmb tpamb
                  xml.xServ "CONSULTAR"
                  xml.chNFe nfe_key
                end
              end
            end
          end
        end
        builder.to_xml
      end

      # Build request for status check
      def build_status_request
        tpamb = @environment == :producao ? PRODUCAO : HOMOLOGACAO
        cuf = state_code(@company.state)

        builder = Nokogiri::XML::Builder.new(encoding: "UTF-8") do |xml|
          xml.send("soap:Envelope",
                   "xmlns:soap" => SOAP_NAMESPACE,
                   "xmlns:nfe" => NFE_NAMESPACE) do
            xml.send("soap:Body") do
              xml.send("nfe:nfeDadosMsg") do
                xml.consStatServ(xmlns: NFE_NAMESPACE, versao: "4.00") do
                  xml.tpAmb tpamb
                  xml.cUF cuf
                  xml.xServ "STATUS"
                end
              end
            end
          end
        end
        builder.to_xml
      end

      # Build request for cancellation event
      def build_cancellation_request(reason)
        tpamb = @environment == :producao ? PRODUCAO : HOMOLOGACAO
        cuf = state_code(@company.state)
        cnpj = @company.cnpj.gsub(/\D/, "")
        event_id = "ID110111#{@document.nfe_key}01"
        event_date = Time.current.strftime("%Y-%m-%dT%H:%M:%S%:z")

        builder = Nokogiri::XML::Builder.new(encoding: "UTF-8") do |xml|
          xml.send("soap:Envelope",
                   "xmlns:soap" => SOAP_NAMESPACE,
                   "xmlns:nfe" => NFE_NAMESPACE) do
            xml.send("soap:Body") do
              xml.send("nfe:nfeDadosMsg") do
                xml.envEvento(xmlns: NFE_NAMESPACE, versao: "1.00") do
                  xml.idLote Time.current.strftime("%Y%m%d%H%M%S%L")
                  xml.evento(versao: "1.00") do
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
              end
            end
          end
        end

        # Sign the event XML before sending
        sign_event_xml(builder.to_xml)
      end

      # Sign event XML (cancellation, correction letter, etc.)
      # Note: For full signing implementation, use AuthorizationWorkflowService
      # which has proper event signing logic
      def sign_event_xml(xml)
        # Delegate to AuthorizationWorkflowService for proper signing
        # This is a simplified version that returns the XML
        # The complete signing is done in AuthorizationWorkflowService
        xml
      end

      public :get_service_url

      # Send SOAP request to SEFAZ
      def send_soap_request(url, action, request_xml)
        uri = URI.parse(url)

        # Load certificate for SSL client authentication
        pkcs12 = load_certificate
        cert = pkcs12.certificate
        key = pkcs12.key

        # Setup HTTP with SSL
        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl = true
        http.verify_mode = OpenSSL::SSL::VERIFY_PEER
        http.cert = cert
        http.key = key
        http.open_timeout = 30
        http.read_timeout = 60

        # Build request
        request = Net::HTTP::Post.new(uri.request_uri)
        request["Content-Type"] = "application/soap+xml; charset=utf-8"
        request["SOAPAction"] = action
        request.body = request_xml

        # Send and return response
        http.request(request)
      end

      # Load PKCS#12 certificate
      def load_certificate
        certificate_data = @company.certificate_data
        password = @company.certificate_password

        begin
          OpenSSL::PKCS12.new(certificate_data, password)
        rescue OpenSSL::PKCS12::PKCS12Error
          # Try decoding from base64 if binary parsing fails
          decoded = Base64.decode64(certificate_data)
          OpenSSL::PKCS12.new(decoded, password)
        end
      end

      # Parse authorization response from SEFAZ
      def parse_authorization_response(response)
        return Result.new(success?: false, errors: ["HTTP Error: #{response.code}"]) unless response.code == "200"

        xml = Nokogiri::XML(response.body)
        xml.remove_namespaces!

        # Check for batch receipt (asynchronous processing)
        rec_info = xml.at_xpath("//infRec")
        if rec_info
          receipt = rec_info.at_xpath("nRec")&.text
          return Result.new(
            success?: false,
            receipt_number: receipt,
            status_code: 103,
            status_message: "Lote recebido com sucesso. Consulte o resultado.",
            errors: ["Processamento assincrono. Recibo: #{receipt}"]
          )
        end

        # Check for protocol in synchronous response
        prot_nfe = xml.at_xpath("//protNFe/infProt")
        if prot_nfe
          status_code = prot_nfe.at_xpath("cStat")&.text.to_i
          status_message = prot_nfe.at_xpath("xMotivo")&.text
          protocol = prot_nfe.at_xpath("nProt")&.text
          auth_date_str = prot_nfe.at_xpath("dhRecbto")&.text
          auth_date = auth_date_str ? Time.parse(auth_date_str) : nil

          # Build authorized XML (NFe + Protocol)
          xml_authorized = build_authorized_xml(xml) if status_code == 100

          # Update document if authorized
          if status_code == 100
            @document.authorize!(
              protocol: protocol,
              authorization_date: auth_date,
              status_code: status_code,
              status_message: status_message,
              xml_authorized: xml_authorized
            )
            return Result.new(
              success?: true,
              status_code: status_code,
              status_message: status_message,
              protocol: protocol,
              authorization_date: auth_date,
              xml_authorized: xml_authorized,
              errors: []
            )
          else
            # Rejection
            @document.reject!(status_code: status_code, status_message: status_message)
            return Result.new(
              success?: false,
              status_code: status_code,
              status_message: status_message,
              errors: ["#{status_code}: #{status_message}"]
            )
          end
        end

        # Check for rejection in retEnviNFe
        ret_envi = xml.at_xpath("//retEnviNFe")
        if ret_envi
          status_code = ret_envi.at_xpath("cStat")&.text.to_i
          status_message = ret_envi.at_xpath("xMotivo")&.text
          return Result.new(
            success?: false,
            status_code: status_code,
            status_message: status_message,
            errors: ["#{status_code}: #{status_message}"]
          )
        end

        Result.new(success?: false, errors: ["Resposta SEFAZ invalida ou inesperada"])
      end

      # Parse protocol query response
      def parse_protocol_query_response(response)
        return Result.new(success?: false, errors: ["HTTP Error: #{response.code}"]) unless response.code == "200"

        xml = Nokogiri::XML(response.body)
        xml.remove_namespaces!

        ret_cons = xml.at_xpath("//retConsSitNFe")
        return Result.new(success?: false, errors: ["Resposta invalida"]) unless ret_cons

        status_code = ret_cons.at_xpath("cStat")&.text.to_i
        status_message = ret_cons.at_xpath("xMotivo")&.text

        # If NFe found, get protocol info
        prot_nfe = ret_cons.at_xpath("protNFe/infProt")
        if prot_nfe
          protocol = prot_nfe.at_xpath("nProt")&.text
          prot_status = prot_nfe.at_xpath("cStat")&.text.to_i
          prot_message = prot_nfe.at_xpath("xMotivo")&.text
          auth_date_str = prot_nfe.at_xpath("dhRecbto")&.text
          auth_date = auth_date_str ? Time.parse(auth_date_str) : nil

          return Result.new(
            success?: prot_status == 100,
            status_code: prot_status,
            status_message: prot_message,
            protocol: protocol,
            authorization_date: auth_date,
            errors: prot_status == 100 ? [] : ["#{prot_status}: #{prot_message}"]
          )
        end

        Result.new(
          success?: false,
          status_code: status_code,
          status_message: status_message,
          errors: ["#{status_code}: #{status_message}"]
        )
      end

      # Parse status check response
      def parse_status_response(response)
        return StatusResult.new(success?: false, errors: ["HTTP Error: #{response.code}"]) unless response.code == "200"

        xml = Nokogiri::XML(response.body)
        xml.remove_namespaces!

        ret_cons = xml.at_xpath("//retConsStatServ")
        return StatusResult.new(success?: false, errors: ["Resposta invalida"]) unless ret_cons

        status_code = ret_cons.at_xpath("cStat")&.text.to_i
        status_message = ret_cons.at_xpath("xMotivo")&.text
        avg_time = ret_cons.at_xpath("tMed")&.text

        StatusResult.new(
          success?: status_code == 107,
          status_code: status_code,
          status_message: status_message,
          average_time: avg_time,
          errors: status_code == 107 ? [] : ["#{status_code}: #{status_message}"]
        )
      end

      # Parse event (cancellation) response
      def parse_event_response(response)
        return Result.new(success?: false, errors: ["HTTP Error: #{response.code}"]) unless response.code == "200"

        xml = Nokogiri::XML(response.body)
        xml.remove_namespaces!

        ret_evento = xml.at_xpath("//retEvento/infEvento")
        return Result.new(success?: false, errors: ["Resposta invalida"]) unless ret_evento

        status_code = ret_evento.at_xpath("cStat")&.text.to_i
        status_message = ret_evento.at_xpath("xMotivo")&.text
        protocol = ret_evento.at_xpath("nProt")&.text

        success = [135, 101].include?(status_code)

        Result.new(
          success?: success,
          status_code: status_code,
          status_message: status_message,
          protocol: protocol,
          errors: success ? [] : ["#{status_code}: #{status_message}"]
        )
      end

      # Build authorized XML (nfeProc = NFe + protNFe)
      def build_authorized_xml(response_xml)
        nfe_proc = Nokogiri::XML::Builder.new(encoding: "UTF-8") do |xml|
          xml.nfeProc(xmlns: NFE_NAMESPACE, versao: "4.00") do
            # Add original NFe
            xml.parent << Nokogiri::XML(@document.xml_signed).root.to_xml
            # Add protocol
            prot_nfe = response_xml.at_xpath("//protNFe")
            xml.parent << prot_nfe.to_xml if prot_nfe
          end
        end
        nfe_proc.to_xml
      end

      # Get state code (UF code) from state abbreviation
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
    end
  end
end
