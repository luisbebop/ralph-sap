# frozen_string_literal: true

require "test_helper"

class Fiscal::Nfe::XmlSignerTest < ActiveSupport::TestCase
  setup do
    @company = companies(:acme)
    @entity = entities(:customer_one)

    # Create a fiscal document with XML content
    @fiscal_document = FiscalDocument.create!(
      company: @company,
      entity: @entity,
      user: users(:admin),
      document_type: :nfe,
      operation_type: :outgoing,
      purpose: :normal,
      series: "1",
      document_number: "1",
      issue_date: Time.current,
      nature_of_operation: "Venda de Mercadoria"
    )

    # Add an item
    @fiscal_document.items.create!(
      company: @company,
      item_number: 1,
      product_code: "PROD001",
      product_description: "Produto Teste",
      ncm_code: "84715010",
      cfop_code: "5102",
      unit_of_measure: "UN",
      quantity: 1,
      unit_price: 100.00,
      total_value: 100.00,
      icms_origin: "0",
      icms_cst: "00",
      icms_base: 100.00,
      icms_rate: 18.00,
      icms_amount: 18.00,
      pis_cst: "01",
      pis_base: 100.00,
      pis_rate: 1.65,
      pis_amount: 1.65,
      cofins_cst: "01",
      cofins_base: 100.00,
      cofins_rate: 7.60,
      cofins_amount: 7.60
    )

    # Generate NFe key and XML
    @fiscal_document.generate_nfe_key
    @fiscal_document.save!
    Fiscal::Nfe::XmlBuilder.new(@fiscal_document).call
    @fiscal_document.reload
  end

  # === Validation Tests ===

  test "returns error when XML content is missing" do
    @fiscal_document.update_column(:xml_content, nil)

    result = Fiscal::Nfe::XmlSigner.new(@fiscal_document).call

    assert_not result.success?
    assert_includes result.errors, "Documento deve ter XML gerado"
  end

  test "returns error when certificate data is missing" do
    @company.update_column(:certificate_data, nil)

    result = Fiscal::Nfe::XmlSigner.new(@fiscal_document).call

    assert_not result.success?
    assert_includes result.errors, "Empresa deve ter certificado digital"
  end

  test "returns error when certificate password is missing" do
    @company.update_columns(
      certificate_data: "fake_certificate_data",
      certificate_password: nil
    )

    result = Fiscal::Nfe::XmlSigner.new(@fiscal_document).call

    assert_not result.success?
    assert_includes result.errors, "Senha do certificado e obrigatoria"
  end

  test "returns error when certificate is expired" do
    @company.update_columns(
      certificate_data: "fake_certificate_data",
      certificate_password: "12345",
      certificate_expires_at: 1.day.ago
    )

    result = Fiscal::Nfe::XmlSigner.new(@fiscal_document).call

    assert_not result.success?
    assert_includes result.errors, "Certificado expirado"
  end

  # === Signature Tests with Real Certificate ===
  # Note: These tests require a real test certificate to pass.
  # In a real environment, you would use a test certificate.

  test "signs XML successfully with valid certificate" do
    skip "Requires a valid test certificate" unless valid_test_certificate_available?

    setup_test_certificate

    result = Fiscal::Nfe::XmlSigner.new(@fiscal_document).call

    assert result.success?
    assert_not_nil result.xml
    assert_not_nil result.digest_value
    assert_empty result.errors

    # Verify the signed XML was saved
    @fiscal_document.reload
    assert_not_nil @fiscal_document.xml_signed
    assert_not_nil @fiscal_document.digest_value
  end

  test "signed XML contains Signature element" do
    skip "Requires a valid test certificate" unless valid_test_certificate_available?

    setup_test_certificate

    result = Fiscal::Nfe::XmlSigner.new(@fiscal_document).call
    assert result.success?

    xml_doc = Nokogiri::XML(result.xml)
    signature = xml_doc.at_xpath("//ds:Signature", "ds" => "http://www.w3.org/2000/09/xmldsig#")

    assert_not_nil signature, "Signature element should be present"
  end

  test "signed XML contains SignedInfo with correct algorithms" do
    skip "Requires a valid test certificate" unless valid_test_certificate_available?

    setup_test_certificate

    result = Fiscal::Nfe::XmlSigner.new(@fiscal_document).call
    xml_doc = Nokogiri::XML(result.xml)

    signed_info = xml_doc.at_xpath("//ds:SignedInfo", "ds" => "http://www.w3.org/2000/09/xmldsig#")
    assert_not_nil signed_info

    # Check CanonicalizationMethod
    canon_method = signed_info.at_xpath("ds:CanonicalizationMethod", "ds" => "http://www.w3.org/2000/09/xmldsig#")
    assert_not_nil canon_method
    assert_equal "http://www.w3.org/2001/10/xml-exc-c14n#", canon_method["Algorithm"]

    # Check SignatureMethod
    sig_method = signed_info.at_xpath("ds:SignatureMethod", "ds" => "http://www.w3.org/2000/09/xmldsig#")
    assert_not_nil sig_method
    assert_equal "http://www.w3.org/2000/09/xmldsig#rsa-sha1", sig_method["Algorithm"]
  end

  test "signed XML contains Reference with transforms" do
    skip "Requires a valid test certificate" unless valid_test_certificate_available?

    setup_test_certificate

    result = Fiscal::Nfe::XmlSigner.new(@fiscal_document).call
    xml_doc = Nokogiri::XML(result.xml)

    reference = xml_doc.at_xpath("//ds:Reference", "ds" => "http://www.w3.org/2000/09/xmldsig#")
    assert_not_nil reference

    # Reference URI should point to infNFe Id
    assert reference["URI"].start_with?("#NFe")

    # Check transforms
    transforms = reference.xpath("ds:Transforms/ds:Transform", "ds" => "http://www.w3.org/2000/09/xmldsig#")
    assert_equal 2, transforms.count

    transform_algorithms = transforms.map { |t| t["Algorithm"] }
    assert_includes transform_algorithms, "http://www.w3.org/2000/09/xmldsig#enveloped-signature"
    assert_includes transform_algorithms, "http://www.w3.org/2001/10/xml-exc-c14n#"
  end

  test "signed XML contains DigestValue" do
    skip "Requires a valid test certificate" unless valid_test_certificate_available?

    setup_test_certificate

    result = Fiscal::Nfe::XmlSigner.new(@fiscal_document).call
    xml_doc = Nokogiri::XML(result.xml)

    digest_value = xml_doc.at_xpath("//ds:DigestValue", "ds" => "http://www.w3.org/2000/09/xmldsig#")
    assert_not_nil digest_value
    assert_not_empty digest_value.content
  end

  test "signed XML contains SignatureValue" do
    skip "Requires a valid test certificate" unless valid_test_certificate_available?

    setup_test_certificate

    result = Fiscal::Nfe::XmlSigner.new(@fiscal_document).call
    xml_doc = Nokogiri::XML(result.xml)

    signature_value = xml_doc.at_xpath("//ds:SignatureValue", "ds" => "http://www.w3.org/2000/09/xmldsig#")
    assert_not_nil signature_value
    assert_not_empty signature_value.content
  end

  test "signed XML contains KeyInfo with X509Certificate" do
    skip "Requires a valid test certificate" unless valid_test_certificate_available?

    setup_test_certificate

    result = Fiscal::Nfe::XmlSigner.new(@fiscal_document).call
    xml_doc = Nokogiri::XML(result.xml)

    key_info = xml_doc.at_xpath("//ds:KeyInfo", "ds" => "http://www.w3.org/2000/09/xmldsig#")
    assert_not_nil key_info

    x509_data = key_info.at_xpath("ds:X509Data", "ds" => "http://www.w3.org/2000/09/xmldsig#")
    assert_not_nil x509_data

    x509_certificate = x509_data.at_xpath("ds:X509Certificate", "ds" => "http://www.w3.org/2000/09/xmldsig#")
    assert_not_nil x509_certificate
    assert_not_empty x509_certificate.content
  end

  # === Error Handling Tests ===

  test "returns error for invalid certificate password" do
    @company.update_columns(
      certificate_data: generate_dummy_pkcs12,
      certificate_password: "wrong_password",
      certificate_expires_at: 1.year.from_now
    )

    result = Fiscal::Nfe::XmlSigner.new(@fiscal_document).call

    assert_not result.success?
    assert result.errors.any? { |e| e.include?("certificado") }
  end

  test "returns error for corrupted certificate data" do
    @company.update_columns(
      certificate_data: "not_a_valid_certificate",
      certificate_password: "12345",
      certificate_expires_at: 1.year.from_now
    )

    result = Fiscal::Nfe::XmlSigner.new(@fiscal_document).call

    assert_not result.success?
    assert result.errors.any?
  end

  private

  def valid_test_certificate_available?
    # Check if a test certificate file exists
    test_cert_path = Rails.root.join("test", "fixtures", "files", "test_certificate.pfx")
    File.exist?(test_cert_path)
  end

  def setup_test_certificate
    test_cert_path = Rails.root.join("test", "fixtures", "files", "test_certificate.pfx")
    @company.update!(
      certificate_data: File.binread(test_cert_path),
      certificate_password: ENV.fetch("TEST_CERT_PASSWORD", "123456"),
      certificate_expires_at: 1.year.from_now
    )
  end

  def generate_dummy_pkcs12
    # Generate a self-signed certificate for testing
    key = OpenSSL::PKey::RSA.new(2048)
    cert = OpenSSL::X509::Certificate.new
    cert.version = 2
    cert.serial = 1
    cert.subject = OpenSSL::X509::Name.parse("/CN=Test Certificate/O=Test/C=BR")
    cert.issuer = cert.subject
    cert.public_key = key.public_key
    cert.not_before = Time.current
    cert.not_after = 1.year.from_now
    cert.sign(key, OpenSSL::Digest::SHA256.new)

    OpenSSL::PKCS12.create("test_password", "Test", key, cert).to_der
  end
end
