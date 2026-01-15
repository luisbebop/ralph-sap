# frozen_string_literal: true

require "test_helper"

class PayableInstallmentTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
    @supplier = entities(:supplier_one)
    @user = users(:default)
    Current.company = @company
  end

  # Validations
  test "requires installment_number" do
    installment = PayableInstallment.new(payable: payables(:pending_payable), company: @company, gross_amount: 100, net_amount: 100, due_date: Date.current)
    installment.installment_number = nil
    assert_not installment.valid?
    assert_includes installment.errors[:installment_number], "can't be blank"
  end

  test "installment_number must be positive" do
    installment = PayableInstallment.new(payable: payables(:pending_payable), company: @company, gross_amount: 100, net_amount: 100, due_date: Date.current)
    installment.installment_number = 0
    assert_not installment.valid?
    assert_includes installment.errors[:installment_number], "must be greater than 0"
  end

  test "installment_number must be unique per payable" do
    existing = payable_installments(:pending_installment)
    new_installment = PayableInstallment.new(
      payable: existing.payable,
      company: @company,
      installment_number: existing.installment_number,
      gross_amount: 100,
      net_amount: 100,
      due_date: Date.current
    )
    assert_not new_installment.valid?
    assert_includes new_installment.errors[:installment_number], "has already been taken"
  end

  test "requires due_date" do
    installment = PayableInstallment.new(payable: payables(:pending_payable), company: @company, installment_number: 99, gross_amount: 100, net_amount: 100)
    assert_not installment.valid?
    assert_includes installment.errors[:due_date], "can't be blank"
  end

  test "payment_date required when paid" do
    installment = payable_installments(:pending_installment)
    installment.status = :paid
    installment.payment_date = nil
    assert_not installment.valid?
  end

  test "valid payment methods" do
    installment = payable_installments(:pending_installment)
    PayableInstallment::PAYMENT_METHODS.keys.each do |method|
      installment.payment_method = method
      assert installment.valid?, "#{method} should be valid"
    end
  end

  # Status methods
  test "status_label returns Portuguese label" do
    assert_equal "A Pagar", PayableInstallment.new(status: :pending).status_label
    assert_equal "Pago", PayableInstallment.new(status: :paid).status_label
    assert_equal "Cancelado", PayableInstallment.new(status: :cancelled).status_label
    assert_equal "Vencido", PayableInstallment.new(status: :overdue).status_label
  end

  test "status_color returns correct color" do
    assert_equal "yellow", PayableInstallment.new(status: :pending).status_color
    assert_equal "green", PayableInstallment.new(status: :paid).status_color
    assert_equal "gray", PayableInstallment.new(status: :cancelled).status_color
    assert_equal "red", PayableInstallment.new(status: :overdue).status_color
  end

  # Helper methods
  test "installment_label returns correct format" do
    installment = payable_installments(:installment_one)
    assert_equal "1/3", installment.installment_label
  end

  test "remaining_amount calculates correctly" do
    installment = PayableInstallment.new(net_amount: 1000, paid_amount: 300)
    assert_equal 700, installment.remaining_amount
  end

  test "fully_paid? returns true when paid_amount >= net_amount" do
    installment = PayableInstallment.new(net_amount: 1000, paid_amount: 1000)
    assert installment.fully_paid?
  end

  test "fully_paid? returns false when paid_amount < net_amount" do
    installment = PayableInstallment.new(net_amount: 1000, paid_amount: 500)
    assert_not installment.fully_paid?
  end

  test "is_overdue? returns true for pending installments past due date" do
    installment = PayableInstallment.new(status: :pending, due_date: Date.current - 1.day)
    assert installment.is_overdue?
  end

  test "is_overdue? returns false for paid installments" do
    installment = PayableInstallment.new(status: :paid, due_date: Date.current - 1.day)
    assert_not installment.is_overdue?
  end

  test "days_until_due calculates correctly" do
    installment = PayableInstallment.new(due_date: Date.current + 10.days)
    assert_equal 10, installment.days_until_due
  end

  test "days_overdue returns days past due date" do
    installment = PayableInstallment.new(status: :pending, due_date: Date.current - 5.days)
    assert_equal 5, installment.days_overdue
  end

  test "days_overdue returns 0 for non-overdue" do
    installment = PayableInstallment.new(status: :pending, due_date: Date.current + 5.days)
    assert_equal 0, installment.days_overdue
  end

  # Make payment
  test "make_payment! updates paid_amount and status" do
    installment = payable_installments(:pending_installment)
    assert installment.make_payment!(
      amount: 1000,
      payment_date: Date.current,
      payment_method: "pix"
    )
    installment.reload
    assert_equal 1000, installment.paid_amount
    assert installment.paid?
    assert_equal "pix", installment.payment_method
    assert_equal Date.current, installment.payment_date
  end

  test "make_payment! with partial amount keeps status pending" do
    installment = payable_installments(:pending_installment)
    installment.make_payment!(amount: 500, payment_date: Date.current)
    installment.reload
    assert_equal 500, installment.paid_amount
    assert installment.pending?
  end

  test "make_payment! fails for cancelled installments" do
    installment = payable_installments(:pending_installment)
    installment.update!(status: :cancelled)
    assert_not installment.make_payment!(amount: 100, payment_date: Date.current)
  end

  test "make_payment! fails for zero or negative amount" do
    installment = payable_installments(:pending_installment)
    assert_not installment.make_payment!(amount: 0, payment_date: Date.current)
    assert_not installment.make_payment!(amount: -100, payment_date: Date.current)
  end

  test "make_payment! updates payable status" do
    payable = Payable.create!(
      entity: @supplier,
      gross_amount: 1000,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      company: @company,
      user: @user
    )
    payable.generate_installments!
    installment = payable.installments.first

    installment.make_payment!(amount: 1000, payment_date: Date.current)
    payable.reload

    assert payable.paid?
  end

  # Cancel
  test "cancel! updates status to cancelled" do
    installment = payable_installments(:pending_installment)
    assert installment.cancel!
    assert installment.cancelled?
  end

  test "cancel! fails for paid installments" do
    installment = payable_installments(:paid_installment)
    assert_not installment.cancel!
  end

  # Net amount calculation
  test "calculates net_amount from gross minus discount plus addition" do
    installment = PayableInstallment.new(
      payable: payables(:pending_payable),
      company: @company,
      installment_number: 99,
      gross_amount: 1000,
      discount_amount: 50,
      addition_amount: 25,
      due_date: Date.current
    )
    installment.valid?
    assert_equal BigDecimal("975"), installment.net_amount
  end

  # Scopes
  test "ordered scope sorts by installment_number" do
    installments = PayableInstallment.where(payable: payables(:installment_payable)).ordered
    assert_equal [1, 2, 3], installments.pluck(:installment_number)
  end

  test "overdue_pending scope finds overdue pending installments" do
    # Create an overdue pending installment
    payable = Payable.create!(
      entity: @supplier,
      gross_amount: 500,
      issue_date: Date.current - 30.days,
      due_date: Date.current - 15.days,
      company: @company,
      user: @user
    )
    PayableInstallment.create!(
      payable: payable,
      company: @company,
      installment_number: 1,
      gross_amount: 500,
      net_amount: 500,
      due_date: Date.current - 15.days,
      status: :pending
    )

    overdue = @company.payable_installments.overdue_pending
    assert overdue.any?
    assert overdue.all? { |i| i.due_date < Date.current && i.pending? }
  end
end
