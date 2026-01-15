# frozen_string_literal: true

module Accounting
  # Service for querying ledger entries and calculating balances
  #
  # This service encapsulates the logic for generating a ledger report (Razao)
  # for a specific account within a date range, including:
  # - Opening balance (saldo anterior)
  # - Period movements (debits and credits)
  # - Running balance for each entry
  # - Closing balance (saldo atual)
  #
  # Example usage:
  #   service = Accounting::LedgerQueryService.new(company: company, account: account)
  #   result = service.query(start_date: Date.current.beginning_of_month, end_date: Date.current)
  #
  #   result.opening_balance      # => 1000.00
  #   result.opening_balance_type # => "D"
  #   result.entries              # => [<LedgerEntry>, ...]
  #   result.total_debits         # => 500.00
  #   result.total_credits        # => 200.00
  #   result.closing_balance      # => 1300.00
  #   result.closing_balance_type # => "D"
  #
  class LedgerQueryService
    Result = Struct.new(
      :account,
      :start_date,
      :end_date,
      :opening_balance,
      :opening_balance_type,
      :entries,
      :total_debits,
      :total_credits,
      :closing_balance,
      :closing_balance_type,
      keyword_init: true
    )

    def initialize(company:, account:)
      @company = company
      @account = account
    end

    def query(start_date:, end_date:)
      @start_date = start_date
      @end_date = end_date

      calculate_opening_balance
      fetch_entries
      calculate_totals
      calculate_closing_balance

      Result.new(
        account: @account,
        start_date: @start_date,
        end_date: @end_date,
        opening_balance: @opening_balance,
        opening_balance_type: @opening_balance_type,
        entries: @entries,
        total_debits: @total_debits,
        total_credits: @total_credits,
        closing_balance: @closing_balance,
        closing_balance_type: @closing_balance_type
      )
    end

    # Calculate running balance for a specific entry
    # This is useful for displaying the ledger with running balances
    def running_balance_after(entry:, previous_balance:, previous_balance_type:)
      if @account.debit?
        # Debit-nature accounts: debits increase, credits decrease
        if previous_balance_type == "D"
          net = previous_balance + entry.debit_amount.to_d - entry.credit_amount.to_d
        else
          net = -previous_balance + entry.debit_amount.to_d - entry.credit_amount.to_d
        end
        balance = net.abs
        balance_type = net >= 0 ? "D" : "C"
      else
        # Credit-nature accounts: credits increase, debits decrease
        if previous_balance_type == "C"
          net = previous_balance + entry.credit_amount.to_d - entry.debit_amount.to_d
        else
          net = -previous_balance + entry.credit_amount.to_d - entry.debit_amount.to_d
        end
        balance = net.abs
        balance_type = net >= 0 ? "C" : "D"
      end

      { balance: balance, balance_type: balance_type }
    end

    private

    def calculate_opening_balance
      entries_before = @company.ledger_entries
                               .by_account(@account.id)
                               .where("entry_date < ?", @start_date)

      total_debits_before = entries_before.sum(:debit_amount)
      total_credits_before = entries_before.sum(:credit_amount)

      # Calculate opening balance based on account nature
      if @account.debit?
        # Debit-nature accounts: debits increase, credits decrease
        net = total_debits_before - total_credits_before
        @opening_balance = net.abs
        @opening_balance_type = net >= 0 ? "D" : "C"
      else
        # Credit-nature accounts: credits increase, debits decrease
        net = total_credits_before - total_debits_before
        @opening_balance = net.abs
        @opening_balance_type = net >= 0 ? "C" : "D"
      end
    end

    def fetch_entries
      @entries = @company.ledger_entries
                         .by_account(@account.id)
                         .by_date_range(@start_date, @end_date)
                         .ordered
                         .includes(:journal_entry)
    end

    def calculate_totals
      @total_debits = @entries.sum(&:debit_amount)
      @total_credits = @entries.sum(&:credit_amount)
    end

    def calculate_closing_balance
      if @account.debit?
        # Debit-nature accounts: opening + debits - credits
        if @opening_balance_type == "D"
          net = @opening_balance + @total_debits - @total_credits
        else
          net = -@opening_balance + @total_debits - @total_credits
        end
        @closing_balance = net.abs
        @closing_balance_type = net >= 0 ? "D" : "C"
      else
        # Credit-nature accounts: opening + credits - debits
        if @opening_balance_type == "C"
          net = @opening_balance + @total_credits - @total_debits
        else
          net = -@opening_balance + @total_credits - @total_debits
        end
        @closing_balance = net.abs
        @closing_balance_type = net >= 0 ? "C" : "D"
      end
    end
  end
end
