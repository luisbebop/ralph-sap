# frozen_string_literal: true

require "test_helper"

class PayableTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
    @supplier = entities(:supplier_one)
    @user = users(:default)
    Current.company = @company
  end

  # Validations
  test "requires entity" do
    payable = Payable.new(gross_amount: 1000, issue_date: Date.current, due_date: Date.current + 30, company: @company, user: @user)
    assert_not payable.valid?
    assert_includes payable.errors[:entity], "must exist"
  end

  test "requires gross_amount" do
    payable = Payable.new(entity: @supplier, issue_date: Date.current, due_date: Date.current + 30, company: @company, user: @user)
    assert_not payable.valid?
    assert payable.errors[:gross_amount].any?
  end

  test "requires gross_amount to be positive" do
    payable = Payable.new(entity: @supplier, gross_amount: -100, issue_date: Date.current, due_date: Date.current + 30, company: @company, user: @user)
    assert_not payable.valid?
    assert_includes payable.errors[:gross_amount], "must be greater than 0"
  end

  test "requires issue_date" do
    payable = Payable.new(entity: @supplier, gross_amount: 1000, due_date: Date.current + 30, company: @company, user: @user)
    assert_not payable.valid?
    assert_includes payable.errors[:issue_date], "can't be blank"
  end

  test "requires due_date" do
    payable = Payable.new(entity: @supplier, gross_amount: 1000, issue_date: Date.current, company: @company, user: @user)
    assert_not payable.valid?
    assert_includes payable.errors[:due_date], "can't be blank"
  end

  test "entity must be a supplier" do
    customer = entities(:customer_one)
    payable = Payable.new(entity: customer, gross_amount: 1000, issue_date: Date.current, due_date: Date.current + 30, company: @company, user: @user)
    assert_not payable.valid?
    assert_includes payable.errors[:entity], "deve ser um fornecedor"
  end

  test "entity can be both (customer and supplier)" do
    both_entity = entities(:both_entity)
    payable = Payable.new(entity: both_entity, gross_amount: 1000, issue_date: Date.current, due_date: Date.current + 30, company: @company, user: @user)
    assert payable.valid?
  end

  test "valid document types" do
    payable = payables(:pending_payable)
    Payable::DOCUMENT_TYPES.keys.each do |doc_type|
      payable.document_type = doc_type
      assert payable.valid?, "#{doc_type} should be valid"
    end
  end

  test "invalid document type" do
    payable = payables(:pending_payable)
    payable.document_type = "INVALID"
    assert_not payable.valid?
  end

  # Net amount calculation
  test "calculates net amount from gross minus discount plus addition minus withholdings" do
    payable = Payable.new(
      entity: @supplier,
      gross_amount: 1000,
      discount_amount: 50,
      addition_amount: 25,
      irrf_amount: 15,
      pis_amount: 6.50,
      cofins_amount: 30,
      csll_amount: 10,
      issue_date: Date.current,
      due_date: Date.current + 30,
      company: @company,
      user: @user
    )
    payable.valid?
    # 1000 - 50 + 25 - (15 + 6.50 + 30 + 10) = 913.50
    assert_equal BigDecimal("913.50"), payable.net_amount
  end

  test "total_withholdings sums all tax amounts" do
    payable = payables(:pending_payable_with_withholdings)
    # 75 + 32.50 + 150 + 50 = 307.50
    assert_equal BigDecimal("307.50"), payable.total_withholdings
  end

  # Status methods
  test "status_label returns Portuguese label" do
    assert_equal "A Pagar", Payable.new(status: :pending).status_label
    assert_equal "Parcial", Payable.new(status: :partial).status_label
    assert_equal "Quitado", Payable.new(status: :paid).status_label
    assert_equal "Cancelado", Payable.new(status: :cancelled).status_label
    assert_equal "Vencido", Payable.new(status: :overdue).status_label
  end

  test "status_color returns correct color" do
    assert_equal "yellow", Payable.new(status: :pending).status_color
    assert_equal "blue", Payable.new(status: :partial).status_color
    assert_equal "green", Payable.new(status: :paid).status_color
    assert_equal "gray", Payable.new(status: :cancelled).status_color
    assert_equal "red", Payable.new(status: :overdue).status_color
  end

  # Scopes
  test "by_status scope filters by status" do
    pending_count = @company.payables.by_status(:pending).count
    assert pending_count > 0
  end

  test "by_entity scope filters by entity" do
    supplier = entities(:supplier_one)
    payables = @company.payables.by_entity(supplier.id)
    assert payables.all? { |p| p.entity_id == supplier.id }
  end

  test "by_date_range scope filters by due date" do
    start_date = Date.current
    end_date = Date.current + 60.days
    payables = @company.payables.by_date_range(start_date, end_date)
    assert payables.all? { |p| p.due_date >= start_date && p.due_date <= end_date }
  end

  # Helper methods
  test "formatted_payable_number pads with zeros" do
    payable = payables(:pending_payable)
    assert_equal "00000001", payable.formatted_payable_number
  end

  test "is_overdue? returns true for overdue pending payables" do
    payable = Payable.new(status: :pending, due_date: Date.current - 1.day)
    assert payable.is_overdue?
  end

  test "is_overdue? returns false for future due dates" do
    payable = Payable.new(status: :pending, due_date: Date.current + 1.day)
    assert_not payable.is_overdue?
  end

  test "days_until_due calculates correctly" do
    payable = Payable.new(due_date: Date.current + 10.days)
    assert_equal 10, payable.days_until_due
  end

  test "days_until_due returns negative for overdue" do
    payable = Payable.new(due_date: Date.current - 5.days)
    assert_equal(-5, payable.days_until_due)
  end

  # Installment generation
  test "generate_installments creates correct number of installments" do
    payable = Payable.create!(
      entity: @supplier,
      gross_amount: 3000,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 3,
      installment_interval: 30,
      company: @company,
      user: @user
    )
    assert payable.generate_installments!
    assert_equal 3, payable.installments.count
    assert_equal 1000, payable.installments.first.net_amount
  end

  test "generate_installments handles remainder" do
    payable = Payable.create!(
      entity: @supplier,
      gross_amount: 100,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 3,
      installment_interval: 30,
      company: @company,
      user: @user
    )
    payable.generate_installments!
    # 100/3 = 33.33, 33.33, 33.34
    assert_equal BigDecimal("33.33"), payable.installments.order(:installment_number).first.net_amount
    assert_equal BigDecimal("33.34"), payable.installments.order(:installment_number).last.net_amount
  end

  test "generate_installments sets correct due dates" do
    payable = Payable.create!(
      entity: @supplier,
      gross_amount: 3000,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 3,
      installment_interval: 30,
      company: @company,
      user: @user
    )
    payable.generate_installments!
    installments = payable.installments.order(:installment_number)
    assert_equal Date.current + 30.days, installments[0].due_date
    assert_equal Date.current + 60.days, installments[1].due_date
    assert_equal Date.current + 90.days, installments[2].due_date
  end

  # Cancel
  test "cancel! cancels payable and all installments" do
    payable = Payable.create!(
      entity: @supplier,
      gross_amount: 1000,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 1,
      installment_interval: 0,
      company: @company,
      user: @user
    )
    payable.generate_installments!

    assert payable.cancel!
    assert payable.cancelled?
    assert payable.installments.all?(&:cancelled?)
  end

  test "cancel! fails if payable is paid" do
    payable = payables(:paid_payable)
    assert_not payable.cancel!
  end

  # Auto-generated payable number
  test "assigns payable number on create" do
    max_number = @company.payables.maximum(:payable_number).to_i
    payable = Payable.create!(
      entity: @supplier,
      gross_amount: 1000,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      company: @company,
      user: @user
    )
    assert_equal max_number + 1, payable.payable_number.to_i
  end
end
