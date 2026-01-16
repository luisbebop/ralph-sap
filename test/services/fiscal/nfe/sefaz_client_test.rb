# frozen_string_literal: true

require "test_helper"

class Fiscal::Nfe::SefazClientTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
    @user = users(:default)
    @entity = entities(:customer_one)

    # Create a fiscal document for testing
    @document = FiscalDocument.create!(
      company: @company,
      user: @user,
      entity: @entity,
      document_type: :nfe,
      operation_type: :outgoing,
      purpose: :normal,
      series: "1",
      document_number: 1,
      issue_date: Time.current,
      nature_of_operation: "Venda de mercadoria",
      nfe_key: "35260100000000000100550010000000011123456789",
      xml_content: "<NFe><infNFe Id='NFe35260100000000000100550010000000011123456789'></infNFe></NFe>",
      xml_signed: "<NFe><infNFe Id='NFe35260100000000000100550010000000011123456789'></infNFe><Signature/></NFe>",
      status: :validated
    )

    @document.items.create!(
      company: @company,
      item_number: 1,
      product_code: "PROD001",
      product_description: "Test Product",
      ncm_code: "12345678",
      cfop_code: "5102",
      unit_of_measure: "UN",
      quantity: 1,
      unit_price: 100,
      total_value: 100
    )
  end

  # Validation tests
  test "returns error when xml_signed is blank" do
    @document.update!(xml_signed: nil)
    client = Fiscal::Nfe::SefazClient.new(@document)
    result = client.authorize

    assert_not result.success?
    assert_includes result.errors, "XML assinado e obrigatorio"
  end

  test "returns error when nfe_key is blank" do
    @document.update!(nfe_key: nil)
    client = Fiscal::Nfe::SefazClient.new(@document)
    result = client.authorize

    assert_not result.success?
    assert_includes result.errors, "Chave NFe e obrigatoria"
  end

  test "returns error when document is not validated" do
    @document.update!(status: :draft)
    client = Fiscal::Nfe::SefazClient.new(@document)
    result = client.authorize

    assert_not result.success?
    assert_includes result.errors, "Documento deve estar validado"
  end

  test "returns error when certificate is invalid" do
    @company.update!(certificate_data: nil, certificate_expires_at: nil)
    client = Fiscal::Nfe::SefazClient.new(@document)
    result = client.authorize

    assert_not result.success?
    assert_includes result.errors, "Certificado digital invalido"
  end

  test "returns error when certificate is expired" do
    @company.update!(
      certificate_data: "fake_cert_data",
      certificate_password: "test",
      certificate_expires_at: 1.day.ago
    )
    client = Fiscal::Nfe::SefazClient.new(@document)
    result = client.authorize

    assert_not result.success?
    assert_includes result.errors, "Certificado digital invalido"
  end

  # Query by key validation tests
  test "query_by_key returns error when nfe_key is blank" do
    client = Fiscal::Nfe::SefazClient.new(@document)
    result = client.query_by_key("")

    assert_not result.success?
    assert_includes result.errors, "Chave NFe e obrigatoria"
  end

  # Cancel validation tests
  test "cancel returns error when reason is blank" do
    @document.update!(status: :authorized)
    client = Fiscal::Nfe::SefazClient.new(@document)
    result = client.cancel("")

    assert_not result.success?
    assert_includes result.errors, "Motivo do cancelamento e obrigatorio"
  end

  test "cancel returns error when reason is too short" do
    @document.update!(status: :authorized)
    client = Fiscal::Nfe::SefazClient.new(@document)
    result = client.cancel("Short")

    assert_not result.success?
    assert_includes result.errors, "Motivo deve ter entre 15 e 255 caracteres"
  end

  test "cancel returns error when document is not authorized" do
    @document.update!(status: :draft)
    client = Fiscal::Nfe::SefazClient.new(@document)
    result = client.cancel("Erro no cadastro do cliente na nota fiscal")

    assert_not result.success?
    assert_includes result.errors, "NFe deve estar autorizada para cancelar"
  end

  # Service URL tests
  test "uses correct URL for SP state" do
    @company.update!(state: "SP")
    client = Fiscal::Nfe::SefazClient.new(@document, environment: :homologacao)

    url = client.send(:get_service_url, :nfe_autorizacao)
    assert_includes url, "homologacao.nfe.fazenda.sp.gov.br"
  end

  test "uses correct URL for RS state" do
    @company.update!(state: "RS")
    client = Fiscal::Nfe::SefazClient.new(@document, environment: :homologacao)

    url = client.send(:get_service_url, :nfe_autorizacao)
    assert_includes url, "nfe-homologacao.sefazrs.rs.gov.br"
  end

  test "uses SVRS URL for states without own WebService" do
    @company.update!(state: "RJ")
    client = Fiscal::Nfe::SefazClient.new(@document, environment: :homologacao)

    url = client.send(:get_service_url, :nfe_autorizacao)
    assert_includes url, "nfe-homologacao.svrs.rs.gov.br"
  end

  test "uses SVAN URL for MA state" do
    @company.update!(state: "MA")
    client = Fiscal::Nfe::SefazClient.new(@document, environment: :homologacao)

    url = client.send(:get_service_url, :nfe_autorizacao)
    assert_includes url, "sefazvirtual.fazenda.gov.br"
  end

  test "uses production URL when environment is producao" do
    @company.update!(state: "SP")
    client = Fiscal::Nfe::SefazClient.new(@document, environment: :producao)

    url = client.send(:get_service_url, :nfe_autorizacao)
    assert_includes url, "nfe.fazenda.sp.gov.br"
    assert_not_includes url, "homologacao"
  end

  # Result struct tests
  test "Result struct has all required fields" do
    result = Fiscal::Nfe::SefazClient::Result.new(
      success?: true,
      status_code: 100,
      status_message: "Autorizado",
      protocol: "123456789",
      authorization_date: Time.current,
      xml_authorized: "<xml/>",
      receipt_number: nil,
      errors: []
    )

    assert result.success?
    assert_equal 100, result.status_code
    assert_equal "Autorizado", result.status_message
    assert_equal "123456789", result.protocol
  end

  test "StatusResult struct has all required fields" do
    result = Fiscal::Nfe::SefazClient::StatusResult.new(
      success?: true,
      status_code: 107,
      status_message: "Servico em Operacao",
      average_time: "5",
      errors: []
    )

    assert result.success?
    assert_equal 107, result.status_code
    assert_equal "5", result.average_time
  end

  # State code mapping tests
  test "state_code returns correct code for SP" do
    client = Fiscal::Nfe::SefazClient.new(@document)
    assert_equal "35", client.send(:state_code, "SP")
  end

  test "state_code returns correct code for RJ" do
    client = Fiscal::Nfe::SefazClient.new(@document)
    assert_equal "33", client.send(:state_code, "RJ")
  end

  test "state_code returns default SP code for unknown state" do
    client = Fiscal::Nfe::SefazClient.new(@document)
    assert_equal "35", client.send(:state_code, "XX")
  end

  # Constants tests
  test "SEFAZ_URLS contains major states" do
    assert Fiscal::Nfe::SefazClient::SEFAZ_URLS.key?("SP")
    assert Fiscal::Nfe::SefazClient::SEFAZ_URLS.key?("MG")
    assert Fiscal::Nfe::SefazClient::SEFAZ_URLS.key?("RS")
    assert Fiscal::Nfe::SefazClient::SEFAZ_URLS.key?("BA")
    assert Fiscal::Nfe::SefazClient::SEFAZ_URLS.key?("PR")
  end

  test "SVRS_STATES contains expected states" do
    assert_includes Fiscal::Nfe::SefazClient::SVRS_STATES, "RJ"
    assert_includes Fiscal::Nfe::SefazClient::SVRS_STATES, "SC"
    assert_includes Fiscal::Nfe::SefazClient::SVRS_STATES, "DF"
    assert_includes Fiscal::Nfe::SefazClient::SVRS_STATES, "CE"
  end

  test "SVAN_STATES contains MA and PA" do
    assert_includes Fiscal::Nfe::SefazClient::SVAN_STATES, "MA"
    assert_includes Fiscal::Nfe::SefazClient::SVAN_STATES, "PA"
  end

  test "STATUS_CODES contains common codes" do
    assert_equal "Autorizado o uso da NF-e", Fiscal::Nfe::SefazClient::STATUS_CODES[100]
    assert_equal "Cancelamento de NF-e homologado", Fiscal::Nfe::SefazClient::STATUS_CODES[101]
    assert_equal "Servico em Operacao", Fiscal::Nfe::SefazClient::STATUS_CODES[107]
    assert_equal "Duplicidade de NF-e", Fiscal::Nfe::SefazClient::STATUS_CODES[204]
  end
end
