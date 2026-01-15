# frozen_string_literal: true

require "test_helper"

class BankAccountTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
    Current.company = @company
  end

  # Validations
  test "requires bank_code" do
    account = BankAccount.new(bank_name: "Test", agency: "1234", account_number: "12345", name: "Test")
    assert_not account.valid?
    assert_includes account.errors[:bank_code], "can't be blank"
  end

  test "requires bank_name" do
    account = BankAccount.new(bank_code: "001", agency: "1234", account_number: "12345", name: "Test")
    assert_not account.valid?
    assert_includes account.errors[:bank_name], "can't be blank"
  end

  test "requires agency" do
    account = BankAccount.new(bank_code: "001", bank_name: "Test", account_number: "12345", name: "Test")
    assert_not account.valid?
    assert_includes account.errors[:agency], "can't be blank"
  end

  test "requires account_number" do
    account = BankAccount.new(bank_code: "001", bank_name: "Test", agency: "1234", name: "Test")
    assert_not account.valid?
    assert_includes account.errors[:account_number], "can't be blank"
  end

  test "requires name" do
    account = BankAccount.new(bank_code: "001", bank_name: "Test", agency: "1234", account_number: "12345")
    assert_not account.valid?
    assert_includes account.errors[:name], "can't be blank"
  end

  test "validates unique account within company, bank and agency" do
    existing = bank_accounts(:main_account)
    account = BankAccount.new(
      company: @company,
      bank_code: existing.bank_code,
      bank_name: existing.bank_name,
      agency: existing.agency,
      account_number: existing.account_number,
      name: "Duplicate"
    )
    assert_not account.valid?
    assert_includes account.errors[:account_number], "ja cadastrada para este banco e agencia"
  end

  test "allows same account number in different bank" do
    existing = bank_accounts(:main_account)
    account = BankAccount.new(
      company: @company,
      bank_code: "999",
      bank_name: "Outro Banco",
      agency: existing.agency,
      account_number: existing.account_number,
      name: "Different Bank"
    )
    assert account.valid?
  end

  test "validates pix_key_type inclusion" do
    account = bank_accounts(:main_account)
    account.pix_key_type = "invalid"
    assert_not account.valid?
    assert_includes account.errors[:pix_key_type], "is not included in the list"
  end

  # Account type enum
  test "account_type enum works" do
    account = bank_accounts(:main_account)
    assert account.corrente?

    savings = bank_accounts(:savings_account)
    assert savings.poupanca?
  end

  # Scopes
  test "active scope returns only active accounts" do
    active_count = BankAccount.active.count
    assert active_count >= 3 # main, secondary, savings
    BankAccount.active.each do |account|
      assert account.active?
    end
  end

  test "inactive scope returns only inactive accounts" do
    BankAccount.inactive.each do |account|
      assert_not account.active?
    end
  end

  test "main scope returns main account" do
    main = BankAccount.main.first
    assert main.main_account?
  end

  test "by_bank scope filters by bank code" do
    bb_accounts = BankAccount.by_bank("001")
    bb_accounts.each do |account|
      assert_equal "001", account.bank_code
    end
  end

  # Helper methods
  test "full_account_number formats correctly" do
    account = bank_accounts(:main_account)
    expected = "Ag: 1234-5 CC: 12345678-9"
    assert_equal expected, account.full_account_number
  end

  test "full_account_number without digits" do
    account = bank_accounts(:inactive_account)
    expected = "Ag: 9999 CC: 11111111"
    assert_equal expected, account.full_account_number
  end

  test "bank_info returns code and name" do
    account = bank_accounts(:main_account)
    assert_equal "001 - Banco do Brasil S.A.", account.bank_info
  end

  test "display_name includes account details" do
    account = bank_accounts(:main_account)
    assert_includes account.display_name, account.name
    assert_includes account.display_name, account.bank_code
    assert_includes account.display_name, account.account_number
  end

  test "account_type_label returns Portuguese label" do
    assert_equal "Conta Corrente", bank_accounts(:main_account).account_type_label
    assert_equal "Poupanca", bank_accounts(:savings_account).account_type_label
  end

  test "pix_key_type_label returns label" do
    account = bank_accounts(:main_account)
    assert_equal "CNPJ", account.pix_key_type_label
  end

  test "formatted_current_balance returns currency format" do
    account = bank_accounts(:main_account)
    assert_includes account.formatted_current_balance, "R$"
    assert_includes account.formatted_current_balance, "15.000,00"
  end

  test "positive_balance? returns true for positive balance" do
    assert bank_accounts(:main_account).positive_balance?
  end

  test "negative_balance? returns true for negative balance" do
    account = bank_accounts(:secondary_account)
    account.current_balance = -100
    assert account.negative_balance?
  end

  test "can_be_deleted? returns true when no transactions" do
    account = bank_accounts(:inactive_account)
    assert account.can_be_deleted?
  end

  test "can_be_deleted? returns false when has transactions" do
    account = bank_accounts(:main_account)
    assert_not account.can_be_deleted?
  end

  test "status_label returns Portuguese status" do
    assert_equal "Ativa", bank_accounts(:main_account).status_label
    assert_equal "Inativa", bank_accounts(:inactive_account).status_label
  end

  test "pix_info returns formatted PIX info" do
    account = bank_accounts(:main_account)
    assert_equal "CNPJ: 12345678000195", account.pix_info
  end

  test "pix_info returns nil when no pix_key" do
    account = bank_accounts(:secondary_account)
    assert_nil account.pix_info
  end

  # Main account logic
  test "setting main_account clears other main accounts" do
    main = bank_accounts(:main_account)
    secondary = bank_accounts(:secondary_account)

    assert main.main_account?
    assert_not secondary.main_account?

    secondary.update!(main_account: true)

    main.reload
    secondary.reload

    assert_not main.main_account?
    assert secondary.main_account?
  end
end
