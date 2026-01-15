# frozen_string_literal: true

require "test_helper"

class Financial::BankReconciliationServiceTest < ActiveSupport::TestCase
  setup do
    @company = companies(:acme)
    @bank_account = bank_accounts(:acme_main)
    @user = users(:admin)
    Current.company = @company
  end

  # Create reconciliation
  test "create_reconciliation creates a new reconciliation" do
    service = Financial::BankReconciliationService.new(
      bank_account: @bank_account,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month,
      user: @user
    )

    result = service.create_reconciliation

    assert result.success?
    assert result.reconciliation.present?
    assert result.reconciliation.persisted?
    assert_equal :in_progress, result.reconciliation.status.to_sym
  end

  test "create_reconciliation fails without bank account" do
    service = Financial::BankReconciliationService.new(
      bank_account: nil,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month,
      user: @user
    )

    result = service.create_reconciliation

    assert_not result.success?
    assert result.errors.any?
  end

  test "create_reconciliation fails without user" do
    service = Financial::BankReconciliationService.new(
      bank_account: @bank_account,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month,
      user: nil
    )

    result = service.create_reconciliation

    assert_not result.success?
    assert result.errors.any?
  end

  test "create_reconciliation fails when end_date before start_date" do
    service = Financial::BankReconciliationService.new(
      bank_account: @bank_account,
      start_date: Date.current,
      end_date: Date.current - 1.day,
      user: @user
    )

    result = service.create_reconciliation

    assert_not result.success?
    assert result.errors.any?
  end

  test "create_reconciliation loads transactions from date range" do
    # Create some transactions in the date range
    transaction1 = BankTransaction.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      transaction_date: Date.current,
      amount: 100,
      description: "Test deposit",
      transaction_type: :deposito,
      category: :vendas,
      document_type: "PIX"
    )

    transaction2 = BankTransaction.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      transaction_date: Date.current,
      amount: 50,
      description: "Test withdrawal",
      transaction_type: :saque,
      category: :outros,
      document_type: "PIX"
    )

    service = Financial::BankReconciliationService.new(
      bank_account: @bank_account,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month,
      user: @user
    )

    result = service.create_reconciliation

    assert result.success?
    assert_equal 2, result.reconciliation.bank_transactions.count
    assert_includes result.reconciliation.bank_transactions, transaction1
    assert_includes result.reconciliation.bank_transactions, transaction2
  end

  # Reconcile transaction
  test "reconcile_transaction marks transaction as reconciled" do
    reconciliation = create_reconciliation_with_transactions

    service = Financial::BankReconciliationService.new(
      bank_account: @bank_account,
      start_date: reconciliation.start_date,
      end_date: reconciliation.end_date,
      user: @user
    )

    transaction = reconciliation.bank_transactions.first
    result = service.reconcile_transaction(reconciliation, transaction)

    assert result.success?
    assert transaction.reload.reconciliation_conciliado?
  end

  test "reconcile_transaction updates reconciliation statistics" do
    reconciliation = create_reconciliation_with_transactions

    service = Financial::BankReconciliationService.new(
      bank_account: @bank_account,
      start_date: reconciliation.start_date,
      end_date: reconciliation.end_date,
      user: @user
    )

    transaction = reconciliation.bank_transactions.first
    initial_reconciled = reconciliation.reconciled_transactions

    service.reconcile_transaction(reconciliation, transaction)

    assert_equal initial_reconciled + 1, reconciliation.reload.reconciled_transactions
  end

  test "reconcile_transaction fails for non-editable reconciliation" do
    reconciliation = create_reconciliation_with_transactions
    reconciliation.update!(status: :completed, completed_at: Time.current, completed_by: @user)

    service = Financial::BankReconciliationService.new(
      bank_account: @bank_account,
      start_date: reconciliation.start_date,
      end_date: reconciliation.end_date,
      user: @user
    )

    transaction = reconciliation.bank_transactions.first
    result = service.reconcile_transaction(reconciliation, transaction)

    assert_not result.success?
    assert result.errors.any?
  end

  # Unreconcile transaction
  test "unreconcile_transaction marks transaction as pending" do
    reconciliation = create_reconciliation_with_transactions
    transaction = reconciliation.bank_transactions.first
    transaction.update!(reconciliation_status: :conciliado)

    service = Financial::BankReconciliationService.new(
      bank_account: @bank_account,
      start_date: reconciliation.start_date,
      end_date: reconciliation.end_date,
      user: @user
    )

    result = service.unreconcile_transaction(reconciliation, transaction)

    assert result.success?
    assert transaction.reload.reconciliation_pendente?
  end

  test "unreconcile_transaction updates reconciliation statistics" do
    reconciliation = create_reconciliation_with_transactions
    transaction = reconciliation.bank_transactions.first
    transaction.update!(reconciliation_status: :conciliado)
    reconciliation.update_statistics!

    initial_reconciled = reconciliation.reconciled_transactions
    initial_pending = reconciliation.pending_transactions

    service = Financial::BankReconciliationService.new(
      bank_account: @bank_account,
      start_date: reconciliation.start_date,
      end_date: reconciliation.end_date,
      user: @user
    )

    service.unreconcile_transaction(reconciliation, transaction)
    reconciliation.reload

    assert_equal initial_reconciled - 1, reconciliation.reconciled_transactions
    assert_equal initial_pending + 1, reconciliation.pending_transactions
  end

  # Mark divergent
  test "mark_divergent marks transaction as divergent" do
    reconciliation = create_reconciliation_with_transactions

    service = Financial::BankReconciliationService.new(
      bank_account: @bank_account,
      start_date: reconciliation.start_date,
      end_date: reconciliation.end_date,
      user: @user
    )

    transaction = reconciliation.bank_transactions.first
    result = service.mark_divergent(reconciliation, transaction)

    assert result.success?
    assert transaction.reload.reconciliation_divergente?
  end

  test "mark_divergent updates reconciliation statistics" do
    reconciliation = create_reconciliation_with_transactions
    initial_divergent = reconciliation.divergent_transactions

    service = Financial::BankReconciliationService.new(
      bank_account: @bank_account,
      start_date: reconciliation.start_date,
      end_date: reconciliation.end_date,
      user: @user
    )

    transaction = reconciliation.bank_transactions.first
    service.mark_divergent(reconciliation, transaction)

    assert_equal initial_divergent + 1, reconciliation.reload.divergent_transactions
  end

  # Auto-match
  test "auto_match reconciles transactions with statement_id" do
    reconciliation = create_reconciliation_with_transactions
    transaction = reconciliation.bank_transactions.first
    transaction.update!(statement_id: "ABC123")

    service = Financial::BankReconciliationService.new(
      bank_account: @bank_account,
      start_date: reconciliation.start_date,
      end_date: reconciliation.end_date,
      user: @user
    )

    result = service.auto_match(reconciliation)

    assert result.success?
    assert result.matched_count.positive?
    assert transaction.reload.reconciliation_conciliado?
  end

  test "auto_match returns unmatched count" do
    reconciliation = create_reconciliation_with_transactions

    service = Financial::BankReconciliationService.new(
      bank_account: @bank_account,
      start_date: reconciliation.start_date,
      end_date: reconciliation.end_date,
      user: @user
    )

    result = service.auto_match(reconciliation)

    assert result.success?
    assert_kind_of Integer, result.unmatched_count
  end

  private

  def create_reconciliation_with_transactions
    # Create transactions first
    BankTransaction.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      transaction_date: Date.current,
      amount: 100,
      description: "Test deposit",
      transaction_type: :deposito,
      category: :vendas,
      document_type: "PIX"
    )

    BankTransaction.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      transaction_date: Date.current,
      amount: 50,
      description: "Test withdrawal",
      transaction_type: :saque,
      category: :outros,
      document_type: "PIX"
    )

    service = Financial::BankReconciliationService.new(
      bank_account: @bank_account,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month,
      user: @user
    )

    result = service.create_reconciliation
    result.reconciliation
  end
end
