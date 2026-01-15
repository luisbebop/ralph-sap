# frozen_string_literal: true

module Reports
  class BudgetVarianceController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!

    def index
      @budgets = current_company.budgets.active_budgets.ordered
      @cost_centers = current_company.cost_centers.analytical_only.active.ordered

      # Get selected budget
      @budget_id = params[:budget_id]
      @budget = current_company.budgets.find_by(id: @budget_id) if @budget_id.present?

      # Date range defaults based on budget year or current year
      if @budget.present?
        default_start = Date.new(@budget.year, 1, 1)
        default_end = Date.new(@budget.year, 12, 31)
      else
        default_start = Date.current.beginning_of_year
        default_end = Date.current.end_of_year
      end

      @start_date = params[:start_date].present? ? Date.parse(params[:start_date]) : default_start
      @end_date = params[:end_date].present? ? Date.parse(params[:end_date]) : default_end

      # Optional cost center filter
      @cost_center_id = params[:cost_center_id]

      # Include items with zero variance
      @include_zero_variance = params[:include_zero_variance] == "1"

      # Generate report only if a budget is selected
      if @budget.present?
        service = BudgetVarianceService.new(company: current_company)
        @result = service.generate(
          budget_id: @budget.id,
          start_date: @start_date,
          end_date: @end_date,
          cost_center_id: @cost_center_id.presence,
          include_zero_variance: @include_zero_variance
        )
      end
    end
  end
end
