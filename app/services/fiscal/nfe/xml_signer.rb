# frozen_string_literal: true

module Fiscal
  module Nfe
    # XmlSigner service
    # Signs NFe XML with A1 digital certificate according to Brazilian requirements
    # Uses XML Signature (XMLDSIG) specification
    #
    # Brazilian A1 Certificate:
    # - PKCS#12 format (.pfx or .p12 file)
    # - Contains private key and certificate chain
    # - Valid for 1 year
    # - Used for XML digital signature (enveloped signature)
    #
    # Signature structure follows Brazilian NFe layout 4.0:
    # - SignedInfo with CanonicalizationMethod and SignatureMethod
    # - Reference with Transforms, DigestMethod, and DigestValue
    # - SignatureValue
    # - KeyInfo with X509Data
    #
    # Usage:
    #   result = Fiscal::Nfe::XmlSigner.new(fiscal_document).call
    #   if result.success?
    #     signed_xml = result.xml
    #   else
    #     errors = result.errors
    #   end
    #
    class XmlSigner
      # XML Signature namespaces
      DS_NAMESPACE = "http://www.w3.org/2000/09/xmldsig#"
      C14N_EXCLUSIVE = "http://www.w3.org/2001/10/xml-exc-c14n#"
      SHA1_DIGEST = "http://www.w3.org/2000/09/xmldsig#sha1"
      RSA_SHA1 = "http://www.w3.org/2000/09/xmldsig#rsa-sha1"

      # Transform algorithms
      ENVELOPED_SIGNATURE = "http://www.w3.org/2000/09/xmldsig#enveloped-signature"

      Result = Struct.new(:success?, :xml, :digest_value, :errors, keyword_init: true)

      def initialize(fiscal_document)
        @document = fiscal_document
        @company = fiscal_document.company
        @errors = []
      end

      def call
        validate_requirements
        return failure_result if @errors.any?

        begin
          signed_xml = sign_xml
          digest = calculate_digest_value

          @document.update(
            xml_signed: signed_xml,
            digest_value: digest
          )

          Result.new(success?: true, xml: signed_xml, digest_value: digest, errors: [])
        rescue OpenSSL::PKCS12::PKCS12Error => e
          Result.new(success?: false, xml: nil, digest_value: nil,
                     errors: ["Erro ao ler certificado: #{e.message}. Verifique a senha do certificado."])
        rescue OpenSSL::X509::CertificateError => e
          Result.new(success?: false, xml: nil, digest_value: nil,
                     errors: ["Erro no certificado: #{e.message}"])
        rescue StandardError => e
          Result.new(success?: false, xml: nil, digest_value: nil,
                     errors: ["Erro ao assinar XML: #{e.message}"])
        end
      end

      private

      def validate_requirements
        @errors << "Documento deve ter XML gerado" if @document.xml_content.blank?
        @errors << "Empresa deve ter certificado digital" if @company.certificate_data.blank?
        @errors << "Senha do certificado e obrigatoria" if @company.certificate_password.blank?
        @errors << "Certificado expirado" if @company.certificate_expires_at.present? && @company.certificate_expires_at < Time.current
      end

      def failure_result
        Result.new(success?: false, xml: nil, digest_value: nil, errors: @errors)
      end

      def sign_xml
        # Load certificate and private key from PKCS#12
        pkcs12 = load_certificate
        private_key = pkcs12.key
        certificate = pkcs12.certificate

        # Parse the XML content
        xml_doc = Nokogiri::XML(@document.xml_content)
        xml_doc.encoding = "UTF-8"

        # Find the infNFe element to sign
        inf_nfe = xml_doc.at_xpath("//xmlns:infNFe", "xmlns" => Fiscal::Nfe::XmlBuilder::NFE_NAMESPACE)
        raise "Elemento infNFe nao encontrado no XML" unless inf_nfe

        # Get the Id attribute for reference
        inf_nfe_id = inf_nfe["Id"]
        raise "Atributo Id nao encontrado em infNFe" unless inf_nfe_id

        # Canonicalize the infNFe element for digest calculation
        canonicalized_inf_nfe = canonicalize_element(inf_nfe)

        # Calculate the digest of the canonicalized infNFe
        digest_value = Base64.strict_encode64(OpenSSL::Digest::SHA1.digest(canonicalized_inf_nfe))

        # Build the Signature element
        signature = build_signature_element(xml_doc, inf_nfe_id, digest_value, private_key, certificate)

        # Insert the Signature element after infNFe, inside NFe
        nfe_element = xml_doc.at_xpath("//xmlns:NFe", "xmlns" => Fiscal::Nfe::XmlBuilder::NFE_NAMESPACE)
        nfe_element.add_child(signature)

        xml_doc.to_xml(save_with: Nokogiri::XML::Node::SaveOptions::AS_XML | Nokogiri::XML::Node::SaveOptions::NO_DECLARATION).strip
      end

      def load_certificate
        certificate_data = @company.certificate_data
        password = @company.certificate_password

        # Handle both binary and base64-encoded certificate data
        begin
          OpenSSL::PKCS12.new(certificate_data, password)
        rescue OpenSSL::PKCS12::PKCS12Error
          # Try decoding from base64 if binary parsing fails
          decoded = Base64.decode64(certificate_data)
          OpenSSL::PKCS12.new(decoded, password)
        end
      end

      def canonicalize_element(element)
        # Use Exclusive XML Canonicalization (C14N)
        element.canonicalize(Nokogiri::XML::XML_C14N_EXCLUSIVE_1_0)
      end

      def build_signature_element(xml_doc, reference_uri, digest_value, private_key, certificate)
        # Build SignedInfo first (we need to sign it)
        signed_info = build_signed_info(xml_doc, reference_uri, digest_value)

        # Canonicalize SignedInfo for signing
        canonicalized_signed_info = canonicalize_element(signed_info)

        # Sign the canonicalized SignedInfo
        signature_value = Base64.strict_encode64(
          private_key.sign(OpenSSL::Digest::SHA1.new, canonicalized_signed_info)
        )

        # Build the complete Signature element
        signature = Nokogiri::XML::Node.new("Signature", xml_doc)
        signature.default_namespace = DS_NAMESPACE

        # Add SignedInfo
        signature.add_child(signed_info)

        # Add SignatureValue
        sig_value_node = Nokogiri::XML::Node.new("SignatureValue", xml_doc)
        sig_value_node.content = signature_value
        sig_value_node.default_namespace = DS_NAMESPACE
        signature.add_child(sig_value_node)

        # Add KeyInfo with X509Data
        signature.add_child(build_key_info(xml_doc, certificate))

        signature
      end

      def build_signed_info(xml_doc, reference_uri, digest_value)
        signed_info = Nokogiri::XML::Node.new("SignedInfo", xml_doc)
        signed_info.default_namespace = DS_NAMESPACE

        # CanonicalizationMethod
        canon_method = Nokogiri::XML::Node.new("CanonicalizationMethod", xml_doc)
        canon_method["Algorithm"] = C14N_EXCLUSIVE
        canon_method.default_namespace = DS_NAMESPACE
        signed_info.add_child(canon_method)

        # SignatureMethod
        sig_method = Nokogiri::XML::Node.new("SignatureMethod", xml_doc)
        sig_method["Algorithm"] = RSA_SHA1
        sig_method.default_namespace = DS_NAMESPACE
        signed_info.add_child(sig_method)

        # Reference
        reference = Nokogiri::XML::Node.new("Reference", xml_doc)
        reference["URI"] = "##{reference_uri}"
        reference.default_namespace = DS_NAMESPACE

        # Transforms
        transforms = Nokogiri::XML::Node.new("Transforms", xml_doc)
        transforms.default_namespace = DS_NAMESPACE

        transform1 = Nokogiri::XML::Node.new("Transform", xml_doc)
        transform1["Algorithm"] = ENVELOPED_SIGNATURE
        transform1.default_namespace = DS_NAMESPACE
        transforms.add_child(transform1)

        transform2 = Nokogiri::XML::Node.new("Transform", xml_doc)
        transform2["Algorithm"] = C14N_EXCLUSIVE
        transform2.default_namespace = DS_NAMESPACE
        transforms.add_child(transform2)

        reference.add_child(transforms)

        # DigestMethod
        digest_method = Nokogiri::XML::Node.new("DigestMethod", xml_doc)
        digest_method["Algorithm"] = SHA1_DIGEST
        digest_method.default_namespace = DS_NAMESPACE
        reference.add_child(digest_method)

        # DigestValue
        digest_value_node = Nokogiri::XML::Node.new("DigestValue", xml_doc)
        digest_value_node.content = digest_value
        digest_value_node.default_namespace = DS_NAMESPACE
        reference.add_child(digest_value_node)

        signed_info.add_child(reference)
        signed_info
      end

      def build_key_info(xml_doc, certificate)
        key_info = Nokogiri::XML::Node.new("KeyInfo", xml_doc)
        key_info.default_namespace = DS_NAMESPACE

        x509_data = Nokogiri::XML::Node.new("X509Data", xml_doc)
        x509_data.default_namespace = DS_NAMESPACE

        x509_certificate = Nokogiri::XML::Node.new("X509Certificate", xml_doc)
        # Remove PEM headers and format as single line
        cert_base64 = certificate.to_pem
                                 .gsub("-----BEGIN CERTIFICATE-----", "")
                                 .gsub("-----END CERTIFICATE-----", "")
                                 .gsub(/\s+/, "")
        x509_certificate.content = cert_base64
        x509_certificate.default_namespace = DS_NAMESPACE

        x509_data.add_child(x509_certificate)
        key_info.add_child(x509_data)
        key_info
      end

      def calculate_digest_value
        return nil unless @document.xml_signed.present?

        xml_doc = Nokogiri::XML(@document.xml_signed)
        digest_node = xml_doc.at_xpath("//ds:DigestValue", "ds" => DS_NAMESPACE)
        digest_node&.content
      end
    end
  end
end
