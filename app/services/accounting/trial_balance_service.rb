# frozen_string_literal: true

module Accounting
  # Service for generating trial balance (Balancete de Verificacao)
  #
  # The trial balance is a fundamental accounting report that lists all accounts
  # with their debit and credit balances for a given period. It verifies that
  # total debits equal total credits (double-entry principle).
  #
  # Brazilian format includes:
  # - Saldo Anterior (opening balance)
  # - Movimento (period debits/credits)
  # - Saldo Atual (closing balance)
  #
  # Example usage:
  #   service = Accounting::TrialBalanceService.new(company: company)
  #   result = service.generate(
  #     start_date: Date.current.beginning_of_month,
  #     end_date: Date.current.end_of_month,
  #     include_zero_balances: false
  #   )
  #
  #   result.accounts           # => Array of AccountBalance structs
  #   result.total_debit_opening  # => BigDecimal
  #   result.total_credit_opening # => BigDecimal
  #   result.total_debits         # => BigDecimal
  #   result.total_credits        # => BigDecimal
  #   result.total_debit_closing  # => BigDecimal
  #   result.total_credit_closing # => BigDecimal
  #   result.balanced?            # => true if totals match
  #
  class TrialBalanceService
    # Result struct for trial balance
    Result = Struct.new(
      :company,
      :start_date,
      :end_date,
      :accounts,
      :total_debit_opening,
      :total_credit_opening,
      :total_debits,
      :total_credits,
      :total_debit_closing,
      :total_credit_closing,
      keyword_init: true
    ) do
      def balanced?
        # Verify totals: debit opening - credit opening + debits - credits = debit closing - credit closing
        opening_net = total_debit_opening - total_credit_opening
        movement_net = total_debits - total_credits
        closing_net = total_debit_closing - total_credit_closing
        (opening_net + movement_net - closing_net).abs < 0.01
      end

      def total_movement
        total_debits + total_credits
      end
    end

    # Account balance data for trial balance report
    AccountBalance = Struct.new(
      :account,
      :opening_debit,
      :opening_credit,
      :period_debits,
      :period_credits,
      :closing_debit,
      :closing_credit,
      keyword_init: true
    ) do
      def has_movement?
        period_debits > 0 || period_credits > 0
      end

      def has_balance?
        opening_debit > 0 || opening_credit > 0 ||
          closing_debit > 0 || closing_credit > 0
      end
    end

    def initialize(company:)
      @company = company
    end

    def generate(start_date:, end_date:, include_zero_balances: false, account_type: nil)
      @start_date = start_date
      @end_date = end_date
      @include_zero_balances = include_zero_balances
      @account_type = account_type

      calculate_balances
      filter_accounts unless @include_zero_balances
      calculate_totals

      Result.new(
        company: @company,
        start_date: @start_date,
        end_date: @end_date,
        accounts: @account_balances,
        total_debit_opening: @total_debit_opening,
        total_credit_opening: @total_credit_opening,
        total_debits: @total_debits,
        total_credits: @total_credits,
        total_debit_closing: @total_debit_closing,
        total_credit_closing: @total_credit_closing
      )
    end

    private

    def calculate_balances
      @account_balances = []

      accounts = @company.accounts.analytical.active.ordered
      accounts = accounts.where(account_type: @account_type) if @account_type.present?

      accounts.find_each do |account|
        balance = calculate_account_balance(account)
        @account_balances << balance
      end
    end

    def calculate_account_balance(account)
      # Get ledger entries for this account
      entries_before = @company.ledger_entries
                               .by_account(account.id)
                               .where("entry_date < ?", @start_date)

      entries_period = @company.ledger_entries
                               .by_account(account.id)
                               .by_date_range(@start_date, @end_date)

      # Calculate sums
      debits_before = entries_before.sum(:debit_amount)
      credits_before = entries_before.sum(:credit_amount)
      period_debits = entries_period.sum(:debit_amount)
      period_credits = entries_period.sum(:credit_amount)

      # Calculate opening balance based on account nature
      opening_balance = calculate_balance(
        account: account,
        total_debits: debits_before,
        total_credits: credits_before
      )

      # Calculate closing balance
      closing_balance = calculate_balance(
        account: account,
        total_debits: debits_before + period_debits,
        total_credits: credits_before + period_credits
      )

      AccountBalance.new(
        account: account,
        opening_debit: opening_balance[:debit],
        opening_credit: opening_balance[:credit],
        period_debits: period_debits,
        period_credits: period_credits,
        closing_debit: closing_balance[:debit],
        closing_credit: closing_balance[:credit]
      )
    end

    def calculate_balance(account:, total_debits:, total_credits:)
      if account.debit?
        # Debit-nature accounts: debits increase, credits decrease
        net = total_debits - total_credits
        if net >= 0
          { debit: net, credit: BigDecimal("0") }
        else
          { debit: BigDecimal("0"), credit: net.abs }
        end
      else
        # Credit-nature accounts: credits increase, debits decrease
        net = total_credits - total_debits
        if net >= 0
          { debit: BigDecimal("0"), credit: net }
        else
          { debit: net.abs, credit: BigDecimal("0") }
        end
      end
    end

    def filter_accounts
      @account_balances = @account_balances.select do |balance|
        balance.has_movement? || balance.has_balance?
      end
    end

    def calculate_totals
      @total_debit_opening = @account_balances.sum(&:opening_debit)
      @total_credit_opening = @account_balances.sum(&:opening_credit)
      @total_debits = @account_balances.sum(&:period_debits)
      @total_credits = @account_balances.sum(&:period_credits)
      @total_debit_closing = @account_balances.sum(&:closing_debit)
      @total_credit_closing = @account_balances.sum(&:closing_credit)
    end
  end
end
