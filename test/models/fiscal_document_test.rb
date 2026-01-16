# frozen_string_literal: true

require "test_helper"

class FiscalDocumentTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
    @customer = entities(:customer_one)
    @supplier = entities(:supplier_one)
    @user = users(:default)
    Current.company = @company
  end

  # Validations

  test "valid fiscal document" do
    doc = FiscalDocument.new(
      company: @company,
      entity: @customer,
      user: @user,
      series: "1",
      issue_date: Time.current,
      nature_of_operation: "Venda de mercadoria",
      operation_type: :outgoing
    )
    assert doc.valid?
  end

  test "requires entity" do
    doc = FiscalDocument.new(
      company: @company,
      user: @user,
      series: "1",
      issue_date: Time.current,
      nature_of_operation: "Venda"
    )
    assert_not doc.valid?
    assert doc.errors[:entity].any?
  end

  test "requires nature_of_operation" do
    doc = FiscalDocument.new(
      company: @company,
      entity: @customer,
      user: @user,
      series: "1",
      issue_date: Time.current
    )
    assert_not doc.valid?
    assert doc.errors[:nature_of_operation].any?
  end

  test "nfe_key must be unique per company" do
    existing = fiscal_documents(:nfe_validated)
    doc = FiscalDocument.new(
      company: @company,
      entity: @customer,
      user: @user,
      series: "1",
      issue_date: Time.current,
      nature_of_operation: "Venda",
      nfe_key: existing.nfe_key
    )
    assert_not doc.valid?
    assert doc.errors[:nfe_key].any?
  end

  test "nfe_key must have 44 digits" do
    doc = FiscalDocument.new(
      company: @company,
      entity: @customer,
      user: @user,
      series: "1",
      issue_date: Time.current,
      nature_of_operation: "Venda",
      nfe_key: "12345" # Too short
    )
    assert_not doc.valid?
    assert_includes doc.errors[:nfe_key], "deve conter exatamente 44 digitos numericos"
  end

  test "validates entity type matches operation for outgoing" do
    doc = FiscalDocument.new(
      company: @company,
      entity: @supplier, # Should be customer for outgoing
      user: @user,
      series: "1",
      issue_date: Time.current,
      nature_of_operation: "Venda",
      operation_type: :outgoing
    )
    assert_not doc.valid?
    assert_includes doc.errors[:entity], "deve ser um cliente para operacoes de saida"
  end

  test "validates entity type matches operation for incoming" do
    doc = FiscalDocument.new(
      company: @company,
      entity: @customer, # Should be supplier for incoming
      user: @user,
      series: "1",
      issue_date: Time.current,
      nature_of_operation: "Compra",
      operation_type: :incoming
    )
    assert_not doc.valid?
    assert_includes doc.errors[:entity], "deve ser um fornecedor para operacoes de entrada"
  end

  # Enums

  test "document_type enum" do
    doc = FiscalDocument.new
    doc.document_type = :nfe
    assert doc.nfe?

    doc.document_type = :nfce
    assert doc.nfce?

    doc.document_type = :nfse
    assert doc.nfse?
  end

  test "operation_type enum" do
    doc = FiscalDocument.new
    doc.operation_type = :incoming
    assert doc.operation_incoming?

    doc.operation_type = :outgoing
    assert doc.operation_outgoing?
  end

  test "status enum" do
    doc = FiscalDocument.new
    doc.status = :draft
    assert doc.draft?

    doc.status = :authorized
    assert doc.authorized?

    doc.status = :cancelled
    assert doc.cancelled?
  end

  test "purpose enum" do
    doc = FiscalDocument.new
    doc.purpose = :normal
    assert doc.purpose_normal?

    doc.purpose = :return
    assert doc.purpose_return?
  end

  # Labels

  test "status_label" do
    doc = FiscalDocument.new(status: :draft)
    assert_equal "Rascunho", doc.status_label

    doc.status = :authorized
    assert_equal "Autorizado", doc.status_label

    doc.status = :cancelled
    assert_equal "Cancelado", doc.status_label
  end

  test "document_type_label" do
    doc = FiscalDocument.new(document_type: :nfe)
    assert_equal "NF-e", doc.document_type_label

    doc.document_type = :nfce
    assert_equal "NFC-e", doc.document_type_label

    doc.document_type = :nfse
    assert_equal "NFS-e", doc.document_type_label
  end

  test "operation_type_label" do
    doc = FiscalDocument.new(operation_type: :incoming)
    assert_equal "Entrada", doc.operation_type_label

    doc.operation_type = :outgoing
    assert_equal "Saida", doc.operation_type_label
  end

  # Helper methods

  test "formatted_document_number" do
    doc = FiscalDocument.new(document_number: "123")
    assert_equal "000000123", doc.formatted_document_number

    doc.document_number = nil
    assert_equal "-", doc.formatted_document_number
  end

  test "full_document_number" do
    doc = FiscalDocument.new(document_number: "123", series: "1")
    assert_equal "000000123/1", doc.full_document_number
  end

  test "formatted_nfe_key" do
    doc = FiscalDocument.new(nfe_key: "35260112345678000123550010000001001234567890")
    assert_equal "3526 0112 3456 7800 0123 5500 1000 0001 0012 3456 7890", doc.formatted_nfe_key

    doc.nfe_key = nil
    assert_equal "-", doc.formatted_nfe_key
  end

  test "short_nfe_key" do
    doc = FiscalDocument.new(nfe_key: "35260112345678000123550010000001001234567890")
    assert_equal "35260112...34567890", doc.short_nfe_key
  end

  test "editable?" do
    doc = FiscalDocument.new(status: :draft)
    assert doc.editable?

    doc.status = :validated
    assert doc.editable?

    doc.status = :rejected
    assert doc.editable?

    doc.status = :authorized
    assert_not doc.editable?

    doc.status = :cancelled
    assert_not doc.editable?
  end

  test "can_send_to_sefaz?" do
    doc = fiscal_documents(:nfe_draft)
    assert doc.can_send_to_sefaz?

    doc = fiscal_documents(:nfe_validated)
    assert doc.can_send_to_sefaz?

    doc = fiscal_documents(:nfe_authorized)
    assert_not doc.can_send_to_sefaz?
  end

  test "can_cancel?" do
    doc = FiscalDocument.new(status: :authorized)
    assert doc.can_cancel?

    doc.status = :draft
    assert_not doc.can_cancel?

    doc.status = :cancelled
    assert_not doc.can_cancel?
  end

  test "total_taxes" do
    doc = FiscalDocument.new(
      icms_amount: 100,
      icms_st_amount: 50,
      ipi_amount: 30,
      pis_amount: 10,
      cofins_amount: 40,
      iss_amount: 0,
      ii_amount: 0
    )
    assert_equal 230.to_d, doc.total_taxes
  end

  test "total_withholdings" do
    doc = FiscalDocument.new(
      irrf_amount: 15,
      csll_amount: 10,
      inss_amount: 20,
      pis_withholding: 5,
      cofins_withholding: 25
    )
    assert_equal 75.to_d, doc.total_withholdings
  end

  # NFe key generation

  test "generate_nfe_key" do
    doc = FiscalDocument.new(
      company: @company,
      entity: @customer,
      user: @user,
      document_type: :nfe,
      series: "1",
      document_number: "1",
      issue_date: Time.current
    )

    key = doc.generate_nfe_key
    assert_not_nil key
    assert_equal 44, key.length
    assert_match(/^\d{44}$/, key)
  end

  # Status workflow

  test "validate! transitions from draft to validated" do
    doc = fiscal_documents(:nfe_draft)
    assert doc.draft?

    result = doc.validate!
    assert result
    assert doc.validated?
  end

  test "validate! fails without items" do
    doc = FiscalDocument.create!(
      company: @company,
      entity: @customer,
      user: @user,
      series: "1",
      issue_date: Time.current,
      nature_of_operation: "Venda",
      operation_type: :outgoing
    )
    assert doc.draft?

    result = doc.validate!
    assert_not result
    assert doc.draft? # Status unchanged
  end

  test "mark_as_sent! transitions from validated to sent_to_sefaz" do
    doc = fiscal_documents(:nfe_validated)
    doc.mark_as_sent!
    assert doc.sent_to_sefaz?
  end

  test "authorize! updates document with SEFAZ response" do
    doc = fiscal_documents(:nfe_validated)
    doc.mark_as_sent!

    doc.authorize!(
      protocol: "135260000999999",
      authorization_date: Time.current,
      status_code: "100",
      status_message: "Autorizado o uso da NF-e"
    )

    assert doc.authorized?
    assert_equal "135260000999999", doc.protocol_number
    assert_equal "100", doc.sefaz_status_code
    assert_equal "Autorizado o uso da NF-e", doc.sefaz_status_message
  end

  test "reject! updates document with rejection info" do
    doc = fiscal_documents(:nfe_validated)
    doc.mark_as_sent!

    doc.reject!(
      status_code: "302",
      status_message: "Irregularidade fiscal do emitente"
    )

    assert doc.rejected?
    assert_equal "302", doc.sefaz_status_code
    assert_equal "Irregularidade fiscal do emitente", doc.sefaz_status_message
  end

  test "cancel! transitions authorized to cancelled" do
    doc = fiscal_documents(:nfe_authorized)
    assert doc.authorized?

    result = doc.cancel!(
      user: @user,
      reason: "Erro de digitacao",
      protocol: "135260000888888"
    )

    assert result
    assert doc.cancelled?
    assert_equal @user.id, doc.cancelled_by_id
    assert_equal "Erro de digitacao", doc.cancellation_reason
    assert_equal "135260000888888", doc.cancellation_protocol
    assert_not_nil doc.cancelled_at
  end

  # Scopes

  test "scope ordered" do
    docs = FiscalDocument.ordered
    assert docs.first.issue_date >= docs.last.issue_date
  end

  test "scope by_status" do
    drafts = FiscalDocument.by_status(:draft)
    drafts.each { |d| assert d.draft? }
  end

  test "scope by_type" do
    nfes = FiscalDocument.by_type(:nfe)
    nfes.each { |d| assert d.nfe? }
  end

  test "scope by_operation" do
    outgoing = FiscalDocument.by_operation(:outgoing)
    outgoing.each { |d| assert d.operation_outgoing? }
  end

  test "scope pending_authorization" do
    pending = FiscalDocument.pending_authorization
    pending.each do |d|
      assert d.draft? || d.validated? || d.sent_to_sefaz?
    end
  end

  # Formatted amounts

  test "formatted_total_nfe" do
    doc = FiscalDocument.new(total_nfe: 1234.56)
    assert_equal "R$ 1.234,56", doc.formatted_total_nfe
  end

  test "formatted_total_taxes" do
    doc = FiscalDocument.new(
      icms_amount: 180,
      pis_amount: 16.50,
      cofins_amount: 76
    )
    assert_match(/R\$\s*272,50/, doc.formatted_total_taxes)
  end
end
