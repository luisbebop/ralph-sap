# frozen_string_literal: true

module Accounting
  class LedgerController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!
    before_action :load_accounts

    def index
      @ledger_entries = []
      @opening_balance = 0
      @total_debits = 0
      @total_credits = 0
      @closing_balance = 0
      @opening_balance_type = "D"
      @closing_balance_type = "D"

      return unless params[:account_id].present?

      @account = current_company.accounts.find_by(id: params[:account_id])
      return unless @account

      # Parse date range
      @start_date = params[:start_date].present? ? Date.parse(params[:start_date]) : Date.current.beginning_of_month
      @end_date = params[:end_date].present? ? Date.parse(params[:end_date]) : Date.current.end_of_month

      # Use service to query ledger
      service = LedgerQueryService.new(company: current_company, account: @account)
      result = service.query(start_date: @start_date, end_date: @end_date)

      @ledger_entries = result.entries
      @opening_balance = result.opening_balance
      @opening_balance_type = result.opening_balance_type
      @total_debits = result.total_debits
      @total_credits = result.total_credits
      @closing_balance = result.closing_balance
      @closing_balance_type = result.closing_balance_type
    end

    private

    def load_accounts
      @accounts = current_company.accounts.analytical.active.ordered
    end
  end
end
