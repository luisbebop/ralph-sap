# frozen_string_literal: true

require "test_helper"

class BankStatementTest < ActiveSupport::TestCase
  setup do
    @company = companies(:acme)
    @bank_account = bank_accounts(:conta_principal)
    @user = users(:admin)
  end

  # Validations
  test "requires statement_number" do
    statement = BankStatement.new(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "test.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current
    )
    assert statement.valid?
    assert statement.statement_number.present?
  end

  test "requires file_name" do
    statement = BankStatement.new(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current
    )
    assert_not statement.valid?
    assert_includes statement.errors[:file_name], "can't be blank"
  end

  test "requires file_type" do
    statement = BankStatement.new(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "test.ofx",
      start_date: Date.current.beginning_of_month,
      end_date: Date.current
    )
    assert_not statement.valid?
    assert_includes statement.errors[:file_type], "can't be blank"
  end

  test "requires start_date" do
    statement = BankStatement.new(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "test.ofx",
      file_type: :ofx,
      end_date: Date.current
    )
    assert_not statement.valid?
    assert_includes statement.errors[:start_date], "can't be blank"
  end

  test "requires end_date" do
    statement = BankStatement.new(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "test.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month
    )
    assert_not statement.valid?
    assert_includes statement.errors[:end_date], "can't be blank"
  end

  test "end_date must be after or equal to start_date" do
    statement = BankStatement.new(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "test.ofx",
      file_type: :ofx,
      start_date: Date.current,
      end_date: Date.current - 1.day
    )
    assert_not statement.valid?
    assert_includes statement.errors[:end_date], "deve ser maior ou igual a data inicial"
  end

  test "statement_number must be unique per company and bank_account" do
    existing = BankStatement.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      statement_number: "000001",
      file_name: "test1.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current
    )

    duplicate = BankStatement.new(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      statement_number: "000001",
      file_name: "test2.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current
    )
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:statement_number], "has already been taken"
  end

  # Enums
  test "status enum values" do
    statement = BankStatement.new
    assert_equal "pending", statement.status
    assert statement.pending?

    statement.status = :processing
    assert statement.processing?

    statement.status = :completed
    assert statement.completed?

    statement.status = :failed
    assert statement.failed?
  end

  test "file_type enum values" do
    statement = BankStatement.new(file_type: :ofx)
    assert statement.ofx?

    statement.file_type = :csv
    assert statement.csv?
  end

  # Labels and colors
  test "status_label returns Portuguese label" do
    statement = BankStatement.new(status: :pending)
    assert_equal "Pendente", statement.status_label

    statement.status = :completed
    assert_equal "Concluido", statement.status_label
  end

  test "status_color returns correct color" do
    statement = BankStatement.new(status: :pending)
    assert_equal "yellow", statement.status_color

    statement.status = :completed
    assert_equal "green", statement.status_color

    statement.status = :failed
    assert_equal "red", statement.status_color
  end

  test "file_type_label returns uppercase format" do
    statement = BankStatement.new(file_type: :ofx)
    assert_equal "OFX", statement.file_type_label

    statement.file_type = :csv
    assert_equal "CSV", statement.file_type_label
  end

  # Calculations
  test "import_success_rate calculates correctly" do
    statement = BankStatement.new(
      total_transactions: 100,
      imported_transactions: 85
    )
    assert_equal 85.0, statement.import_success_rate
  end

  test "import_success_rate returns 0 when total_transactions is zero" do
    statement = BankStatement.new(total_transactions: 0)
    assert_equal 0, statement.import_success_rate
  end

  test "has_errors? returns true when error_transactions is positive" do
    statement = BankStatement.new(error_transactions: 5)
    assert statement.has_errors?
  end

  test "has_errors? returns true when error_messages present" do
    statement = BankStatement.new(error_messages: "Some error")
    assert statement.has_errors?
  end

  test "has_errors? returns false when no errors" do
    statement = BankStatement.new(error_transactions: 0, error_messages: nil)
    assert_not statement.has_errors?
  end

  # Status transitions
  test "mark_processing! updates status" do
    statement = BankStatement.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "test.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current
    )

    statement.mark_processing!
    assert statement.processing?
  end

  test "mark_completed! updates status and stats" do
    statement = BankStatement.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "test.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current
    )

    statement.mark_completed!(
      imported: 50,
      duplicates: 10,
      errors: 2,
      error_messages: "Line 5: invalid date"
    )

    assert statement.completed?
    assert_equal 50, statement.imported_transactions
    assert_equal 10, statement.duplicate_transactions
    assert_equal 2, statement.error_transactions
    assert_equal "Line 5: invalid date", statement.error_messages
    assert statement.processed_at.present?
  end

  test "mark_failed! updates status with error message" do
    statement = BankStatement.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "test.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current
    )

    statement.mark_failed!("Invalid file format")

    assert statement.failed?
    assert_equal "Invalid file format", statement.error_messages
    assert statement.processed_at.present?
  end

  # can_be_deleted?
  test "can_be_deleted? returns true when no transactions" do
    statement = BankStatement.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "test.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current
    )

    assert statement.can_be_deleted?
  end

  # Period description
  test "period_description for same month period" do
    statement = BankStatement.new(
      start_date: Date.new(2024, 1, 1),
      end_date: Date.new(2024, 1, 31)
    )

    description = statement.period_description
    assert description.include?("2024")
  end

  test "period_description for different months" do
    statement = BankStatement.new(
      start_date: Date.new(2024, 1, 1),
      end_date: Date.new(2024, 3, 31)
    )

    description = statement.period_description
    assert description.include?("-")
  end

  # Formatted balances
  test "formatted_opening_balance with value" do
    statement = BankStatement.new(opening_balance: 1234.56)
    assert_equal "R$ 1.234,56", statement.formatted_opening_balance
  end

  test "formatted_opening_balance without value" do
    statement = BankStatement.new(opening_balance: nil)
    assert_equal "N/A", statement.formatted_opening_balance
  end

  test "formatted_closing_balance with negative value" do
    statement = BankStatement.new(closing_balance: -500.00)
    assert_equal "-R$ 500,00", statement.formatted_closing_balance
  end

  # Auto-generated statement number
  test "generates sequential statement_number on create" do
    statement1 = BankStatement.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "test1.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current
    )
    assert_equal "000001", statement1.statement_number

    statement2 = BankStatement.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "test2.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current
    )
    assert_equal "000002", statement2.statement_number
  end

  # Scopes
  test "ordered scope returns descending by created_at" do
    statement1 = BankStatement.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "old.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current,
      created_at: 2.days.ago
    )

    statement2 = BankStatement.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "new.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current,
      created_at: 1.day.ago
    )

    ordered = @company.bank_statements.ordered
    assert_equal statement2, ordered.first
    assert_equal statement1, ordered.second
  end

  test "by_status scope filters by status" do
    completed = BankStatement.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "completed.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current,
      status: :completed
    )

    pending = BankStatement.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "pending.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current,
      status: :pending
    )

    completed_statements = @company.bank_statements.by_status(:completed)
    assert_includes completed_statements, completed
    assert_not_includes completed_statements, pending
  end

  test "by_bank_account scope filters by bank account" do
    other_account = BankAccount.create!(
      company: @company,
      bank_code: "033",
      bank_name: "Santander",
      agency: "1234",
      account_number: "567890",
      name: "Conta Santander",
      opening_balance: 0,
      current_balance: 0
    )

    statement1 = BankStatement.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      file_name: "principal.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current
    )

    statement2 = BankStatement.create!(
      company: @company,
      bank_account: other_account,
      user: @user,
      file_name: "santander.ofx",
      file_type: :ofx,
      start_date: Date.current.beginning_of_month,
      end_date: Date.current
    )

    filtered = @company.bank_statements.by_bank_account(@bank_account.id)
    assert_includes filtered, statement1
    assert_not_includes filtered, statement2
  end
end
