# frozen_string_literal: true

require "test_helper"

module Accounting
  class TrialBalanceServiceTest < ActiveSupport::TestCase
    setup do
      @company = companies(:default)
      @user = users(:default)
      @cash_account = accounts(:cash)
      @revenue_account = accounts(:revenue)
      @expense_account = accounts(:expenses)

      # Reset account balances and delete existing ledger entries
      LedgerEntry.delete_all
      JournalEntryLine.delete_all
      JournalEntry.delete_all
      @cash_account.update!(current_balance: 0)
      @revenue_account.update!(current_balance: 0)
      @expense_account.update!(current_balance: 0)
    end

    test "returns empty accounts when no ledger entries exist" do
      service = TrialBalanceService.new(company: @company)
      result = service.generate(
        start_date: Date.current.beginning_of_month,
        end_date: Date.current.end_of_month,
        include_zero_balances: false
      )

      assert_equal @company, result.company
      assert_equal 0, result.accounts.size
      assert_equal 0, result.total_debit_opening.to_d
      assert_equal 0, result.total_credit_opening.to_d
      assert_equal 0, result.total_debits.to_d
      assert_equal 0, result.total_credits.to_d
      assert_equal 0, result.total_debit_closing.to_d
      assert_equal 0, result.total_credit_closing.to_d
      assert result.balanced?
    end

    test "includes accounts with zero balances when flag is set" do
      service = TrialBalanceService.new(company: @company)
      result = service.generate(
        start_date: Date.current.beginning_of_month,
        end_date: Date.current.end_of_month,
        include_zero_balances: true
      )

      # Should include all analytical active accounts
      assert result.accounts.size >= 3 # At least our test fixtures
      assert result.balanced?
    end

    test "calculates correct balances for single journal entry" do
      # Create and post an entry: Debit Cash 1000, Credit Revenue 1000
      create_and_post_entry(1000.00, Date.current)

      service = TrialBalanceService.new(company: @company)
      result = service.generate(
        start_date: Date.current.beginning_of_month,
        end_date: Date.current.end_of_month
      )

      # Should have 2 accounts with balances
      assert_equal 2, result.accounts.size

      # Find cash account balance
      cash_balance = result.accounts.find { |b| b.account == @cash_account }
      assert_not_nil cash_balance
      assert_equal 0, cash_balance.opening_debit.to_d
      assert_equal 0, cash_balance.opening_credit.to_d
      assert_equal 1000.00, cash_balance.period_debits.to_d
      assert_equal 0, cash_balance.period_credits.to_d
      assert_equal 1000.00, cash_balance.closing_debit.to_d
      assert_equal 0, cash_balance.closing_credit.to_d

      # Find revenue account balance
      revenue_balance = result.accounts.find { |b| b.account == @revenue_account }
      assert_not_nil revenue_balance
      assert_equal 0, revenue_balance.opening_debit.to_d
      assert_equal 0, revenue_balance.opening_credit.to_d
      assert_equal 0, revenue_balance.period_debits.to_d
      assert_equal 1000.00, revenue_balance.period_credits.to_d
      assert_equal 0, revenue_balance.closing_debit.to_d
      assert_equal 1000.00, revenue_balance.closing_credit.to_d

      # Totals should balance
      assert result.balanced?
      assert_equal 1000.00, result.total_debits.to_d
      assert_equal 1000.00, result.total_credits.to_d
      assert_equal 1000.00, result.total_debit_closing.to_d
      assert_equal 1000.00, result.total_credit_closing.to_d
    end

    test "calculates opening balances from entries before period" do
      # Create entry in the previous month
      previous_month = Date.current.beginning_of_month - 1.day
      create_and_post_entry(500.00, previous_month)

      # Create entry in the current month
      create_and_post_entry(300.00, Date.current)

      service = TrialBalanceService.new(company: @company)
      result = service.generate(
        start_date: Date.current.beginning_of_month,
        end_date: Date.current.end_of_month
      )

      cash_balance = result.accounts.find { |b| b.account == @cash_account }
      assert_not_nil cash_balance

      # Opening balance should be 500 from previous month entry
      assert_equal 500.00, cash_balance.opening_debit.to_d
      assert_equal 0, cash_balance.opening_credit.to_d

      # Period movement should be 300
      assert_equal 300.00, cash_balance.period_debits.to_d

      # Closing balance should be 800
      assert_equal 800.00, cash_balance.closing_debit.to_d

      assert result.balanced?
    end

    test "filters by account type" do
      # Create multiple entries affecting different account types
      create_and_post_entry(1000.00, Date.current)

      service = TrialBalanceService.new(company: @company)

      # Filter to assets only
      result = service.generate(
        start_date: Date.current.beginning_of_month,
        end_date: Date.current.end_of_month,
        account_type: :asset
      )

      assert_equal 1, result.accounts.size
      assert result.accounts.all? { |b| b.account.asset? }

      # Filter to revenue only
      result = service.generate(
        start_date: Date.current.beginning_of_month,
        end_date: Date.current.end_of_month,
        account_type: :revenue
      )

      assert_equal 1, result.accounts.size
      assert result.accounts.all? { |b| b.account.revenue? }
    end

    test "handles multiple journal entries" do
      # Create multiple entries
      create_and_post_entry(100.00, Date.current - 2.days)
      create_and_post_entry(200.00, Date.current - 1.day)
      create_and_post_entry(300.00, Date.current)

      service = TrialBalanceService.new(company: @company)
      result = service.generate(
        start_date: Date.current - 2.days,
        end_date: Date.current
      )

      # Total debits and credits should each be 600
      assert_equal 600.00, result.total_debits.to_d
      assert_equal 600.00, result.total_credits.to_d
      assert_equal 600.00, result.total_debit_closing.to_d
      assert_equal 600.00, result.total_credit_closing.to_d
      assert result.balanced?
    end

    test "handles contra entries correctly" do
      # Create initial entry: Debit Cash 1000, Credit Revenue 1000
      create_and_post_entry(1000.00, Date.current - 1.day)

      # Create contra entry: Debit Revenue 200, Credit Cash 200 (return/reversal)
      create_contra_entry(200.00, Date.current)

      service = TrialBalanceService.new(company: @company)
      result = service.generate(
        start_date: Date.current.beginning_of_month,
        end_date: Date.current.end_of_month
      )

      cash_balance = result.accounts.find { |b| b.account == @cash_account }
      assert_not_nil cash_balance

      # Cash should have: Debit 1000, Credit 200, Net Debit 800
      assert_equal 1000.00, cash_balance.period_debits.to_d
      assert_equal 200.00, cash_balance.period_credits.to_d
      assert_equal 800.00, cash_balance.closing_debit.to_d

      revenue_balance = result.accounts.find { |b| b.account == @revenue_account }
      assert_not_nil revenue_balance

      # Revenue should have: Debit 200, Credit 1000, Net Credit 800
      assert_equal 200.00, revenue_balance.period_debits.to_d
      assert_equal 1000.00, revenue_balance.period_credits.to_d
      assert_equal 800.00, revenue_balance.closing_credit.to_d

      assert result.balanced?
    end

    test "AccountBalance has_movement returns correct value" do
      create_and_post_entry(1000.00, Date.current)

      service = TrialBalanceService.new(company: @company)
      result = service.generate(
        start_date: Date.current.beginning_of_month,
        end_date: Date.current.end_of_month
      )

      cash_balance = result.accounts.find { |b| b.account == @cash_account }
      assert cash_balance.has_movement?
      assert cash_balance.has_balance?
    end

    test "result total_movement returns sum of debits and credits" do
      create_and_post_entry(1000.00, Date.current)

      service = TrialBalanceService.new(company: @company)
      result = service.generate(
        start_date: Date.current.beginning_of_month,
        end_date: Date.current.end_of_month
      )

      assert_equal 2000.00, result.total_movement.to_d # 1000 debits + 1000 credits
    end

    private

    def create_and_post_entry(amount, date)
      journal_entry = @company.journal_entries.create!(
        user: @user,
        entry_date: date,
        description: "Test entry"
      )
      journal_entry.lines.create!(
        account: @cash_account,
        line_number: 1,
        debit_amount: amount,
        credit_amount: 0
      )
      journal_entry.lines.create!(
        account: @revenue_account,
        line_number: 2,
        debit_amount: 0,
        credit_amount: amount
      )
      journal_entry.post!(@user)
      journal_entry
    end

    def create_contra_entry(amount, date)
      journal_entry = @company.journal_entries.create!(
        user: @user,
        entry_date: date,
        description: "Contra entry"
      )
      journal_entry.lines.create!(
        account: @revenue_account,
        line_number: 1,
        debit_amount: amount,
        credit_amount: 0
      )
      journal_entry.lines.create!(
        account: @cash_account,
        line_number: 2,
        debit_amount: 0,
        credit_amount: amount
      )
      journal_entry.post!(@user)
      journal_entry
    end
  end
end
