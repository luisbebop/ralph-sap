# frozen_string_literal: true

module Accounting
  # Service class for posting journal entries to the general ledger (Razão)
  #
  # Responsibilities:
  # - Create ledger entries for each journal entry line
  # - Calculate running balances per account
  # - Update account current balances
  # - Handle reversal entries (estorno)
  #
  # Usage:
  #   result = Accounting::LedgerPostingService.new(journal_entry).call
  #   if result.success?
  #     ledger_entries = result.ledger_entries
  #   else
  #     errors = result.errors
  #   end
  #
  class LedgerPostingService
    Result = Struct.new(:success?, :ledger_entries, :errors, keyword_init: true)

    def initialize(journal_entry)
      @journal_entry = journal_entry
      @company = journal_entry.company
      @errors = []
      @ledger_entries = []
    end

    def call
      return failure("Lançamento não está contabilizado") unless @journal_entry.posted?
      return failure("Lançamento já possui registros no razão") if already_posted?

      ActiveRecord::Base.transaction do
        create_ledger_entries
        update_account_balances

        if @errors.any?
          raise ActiveRecord::Rollback
        end
      end

      if @errors.empty?
        Result.new(success?: true, ledger_entries: @ledger_entries, errors: [])
      else
        Result.new(success?: false, ledger_entries: [], errors: @errors)
      end
    end

    # Reverse ledger entries when a journal entry is reversed (estorno)
    def reverse!
      return failure("Lançamento não está estornado") unless @journal_entry.reversed?

      ActiveRecord::Base.transaction do
        # Delete ledger entries for this journal entry
        LedgerEntry.where(journal_entry: @journal_entry).destroy_all

        # Recalculate balances for affected accounts
        recalculate_affected_accounts
      end

      Result.new(success?: true, ledger_entries: [], errors: [])
    rescue StandardError => e
      Result.new(success?: false, ledger_entries: [], errors: [e.message])
    end

    private

    def already_posted?
      LedgerEntry.where(journal_entry: @journal_entry).exists?
    end

    def create_ledger_entries
      @journal_entry.lines.ordered.each do |line|
        ledger_entry = create_ledger_entry_for_line(line)
        if ledger_entry.persisted?
          @ledger_entries << ledger_entry
        else
          @errors.concat(ledger_entry.errors.full_messages)
        end
      end
    end

    def create_ledger_entry_for_line(line)
      account = line.account
      balance_before = current_account_balance(account)
      balance_after = calculate_balance_after(account, balance_before, line)
      balance_type = determine_balance_type(account, balance_after)

      LedgerEntry.create!(
        company: @company,
        account: account,
        journal_entry: @journal_entry,
        journal_entry_line: line,
        cost_center: line.cost_center,
        entry_date: @journal_entry.entry_date,
        competence_date: @journal_entry.competence_date,
        entry_number: @journal_entry.entry_number,
        debit_amount: line.debit_amount,
        credit_amount: line.credit_amount,
        balance_before: balance_before,
        balance_after: balance_after,
        balance_type: balance_type,
        description: line.description.presence || @journal_entry.description
      )
    rescue ActiveRecord::RecordInvalid => e
      @errors << "Erro ao criar registro no razão: #{e.message}"
      e.record
    end

    def current_account_balance(account)
      # Get the most recent ledger entry for this account to get running balance
      # Or use the account's current_balance if no ledger entries exist
      last_entry = LedgerEntry
        .where(company: @company, account: account)
        .order(entry_date: :desc, entry_number: :desc, id: :desc)
        .first

      last_entry&.balance_after || account.current_balance || 0
    end

    def calculate_balance_after(account, balance_before, line)
      movement = calculate_movement(account, line)
      balance_before + movement
    end

    # Calculate the signed movement based on account nature
    # For debit-nature accounts (Assets, Costs, Expenses):
    #   - Debits increase the balance (+)
    #   - Credits decrease the balance (-)
    # For credit-nature accounts (Liabilities, Equity, Revenue):
    #   - Credits increase the balance (+)
    #   - Debits decrease the balance (-)
    def calculate_movement(account, line)
      if account.debit?
        # Debit nature: debits add, credits subtract
        line.debit_amount.to_d - line.credit_amount.to_d
      else
        # Credit nature: credits add, debits subtract
        line.credit_amount.to_d - line.debit_amount.to_d
      end
    end

    # Determine balance type indicator (D for debit, C for credit)
    def determine_balance_type(account, balance)
      return "D" if balance.to_d.zero?

      if balance.to_d.positive?
        account.debit? ? "D" : "C"
      else
        account.debit? ? "C" : "D"
      end
    end

    def update_account_balances
      # Group ledger entries by account and update each account's current balance
      accounts_to_update = @ledger_entries.map(&:account).uniq

      accounts_to_update.each do |account|
        last_entry = @ledger_entries
          .select { |le| le.account_id == account.id }
          .max_by { |le| [le.entry_date, le.entry_number, le.id] }

        account.update!(current_balance: last_entry.balance_after)
      end
    end

    def recalculate_affected_accounts
      # Get all accounts that had ledger entries from this journal entry
      account_ids = @journal_entry.lines.pluck(:account_id).uniq

      account_ids.each do |account_id|
        account = Account.find(account_id)
        recalculate_account_balance(account)
      end
    end

    def recalculate_account_balance(account)
      # Recalculate running balances for all ledger entries of this account
      entries = LedgerEntry
        .where(company: @company, account: account)
        .order(:entry_date, :entry_number, :id)

      running_balance = 0.to_d

      entries.each do |entry|
        balance_before = running_balance
        movement = if account.debit?
          entry.debit_amount.to_d - entry.credit_amount.to_d
        else
          entry.credit_amount.to_d - entry.debit_amount.to_d
        end
        running_balance = balance_before + movement
        balance_type = determine_balance_type(account, running_balance)

        entry.update!(
          balance_before: balance_before,
          balance_after: running_balance,
          balance_type: balance_type
        )
      end

      # Update account current balance to the final running balance
      account.update!(current_balance: running_balance)
    end

    def failure(message)
      Result.new(success?: false, ledger_entries: [], errors: [message])
    end
  end
end
