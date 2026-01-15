# frozen_string_literal: true

require "test_helper"

module Reports
  class BudgetVarianceServiceTest < ActiveSupport::TestCase
    setup do
      @company = companies(:default)
      @user = users(:default)
      @budget = budgets(:budget_2025_approved)
      @cash_account = accounts(:cash)
      @revenue_account = accounts(:revenue)
      @cost_account = accounts(:cost)
      @expense_account = accounts(:expenses)

      # Reset account balances and delete existing ledger entries
      LedgerEntry.delete_all
      JournalEntryLine.delete_all
      JournalEntry.delete_all
      Account.update_all(current_balance: 0)
    end

    test "returns nil when budget is not found" do
      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: 99999,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 12, 31)
      )

      assert_nil result
    end

    test "returns empty results when no actual entries exist" do
      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 12, 31)
      )

      assert_not_nil result
      assert_equal @company, result.company
      assert_equal @budget, result.budget

      # Should have budget items with budget amounts but zero actual
      assert result.items.any?
      assert_equal 120000.00, result.total_revenue_budgeted.to_d
      assert_equal 0, result.total_revenue_actual.to_d
      assert_equal(-120000.00, result.total_revenue_variance.to_d)
    end

    test "calculates revenue variance correctly" do
      # Create actual revenue entry
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 15000.00,
        date: Date.new(2025, 1, 15)
      )

      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 1, 31)
      )

      # Budget for January: 10000, Actual: 15000
      assert_equal 10000.00, result.total_revenue_budgeted.to_d
      assert_equal 15000.00, result.total_revenue_actual.to_d
      assert_equal 5000.00, result.total_revenue_variance.to_d
      assert_equal 50.00, result.revenue_variance_percentage.to_d
    end

    test "calculates cost variance correctly" do
      # Create actual cost entry
      create_and_post_entry(
        debit_account: @cost_account,
        credit_account: @cash_account,
        amount: 2000.00,
        date: Date.new(2025, 1, 15)
      )

      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 1, 31)
      )

      # Budget for January: 1500, Actual: 2000 (unfavorable)
      assert_equal 1500.00, result.total_cost_budgeted.to_d
      assert_equal 2000.00, result.total_cost_actual.to_d
      assert_equal 500.00, result.total_cost_variance.to_d
    end

    test "calculates expense variance correctly" do
      # Create actual expense entry
      create_and_post_entry(
        debit_account: @expense_account,
        credit_account: @cash_account,
        amount: 4000.00,
        date: Date.new(2025, 1, 15)
      )

      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 1, 31)
      )

      # Budget for January: 5000, Actual: 4000 (favorable)
      assert_equal 5000.00, result.total_expense_budgeted.to_d
      assert_equal 4000.00, result.total_expense_actual.to_d
      assert_equal(-1000.00, result.total_expense_variance.to_d)
    end

    test "calculates net result variance correctly" do
      # Revenue: budget 10000, actual 12000 (+2000)
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 12000.00,
        date: Date.new(2025, 1, 15)
      )

      # Cost: budget 1500, actual 1000 (-500 favorable)
      create_and_post_entry(
        debit_account: @cost_account,
        credit_account: @cash_account,
        amount: 1000.00,
        date: Date.new(2025, 1, 15)
      )

      # Expense: budget 5000, actual 4500 (-500 favorable)
      create_and_post_entry(
        debit_account: @expense_account,
        credit_account: @cash_account,
        amount: 4500.00,
        date: Date.new(2025, 1, 15)
      )

      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 1, 31)
      )

      # Net result budget: 10000 - 1500 - 5000 = 3500
      # Net result actual: 12000 - 1000 - 4500 = 6500
      # Variance: 6500 - 3500 = 3000
      assert_equal 3500.00, result.net_result_budgeted.to_d
      assert_equal 6500.00, result.net_result_actual.to_d
      assert_equal 3000.00, result.net_result_variance.to_d
      assert result.actual_profitable?
      assert result.budget_profitable?
    end

    test "respects date range filtering" do
      # January entry
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 15000.00,
        date: Date.new(2025, 1, 15)
      )

      # February entry (should be excluded)
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 20000.00,
        date: Date.new(2025, 2, 15)
      )

      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 1, 31)
      )

      # Only January budget (10000) and actual (15000) should be included
      assert_equal 10000.00, result.total_revenue_budgeted.to_d
      assert_equal 15000.00, result.total_revenue_actual.to_d
    end

    test "calculates variance for multiple months" do
      # January revenue
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 12000.00,
        date: Date.new(2025, 1, 15)
      )

      # February revenue
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 8000.00,
        date: Date.new(2025, 2, 15)
      )

      # March revenue
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 11000.00,
        date: Date.new(2025, 3, 15)
      )

      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 3, 31)
      )

      # Budget: 10000 * 3 = 30000
      # Actual: 12000 + 8000 + 11000 = 31000
      # Variance: 31000 - 30000 = 1000
      assert_equal 30000.00, result.total_revenue_budgeted.to_d
      assert_equal 31000.00, result.total_revenue_actual.to_d
      assert_equal 1000.00, result.total_revenue_variance.to_d
    end

    test "favorable variance detection for revenue" do
      # Revenue above budget is favorable
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 15000.00,
        date: Date.new(2025, 1, 15)
      )

      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 1, 31)
      )

      revenue_item = result.revenue_items.first
      assert revenue_item.favorable?
      assert_not revenue_item.unfavorable?
    end

    test "unfavorable variance detection for revenue" do
      # Revenue below budget is unfavorable
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 5000.00,
        date: Date.new(2025, 1, 15)
      )

      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 1, 31)
      )

      revenue_item = result.revenue_items.first
      assert revenue_item.unfavorable?
      assert_not revenue_item.favorable?
    end

    test "favorable variance detection for expense" do
      # Expense below budget is favorable
      create_and_post_entry(
        debit_account: @expense_account,
        credit_account: @cash_account,
        amount: 3000.00,
        date: Date.new(2025, 1, 15)
      )

      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 1, 31)
      )

      expense_item = result.expense_items.first
      assert expense_item.favorable?
    end

    test "unfavorable variance detection for expense" do
      # Expense above budget is unfavorable
      create_and_post_entry(
        debit_account: @expense_account,
        credit_account: @cash_account,
        amount: 7000.00,
        date: Date.new(2025, 1, 15)
      )

      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 1, 31)
      )

      expense_item = result.expense_items.first
      assert expense_item.unfavorable?
    end

    test "handles zero budget without division errors" do
      # Create a new budget with zero amounts
      zero_budget = @company.budgets.create!(
        name: "Empty Budget",
        year: 2025,
        version: "3.0",
        status: :approved
      )

      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: zero_budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 12, 31)
      )

      assert_equal 0, result.revenue_variance_percentage.to_d
      assert_equal 0, result.cost_variance_percentage.to_d
      assert_equal 0, result.expense_variance_percentage.to_d
      assert_equal 0, result.net_result_variance_percentage.to_d
    end

    test "include zero variance option works" do
      service = BudgetVarianceService.new(company: @company)

      # Without zero variance (default)
      result_without = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 1, 31),
        include_zero_variance: false
      )

      # With zero variance
      result_with = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 1, 31),
        include_zero_variance: true
      )

      # Both should include items with budgeted amounts (not zero)
      assert result_without.items.any?
      assert result_with.items.any?
    end

    test "monthly data is calculated correctly" do
      # January revenue
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 12000.00,
        date: Date.new(2025, 1, 15)
      )

      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 1, 31)
      )

      revenue_item = result.revenue_items.first
      assert revenue_item.monthly_data.any?

      january_data = revenue_item.monthly_data.find { |m| m.month == 1 }
      assert_not_nil january_data
      assert_equal "Jan", january_data.month_name
      assert_equal 10000.00, january_data.budgeted.to_d
      assert_equal 12000.00, january_data.actual.to_d
      assert_equal 2000.00, january_data.variance.to_d
    end

    test "variance percentage calculation" do
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 15000.00,
        date: Date.new(2025, 1, 15)
      )

      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 1, 31)
      )

      # Budget: 10000, Actual: 15000, Variance: 5000
      # Percentage: (5000 / 10000) * 100 = 50%
      assert_equal 50.00, result.revenue_variance_percentage.to_d
    end

    test "items are sorted by account code" do
      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 12, 31)
      )

      # Items should be sorted by account code
      codes = result.items.map(&:account_code)
      assert_equal codes.sort, codes
    end

    test "variance item helper methods" do
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 15000.00,
        date: Date.new(2025, 1, 15)
      )

      service = BudgetVarianceService.new(company: @company)
      result = service.generate(
        budget_id: @budget.id,
        start_date: Date.new(2025, 1, 1),
        end_date: Date.new(2025, 1, 31)
      )

      item = result.revenue_items.first

      assert_not_nil item.account_code
      assert_not_nil item.account_name
      assert_not_nil item.account_full_name
      assert_equal "revenue", item.account_type
      assert item.has_variance?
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
