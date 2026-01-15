# frozen_string_literal: true

require "test_helper"

module Accounting
  class JournalEntryCreatorTest < ActiveSupport::TestCase
    setup do
      @company = companies(:default)
      @user = users(:default)
      @cash_account = accounts(:cash)
      @revenue_account = accounts(:revenue)
    end

    # Test: Create balanced entry successfully
    test "creates entry when debits equal credits" do
      params = {
        entry_date: Date.current,
        description: "Sale transaction",
        lines_attributes: [
          { account_id: @cash_account.id, debit_amount: 1000.00, credit_amount: 0 },
          { account_id: @revenue_account.id, debit_amount: 0, credit_amount: 1000.00 }
        ]
      }

      result = JournalEntryCreator.new(@company, @user, params).call

      assert result.success?, "Expected success: #{result.errors.join(', ')}"
      assert result.journal_entry.persisted?
      assert_equal 2, result.journal_entry.lines.count
      assert_equal 1000.00, result.journal_entry.total_debit
      assert_equal 1000.00, result.journal_entry.total_credit
    end

    # Test: Fail when debits don't equal credits
    test "fails when debits do not equal credits" do
      params = {
        entry_date: Date.current,
        description: "Unbalanced entry",
        lines_attributes: [
          { account_id: @cash_account.id, debit_amount: 1000.00, credit_amount: 0 },
          { account_id: @revenue_account.id, debit_amount: 0, credit_amount: 800.00 }
        ]
      }

      result = JournalEntryCreator.new(@company, @user, params).call

      assert_not result.success?
      assert result.errors.any? { |e| e.include?("não está equilibrado") }
    end

    # Test: Fail with less than 2 lines
    test "fails with less than 2 lines" do
      params = {
        entry_date: Date.current,
        description: "Single line entry",
        lines_attributes: [
          { account_id: @cash_account.id, debit_amount: 1000.00, credit_amount: 0 }
        ]
      }

      result = JournalEntryCreator.new(@company, @user, params).call

      assert_not result.success?
      assert result.errors.any? { |e| e.include?("no mínimo 2 partidas") }
    end

    # Test: Complex entry with multiple lines
    test "creates complex entry with multiple lines" do
      expense_account = accounts(:expenses)

      params = {
        entry_date: Date.current,
        description: "Multiple debits and credits",
        lines_attributes: [
          { account_id: @cash_account.id, debit_amount: 500.00, credit_amount: 0 },
          { account_id: expense_account.id, debit_amount: 500.00, credit_amount: 0 },
          { account_id: @revenue_account.id, debit_amount: 0, credit_amount: 1000.00 }
        ]
      }

      result = JournalEntryCreator.new(@company, @user, params).call

      assert result.success?, "Expected success: #{result.errors.join(', ')}"
      assert_equal 3, result.journal_entry.lines.count
      assert_equal 1000.00, result.journal_entry.total_debit
      assert_equal 1000.00, result.journal_entry.total_credit
    end
  end
end
