# frozen_string_literal: true

module Accounting
  class TrialBalanceController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!

    def index
      # Default to current month
      @start_date = params[:start_date].present? ? Date.parse(params[:start_date]) : Date.current.beginning_of_month
      @end_date = params[:end_date].present? ? Date.parse(params[:end_date]) : Date.current.end_of_month
      @include_zero_balances = params[:include_zero_balances] == "1"
      @account_type = params[:account_type].presence

      # Generate trial balance
      service = TrialBalanceService.new(company: current_company)
      @result = service.generate(
        start_date: @start_date,
        end_date: @end_date,
        include_zero_balances: @include_zero_balances,
        account_type: @account_type
      )
    end
  end
end
