# frozen_string_literal: true

require "test_helper"

module Accounting
  class JournalEntryValidatorTest < ActiveSupport::TestCase
    setup do
      @company = companies(:default)
      @user = users(:default)
      @cash_account = accounts(:cash)
      @revenue_account = accounts(:revenue)

      @journal_entry = @company.journal_entries.create!(
        user: @user,
        entry_date: Date.current,
        description: "Test entry"
      )
    end

    # Test: Balanced entry should be valid
    test "valid when debits equal credits" do
      @journal_entry.lines.create!(
        account: @cash_account,
        line_number: 1,
        debit_amount: 1000.00,
        credit_amount: 0
      )
      @journal_entry.lines.create!(
        account: @revenue_account,
        line_number: 2,
        debit_amount: 0,
        credit_amount: 1000.00
      )

      validator = JournalEntryValidator.new(@journal_entry)
      assert validator.valid_for_posting?, "Expected entry to be valid: #{validator.errors.join(', ')}"
    end

    # Test: Unbalanced entry should be invalid
    test "invalid when debits do not equal credits" do
      @journal_entry.lines.create!(
        account: @cash_account,
        line_number: 1,
        debit_amount: 1000.00,
        credit_amount: 0
      )
      @journal_entry.lines.create!(
        account: @revenue_account,
        line_number: 2,
        debit_amount: 0,
        credit_amount: 500.00
      )

      validator = JournalEntryValidator.new(@journal_entry)
      assert_not validator.valid_for_posting?
      assert_includes validator.errors.first, "não está equilibrado"
    end

    # Test: Entry with less than 2 lines should be invalid
    test "invalid with only one line" do
      @journal_entry.lines.create!(
        account: @cash_account,
        line_number: 1,
        debit_amount: 1000.00,
        credit_amount: 0
      )

      validator = JournalEntryValidator.new(@journal_entry)
      assert_not validator.valid_for_posting?
      assert_includes validator.errors.first, "no mínimo 2 partidas"
    end

    # Test: Line with both debit and credit should be invalid
    test "invalid when line has both debit and credit" do
      @journal_entry.lines.create!(
        account: @cash_account,
        line_number: 1,
        debit_amount: 1000.00,
        credit_amount: 500.00
      )
      @journal_entry.lines.create!(
        account: @revenue_account,
        line_number: 2,
        debit_amount: 0,
        credit_amount: 500.00
      )

      validator = JournalEntryValidator.new(@journal_entry)
      assert_not validator.valid_for_posting?
      assert validator.errors.any? { |e| e.include?("débito e crédito simultaneamente") }
    end

    # Test: Already posted entry should not be valid for posting
    test "invalid when entry is already posted" do
      @journal_entry.lines.create!(
        account: @cash_account,
        line_number: 1,
        debit_amount: 1000.00,
        credit_amount: 0
      )
      @journal_entry.lines.create!(
        account: @revenue_account,
        line_number: 2,
        debit_amount: 0,
        credit_amount: 1000.00
      )

      @journal_entry.update!(status: :posted, entry_number: 1)

      validator = JournalEntryValidator.new(@journal_entry)
      assert_not validator.valid_for_posting?
      assert validator.errors.any? { |e| e.include?("rascunho") }
    end
  end
end
