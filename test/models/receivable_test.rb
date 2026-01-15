# frozen_string_literal: true

require "test_helper"

class ReceivableTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
    @customer = entities(:customer_one)
    @supplier = entities(:supplier_one)
    @user = users(:default)
    Current.company = @company
  end

  teardown do
    Current.company = nil
  end

  # Validations
  test "should be valid with valid attributes" do
    receivable = @company.receivables.build(
      entity: @customer,
      user: @user,
      gross_amount: 1000.00,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 1,
      installment_interval: 0
    )
    assert receivable.valid?
  end

  test "should require entity" do
    receivable = @company.receivables.build(
      user: @user,
      gross_amount: 1000.00,
      issue_date: Date.current,
      due_date: Date.current + 30.days
    )
    assert_not receivable.valid?
    assert receivable.errors[:entity].any?
  end

  test "should require gross_amount" do
    receivable = @company.receivables.build(
      entity: @customer,
      user: @user,
      issue_date: Date.current,
      due_date: Date.current + 30.days
    )
    assert_not receivable.valid?
  end

  test "should require gross_amount to be positive" do
    receivable = @company.receivables.build(
      entity: @customer,
      user: @user,
      gross_amount: -100,
      issue_date: Date.current,
      due_date: Date.current + 30.days
    )
    assert_not receivable.valid?
    assert receivable.errors[:gross_amount].any?
  end

  test "should require issue_date" do
    receivable = @company.receivables.build(
      entity: @customer,
      user: @user,
      gross_amount: 1000.00,
      due_date: Date.current + 30.days
    )
    assert_not receivable.valid?
  end

  test "should require due_date" do
    receivable = @company.receivables.build(
      entity: @customer,
      user: @user,
      gross_amount: 1000.00,
      issue_date: Date.current
    )
    assert_not receivable.valid?
  end

  test "should require entity to be customer" do
    receivable = @company.receivables.build(
      entity: @supplier,
      user: @user,
      gross_amount: 1000.00,
      issue_date: Date.current,
      due_date: Date.current + 30.days
    )
    assert_not receivable.valid?
    assert_includes receivable.errors[:entity], "deve ser um cliente"
  end

  test "should allow entity with both type" do
    both_entity = entities(:both_entity)
    receivable = @company.receivables.build(
      entity: both_entity,
      user: @user,
      gross_amount: 1000.00,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 1,
      installment_interval: 0
    )
    assert receivable.valid?
  end

  test "should limit installment_count to 120" do
    receivable = @company.receivables.build(
      entity: @customer,
      user: @user,
      gross_amount: 1000.00,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 121
    )
    assert_not receivable.valid?
  end

  # Net amount calculation
  test "should calculate net_amount on validation" do
    receivable = @company.receivables.build(
      entity: @customer,
      user: @user,
      gross_amount: 1000.00,
      discount_amount: 100.00,
      addition_amount: 50.00,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 1,
      installment_interval: 0
    )
    receivable.valid?
    assert_equal 950.00, receivable.net_amount
  end

  test "should calculate net_amount with withholdings" do
    receivable = @company.receivables.build(
      entity: @customer,
      user: @user,
      gross_amount: 10000.00,
      irrf_amount: 150.00,
      pis_amount: 65.00,
      cofins_amount: 300.00,
      csll_amount: 100.00,
      iss_amount: 200.00,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 1,
      installment_interval: 0
    )
    receivable.valid?
    assert_equal 9185.00, receivable.net_amount
  end

  # Receivable number assignment
  test "should assign receivable_number on create" do
    receivable = @company.receivables.create!(
      entity: @customer,
      user: @user,
      gross_amount: 1000.00,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 1,
      installment_interval: 0
    )
    assert_not_nil receivable.receivable_number
    assert receivable.receivable_number.to_i > 0
  end

  # Status methods
  test "should return correct status label" do
    receivable = receivables(:pending_single)
    assert_equal "A Receber", receivable.status_label

    paid = receivables(:paid_receivable)
    assert_equal "Quitado", paid.status_label
  end

  test "should return correct status color" do
    receivable = receivables(:pending_single)
    assert_equal "yellow", receivable.status_color

    paid = receivables(:paid_receivable)
    assert_equal "green", paid.status_color
  end

  # Overdue detection
  test "should detect overdue receivable" do
    overdue = receivables(:overdue_receivable)
    overdue.status = :pending  # Force pending to test is_overdue? method
    assert overdue.is_overdue?
  end

  test "should not detect non-overdue as overdue" do
    receivable = receivables(:pending_single)
    assert_not receivable.is_overdue?
  end

  # Total withholdings
  test "should calculate total withholdings" do
    receivable = receivables(:with_withholdings)
    expected = 150.00 + 65.00 + 300.00 + 100.00 + 200.00  # 815.00
    assert_equal expected, receivable.total_withholdings
  end

  # Installment generation
  test "should generate single installment" do
    receivable = @company.receivables.create!(
      entity: @customer,
      user: @user,
      gross_amount: 1000.00,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 1,
      installment_interval: 0
    )
    assert receivable.generate_installments!
    assert_equal 1, receivable.installments.count
    assert_equal 1000.00, receivable.installments.first.net_amount
    assert_equal Date.current + 30.days, receivable.installments.first.due_date
  end

  test "should generate multiple installments with correct dates" do
    receivable = @company.receivables.create!(
      entity: @customer,
      user: @user,
      gross_amount: 3000.00,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 3,
      installment_interval: 30
    )
    assert receivable.generate_installments!
    assert_equal 3, receivable.installments.count

    installments = receivable.installments.ordered
    assert_equal 1000.00, installments[0].net_amount
    assert_equal 1000.00, installments[1].net_amount
    assert_equal 1000.00, installments[2].net_amount

    assert_equal Date.current + 30.days, installments[0].due_date
    assert_equal Date.current + 60.days, installments[1].due_date
    assert_equal Date.current + 90.days, installments[2].due_date
  end

  test "should handle remainder on last installment" do
    receivable = @company.receivables.create!(
      entity: @customer,
      user: @user,
      gross_amount: 100.00,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 3,
      installment_interval: 30
    )
    assert receivable.generate_installments!

    installments = receivable.installments.ordered
    assert_equal 33.33, installments[0].net_amount
    assert_equal 33.33, installments[1].net_amount
    assert_equal 33.34, installments[2].net_amount  # Remainder goes to last
  end

  test "should not generate installments if already exist" do
    receivable = receivables(:pending_single)
    assert_not receivable.generate_installments!
  end

  # Cancel
  test "should cancel pending receivable" do
    receivable = @company.receivables.create!(
      entity: @customer,
      user: @user,
      gross_amount: 1000.00,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 1,
      installment_interval: 0
    )
    receivable.generate_installments!

    assert receivable.cancel!
    assert receivable.cancelled?
    assert receivable.installments.all?(&:cancelled?)
  end

  test "should not cancel paid receivable" do
    receivable = receivables(:paid_receivable)
    assert_not receivable.cancel!
  end

  # Formatting
  test "should format receivable number" do
    receivable = receivables(:pending_single)
    assert_equal "00000001", receivable.formatted_receivable_number
  end

  test "should format currency amounts" do
    receivable = receivables(:pending_single)
    assert_match /R\$/, receivable.formatted_gross_amount
    assert_match /R\$/, receivable.formatted_net_amount
  end

  # Scopes
  test "should filter by status" do
    pending = Receivable.by_status(:pending)
    assert pending.all?(&:pending?)
  end

  test "should filter by entity" do
    customer = entities(:customer_one)
    receivables = Receivable.by_entity(customer.id)
    assert receivables.all? { |r| r.entity_id == customer.id }
  end

  test "should filter by date range" do
    start_date = Date.current
    end_date = Date.current + 30.days
    receivables = Receivable.by_date_range(start_date, end_date)
    assert receivables.all? { |r| r.due_date >= start_date && r.due_date <= end_date }
  end
end
