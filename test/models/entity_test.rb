# frozen_string_literal: true

require "test_helper"

class EntityTest < ActiveSupport::TestCase
  def setup
    @company = companies(:default)
    Current.company = @company
  end

  def teardown
    Current.company = nil
  end

  # Valid CPF: 529.982.247-25 (valid mod-11 check)
  VALID_CPF = "52998224725"
  # Invalid CPF (wrong check digits)
  INVALID_CPF = "12345678901"
  # Valid CNPJ: 11.222.333/0001-81 (valid mod-11 check)
  VALID_CNPJ = "11222333000181"
  # Invalid CNPJ (wrong check digits)
  INVALID_CNPJ = "11222333000100"

  # ===== Validations =====

  test "should be valid with required attributes (CPF)" do
    entity = Entity.new(
      company: @company,
      name: "Joao da Silva",
      document_type: :cpf,
      document_number: VALID_CPF,
      entity_type: :customer
    )
    assert entity.valid?, entity.errors.full_messages.join(", ")
  end

  test "should be valid with required attributes (CNPJ)" do
    entity = Entity.new(
      company: @company,
      name: "Empresa Teste Ltda",
      document_type: :cnpj,
      document_number: VALID_CNPJ,
      entity_type: :supplier
    )
    assert entity.valid?, entity.errors.full_messages.join(", ")
  end

  test "should require name" do
    entity = Entity.new(
      company: @company,
      document_type: :cpf,
      document_number: VALID_CPF,
      entity_type: :customer
    )
    assert_not entity.valid?
    assert_includes entity.errors[:name], "can't be blank"
  end

  test "should require document_number" do
    entity = Entity.new(
      company: @company,
      name: "Test Entity",
      document_type: :cpf,
      entity_type: :customer
    )
    assert_not entity.valid?
    assert_includes entity.errors[:document_number], "can't be blank"
  end

  test "should validate CPF format" do
    entity = Entity.new(
      company: @company,
      name: "Test Entity",
      document_type: :cpf,
      document_number: INVALID_CPF,
      entity_type: :customer
    )
    assert_not entity.valid?
    assert_includes entity.errors[:document_number], "CPF invalido"
  end

  test "should validate CNPJ format" do
    entity = Entity.new(
      company: @company,
      name: "Test Entity",
      document_type: :cnpj,
      document_number: INVALID_CNPJ,
      entity_type: :supplier
    )
    assert_not entity.valid?
    assert_includes entity.errors[:document_number], "CNPJ invalido"
  end

  test "should reject CPF with all same digits" do
    entity = Entity.new(
      company: @company,
      name: "Test Entity",
      document_type: :cpf,
      document_number: "11111111111",
      entity_type: :customer
    )
    assert_not entity.valid?
    assert_includes entity.errors[:document_number], "CPF invalido"
  end

  test "should reject CNPJ with all same digits" do
    entity = Entity.new(
      company: @company,
      name: "Test Entity",
      document_type: :cnpj,
      document_number: "11111111111111",
      entity_type: :supplier
    )
    assert_not entity.valid?
    assert_includes entity.errors[:document_number], "CNPJ invalido"
  end

  test "should normalize document_number removing non-digits" do
    entity = Entity.new(
      company: @company,
      name: "Test Entity",
      document_type: :cpf,
      document_number: "529.982.247-25",
      entity_type: :customer
    )
    entity.valid?
    assert_equal VALID_CPF, entity.document_number
  end

  test "should require unique document_number per company" do
    Entity.create!(
      company: @company,
      name: "Entity 1",
      document_type: :cpf,
      document_number: VALID_CPF,
      entity_type: :customer
    )

    duplicate = Entity.new(
      company: @company,
      name: "Entity 2",
      document_type: :cpf,
      document_number: VALID_CPF,
      entity_type: :customer
    )
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:document_number], "ja cadastrado"
  end

  test "should validate email format" do
    entity = Entity.new(
      company: @company,
      name: "Test Entity",
      document_type: :cpf,
      document_number: VALID_CPF,
      entity_type: :customer,
      email: "invalid-email"
    )
    assert_not entity.valid?
    assert entity.errors[:email].present?
  end

  test "should accept valid email" do
    entity = Entity.new(
      company: @company,
      name: "Test Entity",
      document_type: :cpf,
      document_number: VALID_CPF,
      entity_type: :customer,
      email: "valid@email.com"
    )
    assert entity.valid?, entity.errors.full_messages.join(", ")
  end

  test "should validate state length" do
    entity = Entity.new(
      company: @company,
      name: "Test Entity",
      document_type: :cpf,
      document_number: VALID_CPF,
      entity_type: :customer,
      state: "SAO"
    )
    assert_not entity.valid?
    assert entity.errors[:state].present?
  end

  # ===== Enums =====

  test "should have entity_type enum" do
    assert_equal 0, Entity.entity_types[:customer]
    assert_equal 1, Entity.entity_types[:supplier]
    assert_equal 2, Entity.entity_types[:both]
  end

  test "should have document_type enum" do
    assert_equal 0, Entity.document_types[:cpf]
    assert_equal 1, Entity.document_types[:cnpj]
  end

  test "should have bank_account_type enum" do
    assert_equal 0, Entity.bank_account_types[:conta_corrente]
    assert_equal 1, Entity.bank_account_types[:poupanca]
  end

  # ===== Scopes =====

  test "customers scope should include customer and both types" do
    customer = Entity.create!(
      company: @company,
      name: "Customer Only",
      document_type: :cpf,
      document_number: VALID_CPF,
      entity_type: :customer
    )
    both = Entity.create!(
      company: @company,
      name: "Both Types",
      document_type: :cnpj,
      document_number: VALID_CNPJ,
      entity_type: :both
    )

    customers = @company.entities.customers
    assert_includes customers, customer
    assert_includes customers, both
  end

  test "suppliers scope should include supplier and both types" do
    supplier = Entity.create!(
      company: @company,
      name: "Supplier Only",
      document_type: :cpf,
      document_number: VALID_CPF,
      entity_type: :supplier
    )
    both = Entity.create!(
      company: @company,
      name: "Both Types",
      document_type: :cnpj,
      document_number: VALID_CNPJ,
      entity_type: :both
    )

    suppliers = @company.entities.suppliers
    assert_includes suppliers, supplier
    assert_includes suppliers, both
  end

  test "active scope should return only active entities" do
    active = Entity.create!(
      company: @company,
      name: "Active Entity",
      document_type: :cpf,
      document_number: VALID_CPF,
      entity_type: :customer,
      active: true
    )
    inactive = Entity.create!(
      company: @company,
      name: "Inactive Entity",
      document_type: :cnpj,
      document_number: VALID_CNPJ,
      entity_type: :customer,
      active: false
    )

    actives = @company.entities.active
    assert_includes actives, active
    assert_not_includes actives, inactive
  end

  # ===== Helper Methods =====

  test "formatted_document should format CPF correctly" do
    entity = Entity.new(
      document_type: :cpf,
      document_number: VALID_CPF
    )
    assert_equal "529.982.247-25", entity.formatted_document
  end

  test "formatted_document should format CNPJ correctly" do
    entity = Entity.new(
      document_type: :cnpj,
      document_number: VALID_CNPJ
    )
    assert_equal "11.222.333/0001-81", entity.formatted_document
  end

  test "display_name should return trade_name if present" do
    entity = Entity.new(name: "Razao Social", trade_name: "Nome Fantasia")
    assert_equal "Nome Fantasia", entity.display_name
  end

  test "display_name should return name if trade_name is blank" do
    entity = Entity.new(name: "Razao Social", trade_name: nil)
    assert_equal "Razao Social", entity.display_name
  end

  test "entity_type_label should return correct Portuguese label" do
    customer = Entity.new(entity_type: :customer)
    supplier = Entity.new(entity_type: :supplier)
    both = Entity.new(entity_type: :both)

    assert_equal "Cliente", customer.entity_type_label
    assert_equal "Fornecedor", supplier.entity_type_label
    assert_equal "Cliente/Fornecedor", both.entity_type_label
  end

  test "document_type_label should return correct label" do
    cpf_entity = Entity.new(document_type: :cpf)
    cnpj_entity = Entity.new(document_type: :cnpj)

    assert_equal "CPF (Pessoa Fisica)", cpf_entity.document_type_label
    assert_equal "CNPJ (Pessoa Juridica)", cnpj_entity.document_type_label
  end

  test "is_customer? should return true for customer and both" do
    customer = Entity.new(entity_type: :customer)
    supplier = Entity.new(entity_type: :supplier)
    both = Entity.new(entity_type: :both)

    assert customer.is_customer?
    assert_not supplier.is_customer?
    assert both.is_customer?
  end

  test "is_supplier? should return true for supplier and both" do
    customer = Entity.new(entity_type: :customer)
    supplier = Entity.new(entity_type: :supplier)
    both = Entity.new(entity_type: :both)

    assert_not customer.is_supplier?
    assert supplier.is_supplier?
    assert both.is_supplier?
  end

  test "full_address should concatenate address fields" do
    entity = Entity.new(
      street: "Rua das Flores",
      number: "123",
      complement: "Sala 1",
      neighborhood: "Centro",
      city: "Sao Paulo",
      state: "SP",
      zip_code: "01234-567"
    )
    expected = "Rua das Flores, 123, Sala 1, Centro, Sao Paulo - SP, 01234-567"
    assert_equal expected, entity.full_address
  end

  test "formatted_credit_limit should format as Brazilian currency" do
    entity = Entity.new(credit_limit: 10_000.50)
    assert_equal "R$ 10.000,50", entity.formatted_credit_limit
  end

  test "formatted_credit_limit should return R$ 0,00 for nil or zero" do
    entity = Entity.new(credit_limit: nil)
    assert_equal "R$ 0,00", entity.formatted_credit_limit

    entity.credit_limit = 0
    assert_equal "R$ 0,00", entity.formatted_credit_limit
  end

  test "icms_contributor_label should return correct label" do
    entity = Entity.new(icms_contributor: 1)
    assert_equal "Contribuinte ICMS", entity.icms_contributor_label

    entity.icms_contributor = 2
    assert_equal "Nao Contribuinte", entity.icms_contributor_label

    entity.icms_contributor = 9
    assert_equal "Isento de IE", entity.icms_contributor_label
  end
end
