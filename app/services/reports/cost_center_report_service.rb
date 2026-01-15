# frozen_string_literal: true

module Reports
  # Service class for generating cost center reports
  #
  # Generates reports showing:
  # - Budget vs actual comparison
  # - Cost center balances by period
  # - Hierarchical totals
  #
  # Usage:
  #   result = Reports::CostCenterReportService.new(
  #     company: company,
  #     start_date: Date.parse("2024-01-01"),
  #     end_date: Date.parse("2024-12-31")
  #   ).call
  #
  class CostCenterReportService
    # Result struct for cost center balances
    CostCenterBalance = Struct.new(
      :cost_center,
      :opening_balance,
      :period_debits,
      :period_credits,
      :period_movement,
      :closing_balance,
      :budget_amount,
      :variance,
      :variance_percentage,
      :children_balances,
      keyword_init: true
    ) do
      def total_closing_balance
        if children_balances.any?
          children_balances.sum(&:total_closing_balance)
        else
          closing_balance
        end
      end

      def total_budget
        if children_balances.any?
          children_balances.sum(&:total_budget)
        else
          budget_amount
        end
      end

      def total_variance
        total_budget - total_closing_balance
      end

      def over_budget?
        total_closing_balance > total_budget && total_budget > 0
      end
    end

    Result = Struct.new(
      :success?,
      :cost_center_balances,
      :totals,
      :errors,
      keyword_init: true
    ) do
      def total_budget
        cost_center_balances.sum(&:total_budget)
      end

      def total_actual
        cost_center_balances.sum(&:total_closing_balance)
      end

      def total_variance
        total_budget - total_actual
      end

      def variance_percentage
        return 0 if total_budget.zero?
        ((total_budget - total_actual) / total_budget * 100).round(2)
      end
    end

    def initialize(company:, start_date:, end_date:, cost_center_id: nil)
      @company = company
      @start_date = start_date
      @end_date = end_date
      @cost_center_id = cost_center_id
      @errors = []
    end

    def call
      cost_center_balances = if @cost_center_id.present?
        cost_center = @company.cost_centers.find(@cost_center_id)
        [build_balance_for_cost_center(cost_center)]
      else
        build_balances_for_root_cost_centers
      end

      totals = calculate_totals(cost_center_balances)

      Result.new(
        success?: true,
        cost_center_balances: cost_center_balances,
        totals: totals,
        errors: []
      )
    rescue StandardError => e
      Result.new(
        success?: false,
        cost_center_balances: [],
        totals: {},
        errors: [e.message]
      )
    end

    private

    def build_balances_for_root_cost_centers
      @company.cost_centers.roots.active.ordered.map do |cost_center|
        build_balance_for_cost_center(cost_center)
      end
    end

    def build_balance_for_cost_center(cost_center)
      # Get ledger entries for this cost center in the period
      entries = LedgerEntry.where(
        company: @company,
        cost_center: cost_center,
        entry_date: @start_date..@end_date
      )

      # Calculate opening balance (entries before start_date)
      opening_entries = LedgerEntry.where(
        company: @company,
        cost_center: cost_center
      ).where("entry_date < ?", @start_date)

      opening_balance = opening_entries.sum(:debit_amount) - opening_entries.sum(:credit_amount)

      # Period movements
      period_debits = entries.sum(:debit_amount)
      period_credits = entries.sum(:credit_amount)
      period_movement = period_debits - period_credits

      # Closing balance
      closing_balance = opening_balance + period_movement

      # Budget comparison
      budget = cost_center.budget_amount || 0
      variance = budget - closing_balance

      variance_percentage = if budget > 0
        (variance / budget * 100).round(2)
      else
        0
      end

      # Recursively build children balances
      children_balances = cost_center.children.active.ordered.map do |child|
        build_balance_for_cost_center(child)
      end

      CostCenterBalance.new(
        cost_center: cost_center,
        opening_balance: opening_balance,
        period_debits: period_debits,
        period_credits: period_credits,
        period_movement: period_movement,
        closing_balance: closing_balance,
        budget_amount: budget,
        variance: variance,
        variance_percentage: variance_percentage,
        children_balances: children_balances
      )
    end

    def calculate_totals(cost_center_balances)
      {
        total_opening: cost_center_balances.sum(&:opening_balance),
        total_debits: cost_center_balances.sum(&:period_debits),
        total_credits: cost_center_balances.sum(&:period_credits),
        total_movement: cost_center_balances.sum(&:period_movement),
        total_closing: cost_center_balances.sum(&:total_closing_balance),
        total_budget: cost_center_balances.sum(&:total_budget),
        total_variance: cost_center_balances.sum(&:total_variance)
      }
    end
  end
end
