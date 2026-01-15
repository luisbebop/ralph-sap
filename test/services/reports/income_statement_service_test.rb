# frozen_string_literal: true

require "test_helper"

module Reports
  class IncomeStatementServiceTest < ActiveSupport::TestCase
    setup do
      @company = companies(:default)
      @user = users(:default)
      @cash_account = accounts(:cash)
      @revenue_account = accounts(:revenue)
      @revenue_deductions_account = accounts(:revenue_deductions)
      @cost_account = accounts(:cost)
      @expense_account = accounts(:expenses)
      @capital_account = accounts(:capital)

      # Reset account balances and delete existing ledger entries
      LedgerEntry.delete_all
      JournalEntryLine.delete_all
      JournalEntry.delete_all
      Account.update_all(current_balance: 0)
    end

    test "returns empty results when no ledger entries exist" do
      service = IncomeStatementService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      assert_equal @company, result.company
      assert_equal 0, result.revenues.size
      assert_equal 0, result.revenue_deductions.size
      assert_equal 0, result.costs.size
      assert_equal 0, result.expenses.size
      assert_equal 0, result.gross_revenue.to_d
      assert_equal 0, result.net_revenue.to_d
      assert_equal 0, result.gross_profit.to_d
      assert_equal 0, result.net_income.to_d
      assert result.profitable?  # Zero is considered profitable (not a loss)
    end

    test "calculates gross revenue correctly" do
      # Revenue entry: Debit Cash 1000, Credit Revenue 1000
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 1000.00,
        date: Date.current
      )

      service = IncomeStatementService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      assert_equal 1000.00, result.gross_revenue.to_d
      assert_equal 1000.00, result.net_revenue.to_d
      assert result.profitable?
    end

    test "calculates revenue deductions correctly" do
      # Revenue entry: Debit Cash 1000, Credit Revenue 1000
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 1000.00,
        date: Date.current
      )

      # Tax on revenue (deduction): Debit Revenue Deductions 100, Credit Cash 100
      # In Brazilian accounting, deductions are debits to the 3.02 group
      create_and_post_entry(
        debit_account: @revenue_deductions_account,
        credit_account: @cash_account,
        amount: 100.00,
        date: Date.current
      )

      service = IncomeStatementService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      assert_equal 1000.00, result.gross_revenue.to_d
      assert_equal 100.00, result.total_deductions.to_d
      assert_equal 900.00, result.net_revenue.to_d
    end

    test "calculates costs correctly" do
      # Revenue entry: Debit Cash 1000, Credit Revenue 1000
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 1000.00,
        date: Date.current
      )

      # Cost entry: Debit Cost 400, Credit Cash 400
      create_and_post_entry(
        debit_account: @cost_account,
        credit_account: @cash_account,
        amount: 400.00,
        date: Date.current
      )

      service = IncomeStatementService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      assert_equal 1000.00, result.net_revenue.to_d
      assert_equal 400.00, result.total_costs.to_d
      assert_equal 600.00, result.gross_profit.to_d
    end

    test "calculates expenses correctly" do
      # Revenue entry: Debit Cash 1000, Credit Revenue 1000
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 1000.00,
        date: Date.current
      )

      # Expense entry: Debit Expense 300, Credit Cash 300
      create_and_post_entry(
        debit_account: @expense_account,
        credit_account: @cash_account,
        amount: 300.00,
        date: Date.current
      )

      service = IncomeStatementService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      assert_equal 1000.00, result.gross_profit.to_d
      assert_equal 300.00, result.total_expenses.to_d
      assert_equal 700.00, result.operating_income.to_d
      assert_equal 700.00, result.net_income.to_d
    end

    test "calculates complete DRE with all components" do
      # Revenue: 10000
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 10000.00,
        date: Date.current
      )

      # Revenue Deductions (taxes): 1000
      create_and_post_entry(
        debit_account: @revenue_deductions_account,
        credit_account: @cash_account,
        amount: 1000.00,
        date: Date.current
      )

      # Costs (CMV): 4000
      create_and_post_entry(
        debit_account: @cost_account,
        credit_account: @cash_account,
        amount: 4000.00,
        date: Date.current
      )

      # Expenses: 2000
      create_and_post_entry(
        debit_account: @expense_account,
        credit_account: @cash_account,
        amount: 2000.00,
        date: Date.current
      )

      service = IncomeStatementService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      # Gross Revenue = 10000
      assert_equal 10000.00, result.gross_revenue.to_d
      # Deductions = 1000
      assert_equal 1000.00, result.total_deductions.to_d
      # Net Revenue = 10000 - 1000 = 9000
      assert_equal 9000.00, result.net_revenue.to_d
      # Costs = 4000
      assert_equal 4000.00, result.total_costs.to_d
      # Gross Profit = 9000 - 4000 = 5000
      assert_equal 5000.00, result.gross_profit.to_d
      # Expenses = 2000
      assert_equal 2000.00, result.total_expenses.to_d
      # Operating Income = 5000 - 2000 = 3000
      assert_equal 3000.00, result.operating_income.to_d
      # Net Income = 3000
      assert_equal 3000.00, result.net_income.to_d
      assert result.profitable?
    end

    test "detects loss correctly" do
      # Revenue: 1000
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 1000.00,
        date: Date.current
      )

      # Expenses: 1500 (more than revenue)
      create_and_post_entry(
        debit_account: @expense_account,
        credit_account: @cash_account,
        amount: 1500.00,
        date: Date.current
      )

      service = IncomeStatementService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      assert_equal(-500.00, result.net_income.to_d)
      assert_not result.profitable?
    end

    test "calculates margins correctly" do
      # Revenue: 1000
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 1000.00,
        date: Date.current
      )

      # Costs: 400 (40%)
      create_and_post_entry(
        debit_account: @cost_account,
        credit_account: @cash_account,
        amount: 400.00,
        date: Date.current
      )

      # Expenses: 200 (20%)
      create_and_post_entry(
        debit_account: @expense_account,
        credit_account: @cash_account,
        amount: 200.00,
        date: Date.current
      )

      service = IncomeStatementService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      # Gross Margin = 600/1000 * 100 = 60%
      assert_equal 60.00, result.gross_margin.to_d
      # Operating Margin = 400/1000 * 100 = 40%
      assert_equal 40.00, result.operating_margin.to_d
      # Net Margin = 400/1000 * 100 = 40%
      assert_equal 40.00, result.net_margin.to_d
    end

    test "respects date range for entries" do
      # Entry in past month (should not be included)
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 5000.00,
        date: Date.current - 2.months
      )

      # Entry in current month (should be included)
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 1000.00,
        date: Date.current
      )

      # Entry in next month (should not be included)
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 3000.00,
        date: Date.current + 2.months
      )

      service = IncomeStatementService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      # Only the 1000 entry from current month should be counted
      assert_equal 1000.00, result.gross_revenue.to_d
    end

    test "handles zero revenue without division errors" do
      # No revenue, only expenses
      create_and_post_entry(
        debit_account: @expense_account,
        credit_account: @cash_account,
        amount: 100.00,
        date: Date.current
      )

      service = IncomeStatementService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      # Margins should be 0 when net revenue is 0
      assert_equal 0, result.gross_margin.to_d
      assert_equal 0, result.operating_margin.to_d
      assert_equal 0, result.net_margin.to_d
    end

    private

    def create_and_post_entry(debit_account:, credit_account:, amount:, date:)
      journal_entry = @company.journal_entries.create!(
        user: @user,
        entry_date: date,
        description: "Test entry"
      )
      journal_entry.lines.create!(
        account: debit_account,
        line_number: 1,
        debit_amount: amount,
        credit_amount: 0
      )
      journal_entry.lines.create!(
        account: credit_account,
        line_number: 2,
        debit_amount: 0,
        credit_amount: amount
      )
      journal_entry.post!(@user)
      journal_entry
    end
  end
end
