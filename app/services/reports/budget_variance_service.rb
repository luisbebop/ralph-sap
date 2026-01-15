# frozen_string_literal: true

module Reports
  # Service for generating Budget vs Actual Variance reports (Orcado x Realizado)
  #
  # Compares budgeted amounts with actual accounting results from ledger entries.
  # Supports monthly and annual comparisons with variance calculations.
  #
  # Example usage:
  #   service = Reports::BudgetVarianceService.new(company: company)
  #   result = service.generate(
  #     budget_id: budget.id,
  #     start_date: Date.new(2024,1,1),
  #     end_date: Date.new(2024,12,31)
  #   )
  #
  #   result.items.each do |item|
  #     puts "#{item.account_name}: Budget #{item.budgeted} vs Actual #{item.actual} = Variance #{item.variance}"
  #   end
  #
  class BudgetVarianceService
    # Result struct for budget variance report
    Result = Struct.new(
      :company,
      :budget,
      :start_date,
      :end_date,
      :items,
      :revenue_items,
      :cost_items,
      :expense_items,
      :total_revenue_budgeted,
      :total_revenue_actual,
      :total_revenue_variance,
      :total_cost_budgeted,
      :total_cost_actual,
      :total_cost_variance,
      :total_expense_budgeted,
      :total_expense_actual,
      :total_expense_variance,
      :net_result_budgeted,
      :net_result_actual,
      :net_result_variance,
      keyword_init: true
    ) do
      def revenue_variance_percentage
        return BigDecimal("0") if total_revenue_budgeted.zero?
        ((total_revenue_variance / total_revenue_budgeted) * 100).round(2)
      end

      def cost_variance_percentage
        return BigDecimal("0") if total_cost_budgeted.zero?
        ((total_cost_variance / total_cost_budgeted) * 100).round(2)
      end

      def expense_variance_percentage
        return BigDecimal("0") if total_expense_budgeted.zero?
        ((total_expense_variance / total_expense_budgeted) * 100).round(2)
      end

      def net_result_variance_percentage
        return BigDecimal("0") if net_result_budgeted.zero?
        ((net_result_variance / net_result_budgeted.abs) * 100).round(2)
      end

      def budget_profitable?
        net_result_budgeted >= 0
      end

      def actual_profitable?
        net_result_actual >= 0
      end
    end

    # Variance item data for each account/budget line
    VarianceItem = Struct.new(
      :account,
      :cost_center,
      :budget_item,
      :budgeted,
      :actual,
      :variance,
      :variance_percentage,
      :monthly_data,
      keyword_init: true
    ) do
      def account_code
        account&.code
      end

      def account_name
        account&.name
      end

      def account_full_name
        account&.full_name
      end

      def account_type
        account&.account_type
      end

      def cost_center_name
        cost_center&.name
      end

      def favorable?
        case account_type
        when "revenue"
          variance >= 0 # Revenue above budget is favorable
        when "cost", "expense"
          variance <= 0 # Costs/expenses below budget is favorable
        else
          true
        end
      end

      def unfavorable?
        !favorable?
      end

      def has_variance?
        variance != 0
      end

      def display_name
        if cost_center.present?
          "#{account_full_name} - #{cost_center.full_name}"
        else
          account_full_name
        end
      end
    end

    # Monthly data point
    MonthlyData = Struct.new(
      :month,
      :month_name,
      :budgeted,
      :actual,
      :variance,
      :variance_percentage,
      keyword_init: true
    ) do
      def favorable?(account_type)
        case account_type
        when "revenue"
          variance >= 0
        when "cost", "expense"
          variance <= 0
        else
          true
        end
      end
    end

    MONTHS = %w[january february march april may june july august september october november december].freeze
    MONTH_NAMES_PT = {
      "january" => "Jan",
      "february" => "Fev",
      "march" => "Mar",
      "april" => "Abr",
      "may" => "Mai",
      "june" => "Jun",
      "july" => "Jul",
      "august" => "Ago",
      "september" => "Set",
      "october" => "Out",
      "november" => "Nov",
      "december" => "Dez"
    }.freeze

    def initialize(company:)
      @company = company
    end

    def generate(budget_id:, start_date:, end_date:, cost_center_id: nil, include_zero_variance: false)
      @budget = @company.budgets.find_by(id: budget_id)
      return nil unless @budget

      @start_date = start_date
      @end_date = end_date
      @cost_center_id = cost_center_id
      @include_zero_variance = include_zero_variance

      # Determine which months are in the period
      @months_in_period = calculate_months_in_period

      # Build variance items for each budget line
      @items = build_variance_items

      # Separate by type
      @revenue_items = @items.select { |i| i.account_type == "revenue" }
      @cost_items = @items.select { |i| i.account_type == "cost" }
      @expense_items = @items.select { |i| i.account_type == "expense" }

      # Calculate totals
      calculate_totals

      Result.new(
        company: @company,
        budget: @budget,
        start_date: @start_date,
        end_date: @end_date,
        items: @items,
        revenue_items: @revenue_items,
        cost_items: @cost_items,
        expense_items: @expense_items,
        total_revenue_budgeted: @total_revenue_budgeted,
        total_revenue_actual: @total_revenue_actual,
        total_revenue_variance: @total_revenue_variance,
        total_cost_budgeted: @total_cost_budgeted,
        total_cost_actual: @total_cost_actual,
        total_cost_variance: @total_cost_variance,
        total_expense_budgeted: @total_expense_budgeted,
        total_expense_actual: @total_expense_actual,
        total_expense_variance: @total_expense_variance,
        net_result_budgeted: @net_result_budgeted,
        net_result_actual: @net_result_actual,
        net_result_variance: @net_result_variance
      )
    end

    private

    def calculate_months_in_period
      return [] unless @budget.year == @start_date.year || @budget.year == @end_date.year

      months = []
      current = @start_date.beginning_of_month

      while current <= @end_date
        if current.year == @budget.year
          months << current.month
        end
        current = current.next_month
      end

      months
    end

    def build_variance_items
      items = []
      budget_items_scope = @budget.budget_items.includes(:account, :cost_center)

      if @cost_center_id.present?
        budget_items_scope = budget_items_scope.where(cost_center_id: @cost_center_id)
      end

      budget_items_scope.find_each do |budget_item|
        item = build_variance_item(budget_item)

        if @include_zero_variance || item.has_variance? || item.budgeted != 0 || item.actual != 0
          items << item
        end
      end

      # Sort by account code
      items.sort_by { |i| i.account_code || "" }
    end

    def build_variance_item(budget_item)
      account = budget_item.account
      cost_center = budget_item.cost_center

      # Calculate budgeted amount for period
      budgeted = calculate_budgeted_amount(budget_item)

      # Calculate actual amount from ledger entries
      actual = calculate_actual_amount(account, cost_center)

      # Calculate variance (actual - budgeted for revenue, budgeted - actual for costs/expenses)
      variance = calculate_variance(budgeted, actual, account.account_type)
      variance_percentage = calculate_variance_percentage(budgeted, variance)

      # Build monthly breakdown
      monthly_data = build_monthly_data(budget_item, account, cost_center)

      VarianceItem.new(
        account: account,
        cost_center: cost_center,
        budget_item: budget_item,
        budgeted: budgeted,
        actual: actual,
        variance: variance,
        variance_percentage: variance_percentage,
        monthly_data: monthly_data
      )
    end

    def calculate_budgeted_amount(budget_item)
      total = BigDecimal("0")

      @months_in_period.each do |month|
        month_name = MONTHS[month - 1]
        total += budget_item.send(month_name).to_d
      end

      total
    end

    def calculate_actual_amount(account, cost_center)
      entries = @company.ledger_entries
                        .by_account(account.id)
                        .where(entry_date: @start_date..@end_date)

      if cost_center.present?
        entries = entries.where(cost_center_id: cost_center.id)
      end

      total_debits = entries.sum(:debit_amount)
      total_credits = entries.sum(:credit_amount)

      # Calculate based on account nature
      case account.account_type
      when "revenue"
        # Revenue is credit-nature: credits increase
        total_credits - total_debits
      when "cost", "expense"
        # Costs/expenses are debit-nature: debits increase
        total_debits - total_credits
      else
        BigDecimal("0")
      end
    end

    def calculate_variance(budgeted, actual, account_type)
      # For revenue: positive variance means actual > budgeted (good)
      # For costs/expenses: negative variance means actual < budgeted (good)
      actual - budgeted
    end

    def calculate_variance_percentage(budgeted, variance)
      return BigDecimal("0") if budgeted.zero?
      ((variance / budgeted) * 100).round(2)
    end

    def build_monthly_data(budget_item, account, cost_center)
      data = []

      @months_in_period.each do |month|
        month_name = MONTHS[month - 1]
        month_start = Date.new(@budget.year, month, 1)
        month_end = month_start.end_of_month

        # Only include if within our date range
        effective_start = [month_start, @start_date].max
        effective_end = [month_end, @end_date].min

        next if effective_start > effective_end

        budgeted = budget_item.send(month_name).to_d

        # Get actual for this month
        entries = @company.ledger_entries
                          .by_account(account.id)
                          .where(entry_date: effective_start..effective_end)

        if cost_center.present?
          entries = entries.where(cost_center_id: cost_center.id)
        end

        total_debits = entries.sum(:debit_amount)
        total_credits = entries.sum(:credit_amount)

        actual = case account.account_type
                 when "revenue"
                   total_credits - total_debits
                 when "cost", "expense"
                   total_debits - total_credits
                 else
                   BigDecimal("0")
                 end

        variance = actual - budgeted
        variance_percentage = budgeted.zero? ? BigDecimal("0") : ((variance / budgeted) * 100).round(2)

        data << MonthlyData.new(
          month: month,
          month_name: MONTH_NAMES_PT[month_name],
          budgeted: budgeted,
          actual: actual,
          variance: variance,
          variance_percentage: variance_percentage
        )
      end

      data
    end

    def calculate_totals
      # Revenue totals
      @total_revenue_budgeted = @revenue_items.sum { |i| i.budgeted }
      @total_revenue_actual = @revenue_items.sum { |i| i.actual }
      @total_revenue_variance = @total_revenue_actual - @total_revenue_budgeted

      # Cost totals
      @total_cost_budgeted = @cost_items.sum { |i| i.budgeted }
      @total_cost_actual = @cost_items.sum { |i| i.actual }
      @total_cost_variance = @total_cost_actual - @total_cost_budgeted

      # Expense totals
      @total_expense_budgeted = @expense_items.sum { |i| i.budgeted }
      @total_expense_actual = @expense_items.sum { |i| i.actual }
      @total_expense_variance = @total_expense_actual - @total_expense_budgeted

      # Net result (revenue - costs - expenses)
      @net_result_budgeted = @total_revenue_budgeted - @total_cost_budgeted - @total_expense_budgeted
      @net_result_actual = @total_revenue_actual - @total_cost_actual - @total_expense_actual
      @net_result_variance = @net_result_actual - @net_result_budgeted
    end
  end
end
