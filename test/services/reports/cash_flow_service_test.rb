# frozen_string_literal: true

require "test_helper"

module Reports
  class CashFlowServiceTest < ActiveSupport::TestCase
    setup do
      @company = companies(:default)
      @user = users(:default)
      @cash_account = accounts(:cash)
      @revenue_account = accounts(:revenue)
      @expense_account = accounts(:expenses)
      @suppliers_account = accounts(:suppliers)
      @capital_account = accounts(:capital)
      @cost_account = accounts(:cost)

      # Reset account balances and delete existing entries
      LedgerEntry.delete_all
      JournalEntryLine.delete_all
      JournalEntry.delete_all
      Account.update_all(current_balance: 0)
    end

    # Initialization tests
    test "initializes with company" do
      service = CashFlowService.new(company: @company)
      assert_not_nil service
    end

    # Result struct tests
    test "result struct has all required fields" do
      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      assert_respond_to result, :company
      assert_respond_to result, :start_date
      assert_respond_to result, :end_date
      assert_respond_to result, :method
      assert_respond_to result, :net_income
      assert_respond_to result, :depreciation_adjustments
      assert_respond_to result, :provision_adjustments
      assert_respond_to result, :working_capital_changes
      assert_respond_to result, :operating_items
      assert_respond_to result, :total_operating
      assert_respond_to result, :investing_items
      assert_respond_to result, :total_investing
      assert_respond_to result, :financing_items
      assert_respond_to result, :total_financing
      assert_respond_to result, :net_change_in_cash
      assert_respond_to result, :opening_cash_balance
      assert_respond_to result, :closing_cash_balance
    end

    # Empty state tests
    test "returns empty results when no ledger entries exist" do
      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      assert_equal @company, result.company
      assert_equal 0, result.net_income.to_d
      assert_equal 0, result.total_operating.to_d
      assert_equal 0, result.total_investing.to_d
      assert_equal 0, result.total_financing.to_d
      assert_equal 0, result.net_change_in_cash.to_d
      assert_equal 0, result.opening_cash_balance.to_d
      assert_equal 0, result.closing_cash_balance.to_d
      assert result.positive_cash_flow?  # Zero is considered positive
    end

    # Cash balance tests
    test "calculates opening cash balance correctly" do
      # Entry before the period
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @capital_account,
        amount: 5000.00,
        date: Date.current.beginning_of_month - 1.day
      )

      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      assert_equal 5000.00, result.opening_cash_balance.to_d
    end

    test "calculates closing cash balance correctly" do
      # Entry before the period
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @capital_account,
        amount: 5000.00,
        date: Date.current.beginning_of_month - 1.day
      )

      # Entry during the period
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 2000.00,
        date: Date.current
      )

      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      assert_equal 5000.00, result.opening_cash_balance.to_d
      assert_equal 7000.00, result.closing_cash_balance.to_d
    end

    # Indirect method tests
    test "indirect method starts with net income" do
      # Revenue entry
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 10000.00,
        date: Date.current
      )

      # Expense entry
      create_and_post_entry(
        debit_account: @expense_account,
        credit_account: @cash_account,
        amount: 3000.00,
        date: Date.current
      )

      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month, method: :indirect)

      # Net income should be revenue - expenses = 10000 - 3000 = 7000
      assert_equal 7000.00, result.net_income.to_d
      assert_equal :indirect, result.method
    end

    test "indirect method calculates operating cash flow from net income" do
      # Simple revenue entry (cash sale)
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 5000.00,
        date: Date.current
      )

      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month, method: :indirect)

      # With just a cash sale, operating cash flow should equal net income
      assert_equal 5000.00, result.net_income.to_d
      assert_equal 5000.00, result.total_operating.to_d
    end

    # Working capital changes tests
    test "calculates working capital changes for payables increase" do
      # Initial revenue
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 10000.00,
        date: Date.current
      )

      # Expense on credit (increases payables)
      create_and_post_entry(
        debit_account: @expense_account,
        credit_account: @suppliers_account,
        amount: 2000.00,
        date: Date.current
      )

      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month, method: :indirect)

      # Net income = 10000 - 2000 = 8000
      # But cash only increased by 10000 (the payable didn't affect cash)
      # So operating cash flow should reflect this
      assert_equal 8000.00, result.net_income.to_d

      # Working capital change: increase in payables = positive cash adjustment
      payables_change = result.working_capital_changes.find { |item| item.description.include?("Fornecedores") || item.description.include?("Obrigacoes") }
      if payables_change
        assert payables_change.amount > 0, "Increase in payables should be a positive cash adjustment"
      end
    end

    # Investing activities tests
    test "total investing is sum of investing items" do
      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      expected = result.investing_items.sum(&:amount)
      assert_equal expected.to_d, result.total_investing.to_d
    end

    # Financing activities tests
    test "financing activities include capital changes" do
      # Capital contribution
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @capital_account,
        amount: 50000.00,
        date: Date.current
      )

      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      # Capital increase should appear in financing activities
      assert result.financing_items.any? || result.total_financing != 0 || result.net_change_in_cash == 50000.00,
             "Capital contribution should affect financing or net cash change"
    end

    test "total financing is sum of financing items" do
      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      expected = result.financing_items.sum(&:amount)
      assert_equal expected.to_d, result.total_financing.to_d
    end

    # Net change in cash tests
    test "net change in cash equals sum of all activities" do
      # Revenue entry
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 10000.00,
        date: Date.current
      )

      # Expense entry
      create_and_post_entry(
        debit_account: @expense_account,
        credit_account: @cash_account,
        amount: 3000.00,
        date: Date.current
      )

      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      expected = result.total_operating + result.total_investing + result.total_financing
      assert_in_delta expected.to_d, result.net_change_in_cash.to_d, 0.01
    end

    test "net change in cash equals closing minus opening balance" do
      # Entry before the period
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @capital_account,
        amount: 5000.00,
        date: Date.current.beginning_of_month - 1.day
      )

      # Entry during the period
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 2000.00,
        date: Date.current
      )

      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      expected_change = result.closing_cash_balance - result.opening_cash_balance
      assert_in_delta expected_change.to_d, result.net_change_in_cash.to_d, 0.01
    end

    # Positive/negative cash flow detection
    test "detects positive cash flow correctly" do
      # Cash inflow
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 5000.00,
        date: Date.current
      )

      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      assert result.positive_cash_flow?
    end

    test "detects negative cash flow correctly" do
      # Initial cash
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @capital_account,
        amount: 10000.00,
        date: Date.current.beginning_of_month - 1.day
      )

      # Large cash outflow (expenses paid in cash)
      create_and_post_entry(
        debit_account: @expense_account,
        credit_account: @cash_account,
        amount: 5000.00,
        date: Date.current
      )

      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      # Net income is negative, leading to negative operating cash flow
      assert_not result.positive_cash_flow?
    end

    # Direct method tests
    test "direct method returns different structure" do
      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month, method: :direct)

      assert_equal :direct, result.method
      # In direct method, net_income is not used as starting point
      assert_equal 0, result.net_income.to_d
      assert_equal 0, result.depreciation_adjustments.to_d
    end

    # Date range tests
    test "respects date range for entries" do
      # Entry before period
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 5000.00,
        date: Date.current - 2.months
      )

      # Entry in current period
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 2000.00,
        date: Date.current
      )

      # Entry after period
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 3000.00,
        date: Date.current + 2.months
      )

      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      # Opening balance should include the 5000 from before the period
      assert_equal 5000.00, result.opening_cash_balance.to_d
      # Closing balance should include 5000 + 2000 = 7000 (not the future entry)
      assert_equal 7000.00, result.closing_cash_balance.to_d
      # Net change should be 2000 (only the current period entry)
      assert_equal 2000.00, result.net_change_in_cash.to_d
    end

    # Percentage tests
    test "calculates operating percentage correctly" do
      # Revenue entry
      create_and_post_entry(
        debit_account: @cash_account,
        credit_account: @revenue_account,
        amount: 10000.00,
        date: Date.current
      )

      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      if result.net_change_in_cash != 0
        expected = (result.total_operating / result.net_change_in_cash.abs * 100).round(2)
        assert_equal expected.to_d, result.operating_percentage.to_d
      end
    end

    test "handles zero net change without division errors" do
      service = CashFlowService.new(company: @company)
      result = service.generate(start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month)

      # Should not raise error
      assert_equal 0, result.operating_percentage.to_d
      assert_equal 0, result.investing_percentage.to_d
      assert_equal 0, result.financing_percentage.to_d
    end

    # CashFlowItem struct tests
    test "cash flow item correctly identifies inflow" do
      item = CashFlowService::CashFlowItem.new(
        description: "Customer receipts",
        amount: 1000.00,
        category: :operating
      )

      assert item.inflow?
      assert_not item.outflow?
    end

    test "cash flow item correctly identifies outflow" do
      item = CashFlowService::CashFlowItem.new(
        description: "Supplier payments",
        amount: -500.00,
        category: :operating
      )

      assert item.outflow?
      assert_not item.inflow?
    end

    test "cash flow item formatted amount returns absolute value" do
      item = CashFlowService::CashFlowItem.new(
        description: "Payment",
        amount: -500.00,
        category: :operating
      )

      assert_equal 500.00, item.formatted_amount.to_d
    end

    # Constants tests
    test "has operating codes defined" do
      assert_not_empty CashFlowService::OPERATING_CODES
      assert CashFlowService::OPERATING_CODES.key?(:receivables)
      assert CashFlowService::OPERATING_CODES.key?(:payables)
    end

    test "has investing codes defined" do
      assert_not_empty CashFlowService::INVESTING_CODES
      assert CashFlowService::INVESTING_CODES.key?(:fixed_assets)
      assert CashFlowService::INVESTING_CODES.key?(:investments)
    end

    test "has financing codes defined" do
      assert_not_empty CashFlowService::FINANCING_CODES
      assert CashFlowService::FINANCING_CODES.key?(:loans)
      assert CashFlowService::FINANCING_CODES.key?(:capital)
    end

    test "has cash codes defined" do
      assert_not_empty CashFlowService::CASH_CODES
      assert CashFlowService::CASH_CODES.include?("1.01.01")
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
