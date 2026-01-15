# frozen_string_literal: true

require "test_helper"

module Accounting
  class LedgerPostingServiceTest < ActiveSupport::TestCase
    setup do
      @company = companies(:default)
      @user = users(:default)
      @cash_account = accounts(:cash)
      @revenue_account = accounts(:revenue)

      # Reset account balances
      @cash_account.update!(current_balance: 0)
      @revenue_account.update!(current_balance: 0)
    end

    test "creates ledger entries when journal entry is posted" do
      journal_entry = create_balanced_entry(1000.00)

      # Post the entry
      assert journal_entry.post!(@user), "Failed to post: #{journal_entry.errors.full_messages.join(', ')}"

      # Verify ledger entries were created
      assert_equal 2, journal_entry.ledger_entries.count
      assert_equal 2, LedgerEntry.where(journal_entry: journal_entry).count
    end

    test "calculates correct running balance for debit nature account" do
      # Cash (debit nature): D increases, C decreases
      journal_entry = create_balanced_entry(1000.00)
      journal_entry.post!(@user)

      ledger_entry = LedgerEntry.find_by(account: @cash_account, journal_entry: journal_entry)
      assert_equal 0, ledger_entry.balance_before.to_d
      assert_equal 1000.00, ledger_entry.balance_after.to_d
      assert_equal "D", ledger_entry.balance_type
    end

    test "calculates correct running balance for credit nature account" do
      # Revenue (credit nature): C increases, D decreases
      journal_entry = create_balanced_entry(1000.00)
      journal_entry.post!(@user)

      ledger_entry = LedgerEntry.find_by(account: @revenue_account, journal_entry: journal_entry)
      assert_equal 0, ledger_entry.balance_before.to_d
      assert_equal 1000.00, ledger_entry.balance_after.to_d
      assert_equal "C", ledger_entry.balance_type
    end

    test "updates account current_balance after posting" do
      journal_entry = create_balanced_entry(1000.00)
      journal_entry.post!(@user)

      @cash_account.reload
      @revenue_account.reload

      assert_equal 1000.00, @cash_account.current_balance.to_d
      assert_equal 1000.00, @revenue_account.current_balance.to_d
    end

    test "calculates cumulative running balance across multiple entries" do
      # First entry: Debit Cash 1000, Credit Revenue 1000
      entry1 = create_balanced_entry(1000.00)
      entry1.post!(@user)

      # Second entry: Debit Cash 500, Credit Revenue 500
      entry2 = create_balanced_entry(500.00)
      entry2.post!(@user)

      @cash_account.reload
      @revenue_account.reload

      assert_equal 1500.00, @cash_account.current_balance.to_d
      assert_equal 1500.00, @revenue_account.current_balance.to_d

      # Check running balance in ledger entries
      ledger_entry2 = LedgerEntry.find_by(account: @cash_account, journal_entry: entry2)
      assert_equal 1000.00, ledger_entry2.balance_before.to_d
      assert_equal 1500.00, ledger_entry2.balance_after.to_d
    end

    test "reversal entry creates correct ledger entries" do
      # Create and post original entry
      original_entry = create_balanced_entry(1000.00)
      original_entry.post!(@user)

      @cash_account.reload
      @revenue_account.reload
      assert_equal 1000.00, @cash_account.current_balance.to_d

      # Reverse the entry
      reversal_entry = original_entry.reverse!(@user)
      assert reversal_entry.present?, "Reversal should be created"

      @cash_account.reload
      @revenue_account.reload

      # After reversal, balances should be zero
      assert_equal 0, @cash_account.current_balance.to_d
      assert_equal 0, @revenue_account.current_balance.to_d

      # Reversal should have ledger entries
      assert_equal 2, reversal_entry.ledger_entries.count
    end

    test "fails when trying to post ledger for unposted journal entry" do
      journal_entry = @company.journal_entries.create!(
        user: @user,
        entry_date: Date.current,
        description: "Test entry"
      )
      journal_entry.lines.create!(account: @cash_account, line_number: 1, debit_amount: 1000.00)
      journal_entry.lines.create!(account: @revenue_account, line_number: 2, credit_amount: 1000.00)

      # Entry is still draft
      service = LedgerPostingService.new(journal_entry)
      result = service.call

      assert_not result.success?
      assert result.errors.any? { |e| e.include?("não está contabilizado") }
    end

    test "fails when journal entry already has ledger entries" do
      journal_entry = create_balanced_entry(1000.00)
      journal_entry.post!(@user)

      # Try to post ledger again
      service = LedgerPostingService.new(journal_entry)
      result = service.call

      assert_not result.success?
      assert result.errors.any? { |e| e.include?("já possui registros") }
    end

    private

    def create_balanced_entry(amount)
      journal_entry = @company.journal_entries.create!(
        user: @user,
        entry_date: Date.current,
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
      journal_entry
    end
  end
end
