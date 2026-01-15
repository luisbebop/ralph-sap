# frozen_string_literal: true

require "test_helper"

class BankTransactionTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
    @user = users(:default)
    @bank_account = bank_accounts(:main_account)
    Current.company = @company
  end

  # Validations
  test "requires transaction_date" do
    transaction = BankTransaction.new(
      bank_account: @bank_account,
      user: @user,
      amount: 100,
      description: "Test"
    )
    assert_not transaction.valid?
    assert_includes transaction.errors[:transaction_date], "can't be blank"
  end

  test "requires amount" do
    transaction = BankTransaction.new(
      bank_account: @bank_account,
      user: @user,
      transaction_date: Date.current,
      description: "Test"
    )
    assert_not transaction.valid?
    assert_includes transaction.errors[:amount], "can't be blank"
  end

  test "requires positive amount" do
    transaction = BankTransaction.new(
      bank_account: @bank_account,
      user: @user,
      transaction_date: Date.current,
      amount: -100,
      description: "Test"
    )
    assert_not transaction.valid?
    assert_includes transaction.errors[:amount], "must be greater than 0"
  end

  test "requires description" do
    transaction = BankTransaction.new(
      bank_account: @bank_account,
      user: @user,
      transaction_date: Date.current,
      amount: 100
    )
    assert_not transaction.valid?
    assert_includes transaction.errors[:description], "can't be blank"
  end

  test "validates unique transaction_number within company" do
    existing = bank_transactions(:deposit_confirmed)
    transaction = BankTransaction.new(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      transaction_number: existing.transaction_number,
      transaction_date: Date.current,
      amount: 100,
      description: "Test"
    )
    assert_not transaction.valid?
    assert_includes transaction.errors[:transaction_number], "has already been taken"
  end

  test "validates document_type inclusion" do
    transaction = bank_transactions(:deposit_confirmed)
    transaction.document_type = "INVALID"
    assert_not transaction.valid?
    assert_includes transaction.errors[:document_type], "is not included in the list"
  end

  # Enums
  test "transaction_type enum works" do
    assert bank_transactions(:deposit_confirmed).deposito?
    assert bank_transactions(:withdrawal_confirmed).saque?
  end

  test "category enum works" do
    assert bank_transactions(:deposit_confirmed).vendas?
    assert bank_transactions(:withdrawal_confirmed).fornecedores?
    assert bank_transactions(:bank_fee).tarifas?
  end

  test "reconciliation_status enum works" do
    assert bank_transactions(:deposit_confirmed).reconciliation_conciliado?
    assert bank_transactions(:deposit_pending).reconciliation_pendente?
  end

  test "status enum works" do
    assert bank_transactions(:deposit_confirmed).confirmed?
    assert bank_transactions(:deposit_pending).pending?
    assert bank_transactions(:cancelled_transaction).cancelled?
  end

  # Scopes
  test "deposits scope returns only deposits" do
    BankTransaction.deposits.each do |t|
      assert t.deposito?
    end
  end

  test "withdrawals scope returns only withdrawals" do
    BankTransaction.withdrawals.each do |t|
      assert t.saque?
    end
  end

  test "by_date_range filters correctly" do
    start_date = Date.current - 7.days
    end_date = Date.current
    transactions = BankTransaction.by_date_range(start_date, end_date)
    transactions.each do |t|
      assert t.transaction_date >= start_date
      assert t.transaction_date <= end_date
    end
  end

  test "pending_reconciliation scope" do
    BankTransaction.pending_reconciliation.each do |t|
      assert t.reconciliation_pendente?
    end
  end

  test "reconciled scope" do
    BankTransaction.reconciled.each do |t|
      assert t.reconciliation_conciliado?
    end
  end

  test "this_month scope filters current month" do
    BankTransaction.this_month.each do |t|
      assert_equal Date.current.month, t.transaction_date.month
      assert_equal Date.current.year, t.transaction_date.year
    end
  end

  test "search scope searches description and counterparty" do
    results = BankTransaction.search("vendas")
    assert results.any?
  end

  # Helper methods
  test "formatted_transaction_number pads with zeros" do
    transaction = bank_transactions(:deposit_confirmed)
    assert_equal "00000001", transaction.formatted_transaction_number
  end

  test "transaction_type_label returns Portuguese label" do
    assert_equal "Deposito", bank_transactions(:deposit_confirmed).transaction_type_label
    assert_equal "Saque/Pagamento", bank_transactions(:withdrawal_confirmed).transaction_type_label
  end

  test "category_label returns Portuguese label" do
    assert_equal "Vendas/Receitas", bank_transactions(:deposit_confirmed).category_label
    assert_equal "Pagamento Fornecedores", bank_transactions(:withdrawal_confirmed).category_label
  end

  test "status_label returns Portuguese label" do
    assert_equal "Confirmado", bank_transactions(:deposit_confirmed).status_label
    assert_equal "Pendente", bank_transactions(:deposit_pending).status_label
    assert_equal "Cancelado", bank_transactions(:cancelled_transaction).status_label
  end

  test "formatted_amount includes sign" do
    deposit = bank_transactions(:deposit_confirmed)
    assert_includes deposit.formatted_amount, "+"

    withdrawal = bank_transactions(:withdrawal_confirmed)
    assert_includes withdrawal.formatted_amount, "-"
  end

  test "credit? returns true for deposits" do
    assert bank_transactions(:deposit_confirmed).credit?
  end

  test "debit? returns true for withdrawals" do
    assert bank_transactions(:withdrawal_confirmed).debit?
  end

  test "effective_amount is positive for credits" do
    deposit = bank_transactions(:deposit_confirmed)
    assert deposit.effective_amount > 0
  end

  test "effective_amount is negative for debits" do
    withdrawal = bank_transactions(:withdrawal_confirmed)
    assert withdrawal.effective_amount < 0
  end

  test "counterparty_info returns entity name when present" do
    transaction = bank_transactions(:deposit_confirmed)
    entity = entities(:customer_one)
    transaction.entity = entity
    assert_equal entity.display_name, transaction.counterparty_info
  end

  test "counterparty_info returns counterparty_name when no entity" do
    transaction = bank_transactions(:deposit_confirmed)
    assert_equal "Cliente XYZ", transaction.counterparty_info
  end

  test "document_info returns type and number" do
    transaction = bank_transactions(:deposit_confirmed)
    assert_equal "PIX: PIX123456", transaction.document_info
  end

  # Callbacks
  test "assigns transaction_number on create" do
    transaction = BankTransaction.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      transaction_date: Date.current,
      amount: 100,
      description: "New transaction"
    )
    assert_not_nil transaction.transaction_number
    assert transaction.transaction_number > 0
  end

  test "sets competence_date from transaction_date if not provided" do
    transaction = BankTransaction.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      transaction_date: Date.current,
      amount: 100,
      description: "Test"
    )
    assert_equal transaction.transaction_date, transaction.competence_date
  end

  # Reconciliation
  test "reconcile! marks transaction as reconciled" do
    transaction = bank_transactions(:withdrawal_pending_reconciliation)
    assert transaction.reconciliation_pendente?

    result = transaction.reconcile!(@user)

    assert result
    transaction.reload
    assert transaction.reconciliation_conciliado?
    assert_not_nil transaction.reconciled_at
    assert_equal @user, transaction.reconciled_by
  end

  test "reconcile! returns false if already reconciled" do
    transaction = bank_transactions(:deposit_confirmed)
    assert transaction.reconciliation_conciliado?

    result = transaction.reconcile!(@user)
    assert_not result
  end

  # Cancel
  test "cancel! cancels transaction" do
    transaction = bank_transactions(:deposit_pending)
    assert transaction.pending?

    result = transaction.cancel!
    assert result
    transaction.reload
    assert transaction.cancelled?
  end

  test "cancel! returns false if already cancelled" do
    transaction = bank_transactions(:cancelled_transaction)
    result = transaction.cancel!
    assert_not result
  end

  test "cancel! returns false if already reconciled" do
    transaction = bank_transactions(:deposit_confirmed)
    assert transaction.reconciliation_conciliado?

    result = transaction.cancel!
    assert_not result
  end
end
