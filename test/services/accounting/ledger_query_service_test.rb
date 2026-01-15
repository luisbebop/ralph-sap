# frozen_string_literal: true

require "test_helper"

module Accounting
  class LedgerQueryServiceTest < ActiveSupport::TestCase
    setup do
      @company = companies(:default)
      @user = users(:default)
      @cash_account = accounts(:cash)
      @revenue_account = accounts(:revenue)

      # Reset account balances and delete existing ledger entries
      LedgerEntry.delete_all
      @cash_account.update!(current_balance: 0)
      @revenue_account.update!(current_balance: 0)
    end

    test "returns empty entries when no ledger entries exist" do
      service = LedgerQueryService.new(company: @company, account: @cash_account)
      result = service.query(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      assert_equal @cash_account, result.account
      assert_equal 0, result.entries.count
      assert_equal 0, result.opening_balance.to_d
      assert_equal "D", result.opening_balance_type
      assert_equal 0, result.total_debits.to_d
      assert_equal 0, result.total_credits.to_d
      assert_equal 0, result.closing_balance.to_d
      assert_equal "D", result.closing_balance_type
    end

    test "calculates correct balances for debit nature account" do
      # Create and post an entry: Debit Cash 1000, Credit Revenue 1000
      entry = create_and_post_entry(1000.00, Date.current)

      service = LedgerQueryService.new(company: @company, account: @cash_account)
      result = service.query(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      assert_equal 1, result.entries.count
      assert_equal 0, result.opening_balance.to_d
      assert_equal "D", result.opening_balance_type
      assert_equal 1000.00, result.total_debits.to_d
      assert_equal 0, result.total_credits.to_d
      assert_equal 1000.00, result.closing_balance.to_d
      assert_equal "D", result.closing_balance_type
    end

    test "calculates correct balances for credit nature account" do
      # Create and post an entry: Debit Cash 1000, Credit Revenue 1000
      entry = create_and_post_entry(1000.00, Date.current)

      service = LedgerQueryService.new(company: @company, account: @revenue_account)
      result = service.query(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      assert_equal 1, result.entries.count
      assert_equal 0, result.opening_balance.to_d
      assert_equal "C", result.opening_balance_type
      assert_equal 0, result.total_debits.to_d
      assert_equal 1000.00, result.total_credits.to_d
      assert_equal 1000.00, result.closing_balance.to_d
      assert_equal "C", result.closing_balance_type
    end

    test "calculates opening balance from entries before period" do
      # Create entry in the previous month
      previous_month = Date.current.beginning_of_month - 1.day
      create_and_post_entry(500.00, previous_month)

      # Create entry in the current month
      create_and_post_entry(300.00, Date.current)

      service = LedgerQueryService.new(company: @company, account: @cash_account)
      result = service.query(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      # Opening balance should be 500 from previous month entry
      assert_equal 500.00, result.opening_balance.to_d
      assert_equal "D", result.opening_balance_type

      # Current period should show only the 300 entry
      assert_equal 1, result.entries.count
      assert_equal 300.00, result.total_debits.to_d

      # Closing balance should be opening (500) + period debits (300)
      assert_equal 800.00, result.closing_balance.to_d
      assert_equal "D", result.closing_balance_type
    end

    test "filters entries by date range" do
      # Create entries on different days
      create_and_post_entry(100.00, Date.current - 5.days)
      create_and_post_entry(200.00, Date.current - 3.days)
      create_and_post_entry(300.00, Date.current)

      service = LedgerQueryService.new(company: @company, account: @cash_account)
      result = service.query(start_date: Date.current - 4.days, end_date: Date.current - 2.days)

      # Should only include the entry from 3 days ago
      assert_equal 1, result.entries.count
      assert_equal 200.00, result.total_debits.to_d

      # Opening balance should include entry from 5 days ago
      assert_equal 100.00, result.opening_balance.to_d
    end

    test "calculates running balance correctly with running_balance_after method" do
      entry = create_and_post_entry(1000.00, Date.current)

      service = LedgerQueryService.new(company: @company, account: @cash_account)
      result = service.query(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      ledger_entry = result.entries.first

      running = service.running_balance_after(
        entry: ledger_entry,
        previous_balance: 0,
        previous_balance_type: "D"
      )

      assert_equal 1000.00, running[:balance].to_d
      assert_equal "D", running[:balance_type]
    end

    test "handles multiple entries and cumulative balances" do
      # Create multiple entries
      create_and_post_entry(100.00, Date.current - 2.days)
      create_and_post_entry(200.00, Date.current - 1.day)
      create_and_post_entry(300.00, Date.current)

      service = LedgerQueryService.new(company: @company, account: @cash_account)
      result = service.query(start_date: Date.current - 2.days, end_date: Date.current)

      assert_equal 3, result.entries.count
      assert_equal 0, result.opening_balance.to_d
      assert_equal 600.00, result.total_debits.to_d
      assert_equal 600.00, result.closing_balance.to_d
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
  end
end
