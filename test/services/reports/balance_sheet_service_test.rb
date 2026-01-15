# frozen_string_literal: true

require "test_helper"

module Reports
  class BalanceSheetServiceTest < ActiveSupport::TestCase
    setup do
      @company = companies(:default)
      @user = users(:default)
      @cash_account = accounts(:cash)
      @suppliers_account = accounts(:suppliers)
      @capital_account = accounts(:capital)
      @revenue_account = accounts(:revenue)
      @expense_account = accounts(:expenses)

      # Reset account balances and delete existing ledger entries
      LedgerEntry.delete_all
      JournalEntryLine.delete_all
      JournalEntry.delete_all
      Account.update_all(current_balance: 0)
    end

    test "returns empty results when no ledger entries exist" do
      service = BalanceSheetService.new(company: @company)
      result = service.generate(reference_date: Date.current)

      assert_equal @company, result.company
      assert_equal Date.current, result.reference_date
      assert_equal 0, result.assets.size
      assert_equal 0, result.liabilities.size
      assert_equal 0, result.equity.size
      assert_equal 0, result.total_assets.to_d
      assert_equal 0, result.total_liabilities.to_d
      assert_equal 0, result.total_equity.to_d
      assert result.balanced?
    end

    test "calculates asset balances correctly" do
      # Debit Cash 1000, Credit Capital 1000 (capital contribution)
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @capital_account,
        amount: 1000.00,
        date: Date.current
      )

      service = BalanceSheetService.new(company: @company)
      result = service.generate(reference_date: Date.current)

      # Check total assets
      assert_equal 1000.00, result.total_assets.to_d

      # Check we have asset balance
      assert_equal 1, result.assets.size
      asset_balance = result.assets.first
      assert_equal @cash_account, asset_balance.account
      assert_equal 1000.00, asset_balance.balance.to_d
      assert asset_balance.debit?
    end

    test "calculates liability balances correctly" do
      # Debit Cash 500, Credit Suppliers 500 (receive goods on credit)
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @suppliers_account,
        amount: 500.00,
        date: Date.current
      )

      service = BalanceSheetService.new(company: @company)
      result = service.generate(reference_date: Date.current)

      # Check total liabilities
      assert_equal 500.00, result.total_liabilities.to_d

      # Check we have liability balance
      assert result.liabilities.any?
      liability_balance = result.liabilities.find { |b| b.account == @suppliers_account }
      assert_not_nil liability_balance
      assert_equal 500.00, liability_balance.balance.to_d
      assert liability_balance.credit?
    end

    test "calculates equity balances correctly" do
      # Debit Cash 2000, Credit Capital 2000 (capital contribution)
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @capital_account,
        amount: 2000.00,
        date: Date.current
      )

      service = BalanceSheetService.new(company: @company)
      result = service.generate(reference_date: Date.current)

      # Check total equity
      assert_equal 2000.00, result.total_equity.to_d

      # Check we have equity balance
      assert result.equity.any?
      equity_balance = result.equity.find { |b| b.account == @capital_account }
      assert_not_nil equity_balance
      assert_equal 2000.00, equity_balance.balance.to_d
      assert equity_balance.credit?
    end

    test "verifies fundamental equation: Assets = Liabilities + Equity" do
      # Capital contribution: Debit Cash 3000, Credit Capital 3000
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @capital_account,
        amount: 3000.00,
        date: Date.current
      )

      # Purchase on credit: Debit Cash 500 (asset increase), Credit Suppliers 500
      # Actually this should be inventory debit, but for simplicity:
      # Let's do: Debit some asset, Credit Suppliers
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @suppliers_account,
        amount: 500.00,
        date: Date.current
      )

      service = BalanceSheetService.new(company: @company)
      result = service.generate(reference_date: Date.current)

      # Assets = 3500 (Cash: 3000 + 500)
      # Liabilities = 500 (Suppliers)
      # Equity = 3000 (Capital)
      # Assets (3500) = Liabilities (500) + Equity (3000)
      assert_equal 3500.00, result.total_assets.to_d
      assert_equal 500.00, result.total_liabilities.to_d
      assert_equal 3000.00, result.total_equity.to_d
      assert result.balanced?
      assert_equal result.total_assets, result.liabilities_and_equity
    end

    test "does not include income statement accounts" do
      # Revenue entry: Debit Cash 1000, Credit Revenue 1000
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 1000.00,
        date: Date.current
      )

      service = BalanceSheetService.new(company: @company)
      result = service.generate(reference_date: Date.current)

      # Revenue should not appear in balance sheet
      # Only Cash (asset) should appear
      assert_equal 1, result.assets.size
      assert_equal 0, result.liabilities.size
      assert_equal 0, result.equity.size

      # Note: In a real system, revenue would flow to retained earnings
      # through period closing, but that's handled separately
    end

    test "respects reference date for balance calculation" do
      # Entry in past: Debit Cash 500, Credit Capital 500
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @capital_account,
        amount: 500.00,
        date: Date.current - 10.days
      )

      # Entry in future: Debit Cash 1000, Credit Capital 1000
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @capital_account,
        amount: 1000.00,
        date: Date.current + 10.days
      )

      # Query for 5 days ago - should only see first entry
      service = BalanceSheetService.new(company: @company)
      result = service.generate(reference_date: Date.current - 5.days)

      assert_equal 500.00, result.total_assets.to_d
      assert_equal 500.00, result.total_equity.to_d
      assert result.balanced?
    end

    test "handles contra entries correctly" do
      # Initial capital: Debit Cash 2000, Credit Capital 2000
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @capital_account,
        amount: 2000.00,
        date: Date.current - 1.day
      )

      # Cash withdrawal: Debit Capital 500, Credit Cash 500
      create_and_post_entry(
        debit_account: @capital_account,
        credit_account: @cash_account,
        amount: 500.00,
        date: Date.current
      )

      service = BalanceSheetService.new(company: @company)
      result = service.generate(reference_date: Date.current)

      # Cash should be 2000 - 500 = 1500
      assert_equal 1500.00, result.total_assets.to_d
      # Capital should be 2000 - 500 = 1500
      assert_equal 1500.00, result.total_equity.to_d
      assert result.balanced?
    end

    test "balanced? returns false when equation does not hold" do
      # This should not happen with proper double-entry, but test the method
      result = BalanceSheetService::Result.new(
        company: @company,
        reference_date: Date.current,
        assets: [],
        liabilities: [],
        equity: [],
        total_current_assets: BigDecimal("1000"),
        total_non_current_assets: BigDecimal("0"),
        total_assets: BigDecimal("1000"),
        total_current_liabilities: BigDecimal("200"),
        total_non_current_liabilities: BigDecimal("0"),
        total_liabilities: BigDecimal("200"),
        total_equity: BigDecimal("500") # 200 + 500 != 1000
      )

      assert_not result.balanced?
    end

    test "liabilities_and_equity returns sum of liabilities and equity" do
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @capital_account,
        amount: 1000.00,
        date: Date.current
      )

      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @suppliers_account,
        amount: 500.00,
        date: Date.current
      )

      service = BalanceSheetService.new(company: @company)
      result = service.generate(reference_date: Date.current)

      assert_equal 1500.00, result.liabilities_and_equity.to_d
      assert_equal result.total_liabilities + result.total_equity, result.liabilities_and_equity
    end

    private

    def create_and_post_entry(debit_account:, credit_account:, amount:, date:)
      journal_entry = @company.journal_entries.create!(
        user: @user,
        entry_date: date,
        description: "Test entry"
      )
      journal_entry.lines.create!(
        account: debit_account,
        line_number: 1,
        debit_amount: amount,
        credit_amount: 0
      )
      journal_entry.lines.create!(
        account: credit_account,
        line_number: 2,
        debit_amount: 0,
        credit_amount: amount
      )
      journal_entry.post!(@user)
      journal_entry
    end
  end
end
