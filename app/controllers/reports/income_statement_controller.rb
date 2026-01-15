# frozen_string_literal: true

module Reports
  class IncomeStatementController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!

    def index
      # Default to current month
      @start_date = params[:start_date].present? ? Date.parse(params[:start_date]) : Date.current.beginning_of_month
      @end_date = params[:end_date].present? ? Date.parse(params[:end_date]) : Date.current.end_of_month

      # Generate income statement
      service = IncomeStatementService.new(company: current_company)
      @result = service.generate(
        start_date: @start_date,
        end_date: @end_date
      )
    end
  end
end
