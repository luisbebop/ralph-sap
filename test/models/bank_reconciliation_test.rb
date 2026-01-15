# frozen_string_literal: true

require "test_helper"

class BankReconciliationTest < ActiveSupport::TestCase
  setup do
    @company = companies(:acme)
    @bank_account = bank_accounts(:acme_main)
    @user = users(:admin)
    Current.company = @company
  end

  # Validations
  test "valid bank reconciliation" do
    reconciliation = BankReconciliation.new(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month,
      statement_opening_balance: 1000.00,
      statement_closing_balance: 1500.00,
      system_opening_balance: 1000.00,
      system_closing_balance: 1500.00
    )
    assert reconciliation.valid?
  end

  test "requires company" do
    # Clear Current.company so auto-assignment doesn't happen
    Current.company = nil
    reconciliation = BankReconciliation.new(
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month
    )
    reconciliation.company = nil  # Explicitly clear in case it was set
    assert_not reconciliation.valid?
    assert reconciliation.errors[:company].any?
  end

  test "requires bank account" do
    reconciliation = BankReconciliation.new(
      company: @company,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month
    )
    assert_not reconciliation.valid?
    assert reconciliation.errors[:bank_account].any?
  end

  test "requires user" do
    reconciliation = BankReconciliation.new(
      company: @company,
      bank_account: @bank_account,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month
    )
    assert_not reconciliation.valid?
    assert reconciliation.errors[:user].any?
  end

  test "requires reconciliation date" do
    reconciliation = BankReconciliation.new(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month
    )
    assert_not reconciliation.valid?
    assert reconciliation.errors[:reconciliation_date].any?
  end

  test "requires start date" do
    reconciliation = BankReconciliation.new(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current,
      end_date: Date.current.end_of_month
    )
    assert_not reconciliation.valid?
    assert reconciliation.errors[:start_date].any?
  end

  test "requires end date" do
    reconciliation = BankReconciliation.new(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month
    )
    assert_not reconciliation.valid?
    assert reconciliation.errors[:end_date].any?
  end

  test "end date must be after start date" do
    reconciliation = BankReconciliation.new(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current,
      end_date: Date.current - 1.day
    )
    assert_not reconciliation.valid?
    assert reconciliation.errors[:end_date].any?
  end

  test "auto-generates reconciliation number" do
    reconciliation = BankReconciliation.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month
    )
    assert reconciliation.reconciliation_number.present?
    assert_match(/^\d{6}$/, reconciliation.reconciliation_number)
  end

  test "reconciliation number is unique per company" do
    reconciliation1 = BankReconciliation.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month
    )

    reconciliation2 = BankReconciliation.new(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_number: reconciliation1.reconciliation_number,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month
    )
    assert_not reconciliation2.valid?
    assert reconciliation2.errors[:reconciliation_number].any?
  end

  # Status enum
  test "default status is draft" do
    reconciliation = BankReconciliation.new
    assert reconciliation.status_draft?
  end

  test "status can be in_progress" do
    reconciliation = BankReconciliation.new(status: :in_progress)
    assert reconciliation.status_in_progress?
  end

  test "status can be completed" do
    reconciliation = BankReconciliation.new(status: :completed)
    assert reconciliation.status_completed?
  end

  test "status can be cancelled" do
    reconciliation = BankReconciliation.new(status: :cancelled)
    assert reconciliation.status_cancelled?
  end

  # Status labels
  test "status label returns correct Portuguese label" do
    assert_equal "Rascunho", BankReconciliation.new(status: :draft).status_label
    assert_equal "Em Andamento", BankReconciliation.new(status: :in_progress).status_label
    assert_equal "Concluída", BankReconciliation.new(status: :completed).status_label
    assert_equal "Cancelada", BankReconciliation.new(status: :cancelled).status_label
  end

  test "status color returns correct color" do
    assert_equal "gray", BankReconciliation.new(status: :draft).status_color
    assert_equal "yellow", BankReconciliation.new(status: :in_progress).status_color
    assert_equal "green", BankReconciliation.new(status: :completed).status_color
    assert_equal "red", BankReconciliation.new(status: :cancelled).status_color
  end

  # Balance calculations
  test "balanced? returns true when difference is zero" do
    reconciliation = BankReconciliation.new(
      statement_closing_balance: 1000.00,
      system_closing_balance: 1000.00
    )
    reconciliation.calculate_difference
    assert reconciliation.balanced?
  end

  test "balanced? returns true when difference is within tolerance" do
    reconciliation = BankReconciliation.new(
      statement_closing_balance: 1000.00,
      system_closing_balance: 1000.005
    )
    reconciliation.calculate_difference
    assert reconciliation.balanced?
  end

  test "balanced? returns false when difference exceeds tolerance" do
    reconciliation = BankReconciliation.new(
      statement_closing_balance: 1000.00,
      system_closing_balance: 999.00
    )
    reconciliation.calculate_difference
    assert_not reconciliation.balanced?
  end

  test "calculate_difference sets correct difference" do
    reconciliation = BankReconciliation.new(
      statement_closing_balance: 1500.00,
      system_closing_balance: 1400.00
    )
    reconciliation.calculate_difference
    assert_equal 100.00, reconciliation.difference
  end

  # Editable state
  test "editable? returns true for draft status" do
    reconciliation = BankReconciliation.new(status: :draft)
    assert reconciliation.editable?
  end

  test "editable? returns true for in_progress status" do
    reconciliation = BankReconciliation.new(status: :in_progress)
    assert reconciliation.editable?
  end

  test "editable? returns false for completed status" do
    reconciliation = BankReconciliation.new(status: :completed)
    assert_not reconciliation.editable?
  end

  test "editable? returns false for cancelled status" do
    reconciliation = BankReconciliation.new(status: :cancelled)
    assert_not reconciliation.editable?
  end

  # Period description
  test "period description for same day" do
    reconciliation = BankReconciliation.new(
      start_date: Date.new(2026, 1, 15),
      end_date: Date.new(2026, 1, 15)
    )
    assert_equal "15/01/2026", reconciliation.period_description
  end

  test "period description for date range" do
    reconciliation = BankReconciliation.new(
      start_date: Date.new(2026, 1, 1),
      end_date: Date.new(2026, 1, 31)
    )
    assert_equal "01/01/2026 - 31/01/2026", reconciliation.period_description
  end

  # Formatted amounts
  test "formatted amounts return Brazilian currency format" do
    reconciliation = BankReconciliation.new(
      statement_opening_balance: 1234.56,
      statement_closing_balance: 5678.90,
      system_opening_balance: 1234.56,
      system_closing_balance: 5678.90,
      difference: 0,
      total_reconciled: 10000,
      total_pending: 500
    )

    assert_match(/R\$/, reconciliation.formatted_statement_opening_balance)
    assert_match(/R\$/, reconciliation.formatted_statement_closing_balance)
    assert_match(/R\$/, reconciliation.formatted_system_opening_balance)
    assert_match(/R\$/, reconciliation.formatted_system_closing_balance)
    assert_match(/R\$/, reconciliation.formatted_difference)
    assert_match(/R\$/, reconciliation.formatted_total_reconciled)
    assert_match(/R\$/, reconciliation.formatted_total_pending)
  end

  # Start action
  test "start! changes status from draft to in_progress" do
    reconciliation = BankReconciliation.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month,
      status: :draft
    )

    assert reconciliation.start!
    assert reconciliation.status_in_progress?
  end

  test "start! returns false if not in draft status" do
    reconciliation = BankReconciliation.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month,
      status: :in_progress
    )

    assert_not reconciliation.start!
  end

  # Cancel action
  test "cancel! changes status to cancelled" do
    reconciliation = BankReconciliation.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month,
      status: :in_progress
    )

    assert reconciliation.cancel!
    assert reconciliation.status_cancelled?
  end

  test "cancel! returns false if completed" do
    reconciliation = BankReconciliation.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month,
      status: :completed,
      completed_at: Time.current,
      completed_by: @user
    )

    assert_not reconciliation.cancel!
  end

  # Scopes
  test "ordered scope returns reconciliations by date descending" do
    reconciliation1 = BankReconciliation.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current - 1.day,
      start_date: (Date.current - 1.month).beginning_of_month,
      end_date: (Date.current - 1.month).end_of_month
    )

    reconciliation2 = BankReconciliation.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month
    )

    ordered = BankReconciliation.ordered
    assert_equal reconciliation2, ordered.first
    assert_equal reconciliation1, ordered.second
  end

  test "by_bank_account scope filters by bank account" do
    other_bank_account = BankAccount.create!(
      company: @company,
      bank_code: "341",
      bank_name: "Itau",
      agency: "0001",
      account_number: "54321",
      name: "Conta Secundaria",
      account_type: :corrente
    )

    reconciliation1 = BankReconciliation.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month
    )

    reconciliation2 = BankReconciliation.create!(
      company: @company,
      bank_account: other_bank_account,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month
    )

    result = BankReconciliation.by_bank_account(@bank_account.id)
    assert_includes result, reconciliation1
    assert_not_includes result, reconciliation2
  end

  test "by_status scope filters by status" do
    reconciliation1 = BankReconciliation.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month,
      status: :draft
    )

    reconciliation2 = BankReconciliation.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      reconciliation_date: Date.current + 1.day,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current.end_of_month,
      status: :in_progress
    )

    result = BankReconciliation.by_status(:draft)
    assert_includes result, reconciliation1
    assert_not_includes result, reconciliation2
  end
end
