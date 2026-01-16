# frozen_string_literal: true

require "test_helper"

class Fiscal::Nfe::AuthorizationWorkflowServiceTest < ActiveSupport::TestCase
  setup do
    @company = companies(:acme)
    @user = users(:admin)
    Current.company = @company
    Current.user = @user

    # Create customer entity
    @customer = Entity.create!(
      company: @company,
      entity_type: :customer,
      document_type: :cnpj,
      document_number: "11.222.333/0001-81",
      name: "Cliente Teste Ltda",
      trade_name: "Cliente Teste",
      email: "cliente@teste.com",
      phone: "(11) 3333-4444",
      street: "Rua dos Testes",
      number: "100",
      neighborhood: "Centro",
      city: "Sao Paulo",
      state: "SP",
      zip_code: "01000-000",
      country: "Brasil",
      state_registration: "123456789012",
      active: true
    )

    # Create fiscal document
    @fiscal_document = FiscalDocument.create!(
      company: @company,
      entity: @customer,
      user: @user,
      document_type: :nfe,
      operation_type: :outgoing,
      purpose: :normal,
      series: "1",
      document_number: 1,
      issue_date: Time.current,
      departure_date: Time.current,
      nature_of_operation: "Venda de mercadoria",
      freight_mode: 9,
      payment_indicator: 0,
      payment_method: 1
    )

    # Create fiscal document item
    FiscalDocumentItem.create!(
      fiscal_document: @fiscal_document,
      item_number: 1,
      product_code: "PROD001",
      product_description: "Produto Teste",
      ncm_code: "84719012",
      cfop_code: "5102",
      unit_of_measure: "UN",
      quantity: 10,
      unit_price: 100.00,
      total_value: 1000.00,
      icms_origin: "0",
      icms_cst: "00",
      icms_rate: 18.00,
      icms_base: 1000.00,
      icms_amount: 180.00,
      pis_cst: "01",
      pis_rate: 1.65,
      pis_base: 1000.00,
      pis_amount: 16.50,
      cofins_cst: "01",
      cofins_rate: 7.60,
      cofins_base: 1000.00,
      cofins_amount: 76.00
    )

    @fiscal_document.reload
  end

  # === Validation Tests ===

  test "raises error when document is nil" do
    # Creating service with nil document will raise NoMethodError
    assert_raises(NoMethodError) do
      Fiscal::Nfe::AuthorizationWorkflowService.new(nil)
    end
  end

  test "returns error when document already authorized" do
    @fiscal_document.update!(status: :authorized)

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.authorize

    assert_not result.success?
    assert_includes result.errors, "Documento ja autorizado"
  end

  test "returns error when document is cancelled" do
    @fiscal_document.update!(status: :cancelled)

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.authorize

    assert_not result.success?
    assert_includes result.errors, "Documento cancelado"
  end

  test "validates required fields" do
    # Use update_column to bypass validation
    @fiscal_document.update_column(:nature_of_operation, nil)
    @fiscal_document.reload

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.authorize

    assert_not result.success?
    assert result.errors.any? { |e| e.include?("Natureza da operacao") }
  end

  test "validates document must have items" do
    @fiscal_document.items.destroy_all

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.authorize

    assert_not result.success?
    assert result.errors.any? { |e| e.include?("pelo menos um item") }
  end

  test "validates certificate is required" do
    @company.update!(certificate_data: nil)

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.authorize

    assert_not result.success?
    assert result.errors.any? { |e| e.include?("Certificado") }
  end

  test "validates item required fields" do
    @fiscal_document.items.first.update!(ncm_code: nil)

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.authorize

    assert_not result.success?
    assert result.errors.any? { |e| e.include?("NCM") }
  end

  # === Cancellation Validation Tests ===

  test "cancel returns error for non-authorized document" do
    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.cancel(reason: "Motivo do cancelamento teste")

    assert_not result.success?
    assert_includes result.errors, "NFe deve estar autorizada para cancelar"
  end

  test "cancel returns error for already cancelled document" do
    # First make authorized, then cancelled
    @fiscal_document.update_columns(
      status: FiscalDocument.statuses[:cancelled],
      cancelled_at: Time.current,
      authorization_date: 1.hour.ago
    )
    @fiscal_document.reload

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.cancel(reason: "Motivo do cancelamento teste")

    assert_not result.success?
    assert_includes result.errors, "NFe ja foi cancelada"
  end

  test "cancel validates reason presence" do
    @fiscal_document.update!(status: :authorized, authorization_date: Time.current)

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.cancel(reason: "")

    assert_not result.success?
    assert result.errors.any? { |e| e.include?("obrigatorio") }
  end

  test "cancel validates reason minimum length" do
    @fiscal_document.update!(status: :authorized, authorization_date: Time.current)

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.cancel(reason: "Curto")

    assert_not result.success?
    assert result.errors.any? { |e| e.include?("15 caracteres") }
  end

  test "cancel validates reason maximum length" do
    @fiscal_document.update!(status: :authorized, authorization_date: Time.current)

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.cancel(reason: "A" * 300)

    assert_not result.success?
    assert result.errors.any? { |e| e.include?("255 caracteres") }
  end

  test "cancel checks deadline expiration" do
    @fiscal_document.update!(
      status: :authorized,
      authorization_date: 48.hours.ago
    )

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.cancel(reason: "Motivo valido para cancelamento")

    assert_not result.success?
    assert result.errors.any? { |e| e.include?("Prazo para cancelamento expirado") }
    assert result.warnings.any? { |w| w.include?("carta de correcao") }
  end

  # === Cancellation Helper Methods Tests ===

  test "cancellation_allowed returns false for non-authorized document" do
    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    assert_not service.cancellation_allowed?
  end

  test "cancellation_allowed returns false for cancelled document" do
    @fiscal_document.update!(status: :cancelled)

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    assert_not service.cancellation_allowed?
  end

  test "cancellation_allowed returns false when past deadline" do
    @fiscal_document.update!(
      status: :authorized,
      authorization_date: 48.hours.ago
    )

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    assert_not service.cancellation_allowed?
  end

  test "cancellation_allowed returns true within deadline" do
    @fiscal_document.update!(
      status: :authorized,
      authorization_date: 12.hours.ago
    )

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    assert service.cancellation_allowed?
  end

  test "cancellation_hours_remaining returns correct value" do
    @fiscal_document.update!(
      status: :authorized,
      authorization_date: 10.hours.ago
    )

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    remaining = service.cancellation_hours_remaining

    assert_equal 14, remaining # 24 - 10 = 14 hours
  end

  test "cancellation_hours_remaining returns zero when not allowed" do
    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    assert_equal 0, service.cancellation_hours_remaining
  end

  # === Prepare for Submission Tests ===

  test "prepare_for_submission validates document" do
    @fiscal_document.items.destroy_all

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.prepare_for_submission

    assert_not result.success?
    assert result.errors.any? { |e| e.include?("item") }
  end

  test "prepare_for_submission returns error for authorized document" do
    @fiscal_document.update!(status: :authorized)

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.prepare_for_submission

    assert_not result.success?
    assert_includes result.errors, "Documento ja autorizado"
  end

  # === Retry Authorization Tests ===

  test "retry_authorization returns error for authorized document" do
    @fiscal_document.update!(status: :authorized)

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.retry_authorization

    assert_not result.success?
    assert_includes result.errors, "Documento ja autorizado"
  end

  test "retry_authorization returns error for cancelled document" do
    @fiscal_document.update!(status: :cancelled)

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.retry_authorization

    assert_not result.success?
    assert_includes result.errors, "Documento cancelado"
  end

  # === Query Authorization Tests ===

  test "query_authorization_result returns error without key or receipt" do
    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    result = service.query_authorization_result

    assert_not result.success?
    assert result.errors.any? { |e| e.include?("Chave NFe ou recibo") }
  end

  # === Environment Tests ===

  test "uses homologacao environment by default" do
    @company.update!(nfe_environment: :homologacao)

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    # Environment is set correctly in the service
    assert_equal :homologacao, service.instance_variable_get(:@environment)
  end

  test "uses producao environment when configured" do
    @company.update!(nfe_environment: :producao)

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
    assert_equal :producao, service.instance_variable_get(:@environment)
  end

  test "allows environment override" do
    @company.update!(nfe_environment: :homologacao)

    service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document, environment: :producao)
    assert_equal :producao, service.instance_variable_get(:@environment)
  end

  # === Result Struct Tests ===

  test "Result struct has all expected fields" do
    result = Fiscal::Nfe::AuthorizationWorkflowService::Result.new(
      success?: true,
      status_code: 100,
      status_message: "Autorizado",
      protocol: "123456789012345",
      nfe_key: "12345678901234567890123456789012345678901234",
      errors: [],
      warnings: ["Aviso teste"]
    )

    assert result.success?
    assert_equal 100, result.status_code
    assert_equal "Autorizado", result.status_message
    assert_equal "123456789012345", result.protocol
    assert_equal "12345678901234567890123456789012345678901234", result.nfe_key
    assert_empty result.errors
    assert_equal ["Aviso teste"], result.warnings
  end

  test "BatchResult struct has all expected fields" do
    result = Fiscal::Nfe::AuthorizationWorkflowService::BatchResult.new(
      success?: false,
      batch_received?: true,
      receipt_number: "123456",
      status_code: 103,
      status_message: "Lote recebido",
      errors: []
    )

    assert_not result.success?
    assert result.batch_received?
    assert_equal "123456", result.receipt_number
    assert_equal 103, result.status_code
    assert_equal "Lote recebido", result.status_message
    assert_empty result.errors
  end

  # === Constants Tests ===

  test "has correct cancellation deadline" do
    assert_equal 24, Fiscal::Nfe::AuthorizationWorkflowService::CANCELLATION_DEADLINE_HOURS
  end

  test "has retry configuration" do
    assert_equal 3, Fiscal::Nfe::AuthorizationWorkflowService::MAX_RETRIES
    assert_equal 5, Fiscal::Nfe::AuthorizationWorkflowService::RETRY_DELAY
  end
end
