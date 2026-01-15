# frozen_string_literal: true

require "test_helper"

class Financial::PaymentProcessingServiceTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
    @user = users(:default)
    @customer = entities(:customer_one)
    @supplier = entities(:supplier_one)

    # Create accounts needed for payments
    @bank_account = @company.accounts.create!(
      code: "1.01.01.010",
      name: "Bancos Conta Movimento",
      account_type: :asset,
      classification_level: :analytical,
      active: true,
      allows_entries: true
    )

    @receivable_account = @company.accounts.create!(
      code: "1.01.02.001",
      name: "Clientes - Duplicatas a Receber",
      account_type: :asset,
      classification_level: :analytical,
      active: true,
      allows_entries: true
    )

    @payable_account = @company.accounts.create!(
      code: "2.01.01.001",
      name: "Fornecedores",
      account_type: :liability,
      classification_level: :analytical,
      active: true,
      allows_entries: true
    )

    # Create a receivable with installment
    @receivable = @company.receivables.create!(
      entity: @customer,
      user: @user,
      gross_amount: 1000.00,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 1,
      installment_interval: 0,
      receivable_account: @receivable_account
    )
    @receivable.generate_installments!
    @receivable_installment = @receivable.installments.first

    # Create a payable with installment
    @payable = @company.payables.create!(
      entity: @supplier,
      user: @user,
      gross_amount: 500.00,
      issue_date: Date.current,
      due_date: Date.current + 30.days,
      installment_count: 1,
      installment_interval: 0,
      payable_account: @payable_account
    )
    @payable.generate_installments!
    @payable_installment = @payable.installments.first
  end

  # ====== Receivable Payment Tests ======

  test "processes receivable payment successfully without journal entry" do
    result = Financial::PaymentProcessingService.new(
      installment: @receivable_installment,
      amount: 1000.00,
      payment_date: Date.current,
      payment_method: "pix",
      bank_account_id: nil,
      user: @user,
      notes: "Test payment"
    ).call

    assert result.success?
    assert_nil result.journal_entry
    assert_equal [], result.errors

    @receivable_installment.reload
    assert_equal 1000.00, @receivable_installment.paid_amount
    assert @receivable_installment.paid?

    @receivable.reload
    assert @receivable.paid?
  end

  test "processes receivable payment with automatic journal entry" do
    result = Financial::PaymentProcessingService.new(
      installment: @receivable_installment,
      amount: 1000.00,
      payment_date: Date.current,
      payment_method: "transferencia",
      bank_account_id: @bank_account.id,
      user: @user,
      notes: "Payment with journal entry"
    ).call

    assert result.success?, "Expected success but got errors: #{result.errors.join(', ')}"
    assert_not_nil result.journal_entry
    assert result.journal_entry.posted?

    # Verify journal entry structure
    journal_entry = result.journal_entry
    assert_equal 2, journal_entry.lines.count
    assert_equal 1000.00, journal_entry.total_debit
    assert_equal 1000.00, journal_entry.total_credit

    # D - Bank (asset increases)
    debit_line = journal_entry.lines.find { |l| l.debit_amount > 0 }
    assert_equal @bank_account, debit_line.account
    assert_equal 1000.00, debit_line.debit_amount

    # C - Accounts Receivable (asset decreases)
    credit_line = journal_entry.lines.find { |l| l.credit_amount > 0 }
    assert_equal @receivable_account, credit_line.account
    assert_equal 1000.00, credit_line.credit_amount

    # Verify installment is linked to journal entry
    @receivable_installment.reload
    assert_equal journal_entry, @receivable_installment.journal_entry
  end

  test "processes partial receivable payment" do
    result = Financial::PaymentProcessingService.new(
      installment: @receivable_installment,
      amount: 500.00,
      payment_date: Date.current,
      payment_method: "pix",
      bank_account_id: @bank_account.id,
      user: @user
    ).call

    assert result.success?

    @receivable_installment.reload
    assert_equal 500.00, @receivable_installment.paid_amount
    assert @receivable_installment.pending?

    @receivable.reload
    assert @receivable.partial?
  end

  # ====== Payable Payment Tests ======

  test "processes payable payment successfully without journal entry" do
    result = Financial::PaymentProcessingService.new(
      installment: @payable_installment,
      amount: 500.00,
      payment_date: Date.current,
      payment_method: "boleto",
      bank_account_id: nil,
      user: @user,
      notes: "Test payment"
    ).call

    assert result.success?
    assert_nil result.journal_entry

    @payable_installment.reload
    assert_equal 500.00, @payable_installment.paid_amount
    assert @payable_installment.paid?

    @payable.reload
    assert @payable.paid?
  end

  test "processes payable payment with automatic journal entry" do
    result = Financial::PaymentProcessingService.new(
      installment: @payable_installment,
      amount: 500.00,
      payment_date: Date.current,
      payment_method: "transferencia",
      bank_account_id: @bank_account.id,
      user: @user,
      notes: "Supplier payment with journal entry"
    ).call

    assert result.success?, "Expected success but got errors: #{result.errors.join(', ')}"
    assert_not_nil result.journal_entry
    assert result.journal_entry.posted?

    # Verify journal entry structure
    journal_entry = result.journal_entry
    assert_equal 2, journal_entry.lines.count
    assert_equal 500.00, journal_entry.total_debit
    assert_equal 500.00, journal_entry.total_credit

    # D - Accounts Payable (liability decreases)
    debit_line = journal_entry.lines.find { |l| l.debit_amount > 0 }
    assert_equal @payable_account, debit_line.account
    assert_equal 500.00, debit_line.debit_amount

    # C - Bank (asset decreases)
    credit_line = journal_entry.lines.find { |l| l.credit_amount > 0 }
    assert_equal @bank_account, credit_line.account
    assert_equal 500.00, credit_line.credit_amount

    # Verify installment is linked to journal entry
    @payable_installment.reload
    assert_equal journal_entry, @payable_installment.journal_entry
  end

  # ====== Validation Tests ======

  test "fails when amount is zero" do
    result = Financial::PaymentProcessingService.new(
      installment: @receivable_installment,
      amount: 0,
      payment_date: Date.current,
      payment_method: "pix",
      bank_account_id: @bank_account.id,
      user: @user
    ).call

    assert_not result.success?
    assert_includes result.errors, "Valor deve ser maior que zero"
  end

  test "fails when amount is negative" do
    result = Financial::PaymentProcessingService.new(
      installment: @receivable_installment,
      amount: -100,
      payment_date: Date.current,
      payment_method: "pix",
      bank_account_id: @bank_account.id,
      user: @user
    ).call

    assert_not result.success?
    assert_includes result.errors, "Valor deve ser maior que zero"
  end

  test "fails when amount exceeds remaining balance" do
    result = Financial::PaymentProcessingService.new(
      installment: @receivable_installment,
      amount: 2000.00,
      payment_date: Date.current,
      payment_method: "pix",
      bank_account_id: @bank_account.id,
      user: @user
    ).call

    assert_not result.success?
    assert result.errors.any? { |e| e.include?("Valor maior que o saldo restante") }
  end

  test "fails when installment is already paid" do
    # First, pay the installment
    @receivable_installment.update!(
      paid_amount: 1000.00,
      payment_date: Date.current,
      status: :paid
    )

    result = Financial::PaymentProcessingService.new(
      installment: @receivable_installment,
      amount: 100.00,
      payment_date: Date.current,
      payment_method: "pix",
      bank_account_id: @bank_account.id,
      user: @user
    ).call

    assert_not result.success?
    assert_includes result.errors, "Parcela já foi paga ou cancelada"
  end

  test "fails when installment is cancelled" do
    @receivable_installment.update!(status: :cancelled)

    result = Financial::PaymentProcessingService.new(
      installment: @receivable_installment,
      amount: 1000.00,
      payment_date: Date.current,
      payment_method: "pix",
      bank_account_id: @bank_account.id,
      user: @user
    ).call

    assert_not result.success?
    assert_includes result.errors, "Parcela já foi paga ou cancelada"
  end

  test "allows payment when installment is overdue" do
    @receivable_installment.update!(status: :overdue)

    result = Financial::PaymentProcessingService.new(
      installment: @receivable_installment,
      amount: 1000.00,
      payment_date: Date.current,
      payment_method: "pix",
      bank_account_id: nil,
      user: @user
    ).call

    assert result.success?
    @receivable_installment.reload
    assert @receivable_installment.paid?
  end

  # ====== Journal Entry Description Tests ======

  test "journal entry has correct description for receivable" do
    result = Financial::PaymentProcessingService.new(
      installment: @receivable_installment,
      amount: 1000.00,
      payment_date: Date.current,
      payment_method: "pix",
      bank_account_id: @bank_account.id,
      user: @user
    ).call

    assert result.success?
    journal_entry = result.journal_entry
    assert_match /Recebimento CR #/, journal_entry.description
    assert_match @customer.display_name, journal_entry.description
  end

  test "journal entry has correct description for payable" do
    result = Financial::PaymentProcessingService.new(
      installment: @payable_installment,
      amount: 500.00,
      payment_date: Date.current,
      payment_method: "boleto",
      bank_account_id: @bank_account.id,
      user: @user
    ).call

    assert result.success?
    journal_entry = result.journal_entry
    assert_match /Pagamento CP #/, journal_entry.description
    assert_match @supplier.display_name, journal_entry.description
  end

  # ====== Ledger Entry Tests ======

  test "creates ledger entries when journal entry is posted" do
    initial_ledger_count = LedgerEntry.count

    result = Financial::PaymentProcessingService.new(
      installment: @receivable_installment,
      amount: 1000.00,
      payment_date: Date.current,
      payment_method: "pix",
      bank_account_id: @bank_account.id,
      user: @user
    ).call

    assert result.success?
    # Should create 2 ledger entries (one for each journal entry line)
    assert_equal initial_ledger_count + 2, LedgerEntry.count

    # Verify bank account balance increased
    @bank_account.reload
    assert_equal 1000.00, @bank_account.current_balance

    # Verify receivable account balance decreased (credit to debit-nature account)
    @receivable_account.reload
    assert_equal(-1000.00, @receivable_account.current_balance)
  end
end
