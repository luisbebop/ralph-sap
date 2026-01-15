# frozen_string_literal: true

require "test_helper"

class ReceivableInstallmentTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
    @receivable = receivables(:pending_single)
    @installment = receivable_installments(:single_installment)
    Current.company = @company
  end

  teardown do
    Current.company = nil
  end

  # Validations
  test "should be valid with valid attributes" do
    installment = @company.receivable_installments.build(
      receivable: @receivable,
      installment_number: 99,
      gross_amount: 100.00,
      net_amount: 100.00,
      due_date: Date.current + 30.days
    )
    assert installment.valid?
  end

  test "should require installment_number" do
    installment = @company.receivable_installments.build(
      receivable: @receivable,
      gross_amount: 100.00,
      net_amount: 100.00,
      due_date: Date.current
    )
    assert_not installment.valid?
  end

  test "should require installment_number to be unique per receivable" do
    existing = receivable_installments(:single_installment)
    installment = @company.receivable_installments.build(
      receivable: existing.receivable,
      installment_number: existing.installment_number,
      gross_amount: 100.00,
      net_amount: 100.00,
      due_date: Date.current
    )
    assert_not installment.valid?
  end

  test "should require due_date" do
    installment = @company.receivable_installments.build(
      receivable: @receivable,
      installment_number: 99,
      gross_amount: 100.00,
      net_amount: 100.00
    )
    assert_not installment.valid?
  end

  test "should require payment_date when paid" do
    installment = receivable_installments(:single_installment)
    installment.status = :paid
    installment.payment_date = nil
    assert_not installment.valid?
  end

  # Status methods
  test "should return correct status label" do
    pending = receivable_installments(:single_installment)
    assert_equal "A Receber", pending.status_label

    paid = receivable_installments(:paid_installment)
    assert_equal "Recebido", paid.status_label
  end

  test "should return correct status color" do
    pending = receivable_installments(:single_installment)
    assert_equal "yellow", pending.status_color

    paid = receivable_installments(:paid_installment)
    assert_equal "green", paid.status_color
  end

  # Installment label
  test "should return installment label" do
    installment = receivable_installments(:multiple_installment_1)
    assert_equal "1/3", installment.installment_label
  end

  test "should return full identification" do
    installment = receivable_installments(:multiple_installment_2)
    assert_match /Parcela 2\/3/, installment.full_identification
  end

  # Overdue detection
  test "should detect overdue installment" do
    overdue = receivable_installments(:overdue_installment)
    overdue.status = :pending  # Force to pending to test method
    assert overdue.is_overdue?
  end

  test "should not detect future installment as overdue" do
    installment = receivable_installments(:single_installment)
    assert_not installment.is_overdue?
  end

  test "should calculate days overdue" do
    overdue = receivable_installments(:overdue_installment)
    overdue.status = :pending  # Force to pending
    assert overdue.days_overdue > 0
  end

  # Remaining amount
  test "should calculate remaining amount" do
    installment = receivable_installments(:single_installment)
    assert_equal installment.net_amount, installment.remaining_amount
  end

  test "should calculate remaining after partial payment" do
    installment = receivable_installments(:single_installment)
    installment.paid_amount = 400.00
    assert_equal 600.00, installment.remaining_amount
  end

  # Fully paid check
  test "should detect fully paid installment" do
    paid = receivable_installments(:paid_installment)
    assert paid.fully_paid?
  end

  test "should detect not fully paid installment" do
    pending = receivable_installments(:single_installment)
    assert_not pending.fully_paid?
  end

  # Payment methods
  test "should list payment method label" do
    paid = receivable_installments(:paid_installment)
    assert_equal "PIX", paid.payment_method_label
  end

  # Receive payment
  test "should receive full payment" do
    installment = receivable_installments(:single_installment)

    assert installment.receive_payment!(
      amount: installment.net_amount,
      payment_date: Date.current,
      payment_method: "pix"
    )

    installment.reload
    assert installment.paid?
    assert_equal installment.net_amount, installment.paid_amount
    assert_equal Date.current, installment.payment_date
    assert_equal "pix", installment.payment_method
  end

  test "should receive partial payment" do
    installment = receivable_installments(:single_installment)
    partial_amount = installment.net_amount / 2

    assert installment.receive_payment!(
      amount: partial_amount,
      payment_date: Date.current
    )

    installment.reload
    assert installment.pending?  # Still pending
    assert_equal partial_amount, installment.paid_amount
  end

  test "should not receive payment for paid installment" do
    paid = receivable_installments(:paid_installment)
    assert_not paid.receive_payment!(amount: 100.00, payment_date: Date.current)
  end

  test "should not receive payment with zero amount" do
    installment = receivable_installments(:single_installment)
    assert_not installment.receive_payment!(amount: 0, payment_date: Date.current)
  end

  test "should update receivable status after payment" do
    installment = receivable_installments(:single_installment)
    receivable = installment.receivable

    installment.receive_payment!(
      amount: installment.net_amount,
      payment_date: Date.current,
      payment_method: "pix"
    )

    receivable.reload
    assert receivable.paid?
  end

  # Cancel
  test "should cancel pending installment" do
    installment = receivable_installments(:single_installment)
    assert installment.cancel!
    assert installment.cancelled?
  end

  test "should not cancel paid installment" do
    paid = receivable_installments(:paid_installment)
    assert_not paid.cancel!
  end

  # Formatting
  test "should format currency amounts" do
    installment = receivable_installments(:single_installment)
    assert_match /R\$/, installment.formatted_gross_amount
    assert_match /R\$/, installment.formatted_net_amount
    assert_match /R\$/, installment.formatted_remaining_amount
  end

  # Net amount calculation
  test "should calculate net_amount on validation" do
    installment = @company.receivable_installments.build(
      receivable: @receivable,
      installment_number: 99,
      gross_amount: 1000.00,
      discount_amount: 100.00,
      addition_amount: 50.00,
      due_date: Date.current + 30.days
    )
    installment.valid?
    assert_equal 950.00, installment.net_amount
  end

  # Scopes
  test "should filter by due date range" do
    start_date = Date.current
    end_date = Date.current + 60.days
    installments = ReceivableInstallment.by_date_range(start_date, end_date)
    assert installments.all? { |i| i.due_date >= start_date && i.due_date <= end_date }
  end

  test "should find overdue pending installments" do
    overdue = ReceivableInstallment.overdue_pending
    # All results should be pending and have due_date in the past
    assert overdue.all? { |i| i.pending? && i.due_date < Date.current }
  end

  # Check overdue
  test "should update status to overdue" do
    installment = receivable_installments(:single_installment)
    # Manually set past due date
    installment.update_column(:due_date, Date.current - 5.days)

    installment.check_overdue!
    installment.reload
    assert installment.overdue?
  end
end
