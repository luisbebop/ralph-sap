# frozen_string_literal: true

module Reports
  class BalanceSheetController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!

    def index
      # Default to current date
      @reference_date = params[:reference_date].present? ? Date.parse(params[:reference_date]) : Date.current
      @comparison_date = params[:comparison_date].present? ? Date.parse(params[:comparison_date]) : nil

      # Generate balance sheet
      service = BalanceSheetService.new(company: current_company)
      @result = service.generate(
        reference_date: @reference_date,
        comparison_date: @comparison_date
      )
    end
  end
end
