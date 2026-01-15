# frozen_string_literal: true

module Financial
  class BankReconciliationService
    Result = Struct.new(:success?, :reconciliation, :errors, :matched_count, :unmatched_count, keyword_init: true)

    def initialize(bank_account:, start_date:, end_date:, user:, bank_statement: nil)
      @bank_account = bank_account
      @start_date = start_date&.to_date
      @end_date = end_date&.to_date
      @user = user
      @bank_statement = bank_statement
      @company = bank_account&.company
      @errors = []
    end

    def create_reconciliation
      validate_inputs!
      return failure_result if @errors.any?

      reconciliation = nil

      ActiveRecord::Base.transaction do
        reconciliation = build_reconciliation
        reconciliation.save!

        load_transactions(reconciliation)
        reconciliation.update_statistics!
      end

      Result.new(
        success?: true,
        reconciliation: reconciliation,
        errors: [],
        matched_count: 0,
        unmatched_count: reconciliation.pending_transactions
      )
    rescue ActiveRecord::RecordInvalid => e
      Result.new(
        success?: false,
        reconciliation: nil,
        errors: e.record.errors.full_messages,
        matched_count: 0,
        unmatched_count: 0
      )
    rescue StandardError => e
      Result.new(
        success?: false,
        reconciliation: nil,
        errors: [e.message],
        matched_count: 0,
        unmatched_count: 0
      )
    end

    def auto_match(reconciliation)
      return failure_result('Conciliação não encontrada') unless reconciliation
      return failure_result('Conciliação não está editável') unless reconciliation.editable?

      matched_count = 0

      ActiveRecord::Base.transaction do
        # Get unreconciled transactions in this reconciliation
        pending_transactions = reconciliation.bank_transactions.reconciliation_pendente

        pending_transactions.find_each do |transaction|
          # Try to find a matching transaction by statement_id
          if transaction.statement_id.present?
            # Already has statement reference - mark as reconciled
            transaction.update!(reconciliation_status: :conciliado)
            matched_count += 1
            next
          end

          # Try to match by amount and date (within 3 days)
          match = find_potential_match(reconciliation, transaction)
          if match
            transaction.update!(
              reconciliation_status: :conciliado,
              statement_id: match[:statement_id],
              statement_description: match[:description]
            )
            matched_count += 1
          end
        end

        reconciliation.update_statistics!
        reconciliation.calculate_difference
        reconciliation.save!
      end

      Result.new(
        success?: true,
        reconciliation: reconciliation.reload,
        errors: [],
        matched_count: matched_count,
        unmatched_count: reconciliation.pending_transactions
      )
    rescue StandardError => e
      Result.new(
        success?: false,
        reconciliation: reconciliation,
        errors: [e.message],
        matched_count: 0,
        unmatched_count: 0
      )
    end

    def reconcile_transaction(reconciliation, transaction)
      return failure_result('Conciliação não encontrada') unless reconciliation
      return failure_result('Transação não encontrada') unless transaction
      return failure_result('Conciliação não está editável') unless reconciliation.editable?
      return failure_result('Transação não pertence a esta conciliação') unless transaction.bank_reconciliation_id == reconciliation.id

      ActiveRecord::Base.transaction do
        transaction.update!(reconciliation_status: :conciliado)
        reconciliation.update_statistics!
        reconciliation.calculate_difference
        reconciliation.save!
      end

      Result.new(
        success?: true,
        reconciliation: reconciliation.reload,
        errors: [],
        matched_count: 1,
        unmatched_count: reconciliation.pending_transactions
      )
    rescue StandardError => e
      Result.new(
        success?: false,
        reconciliation: reconciliation,
        errors: [e.message],
        matched_count: 0,
        unmatched_count: 0
      )
    end

    def unreconcile_transaction(reconciliation, transaction)
      return failure_result('Conciliação não encontrada') unless reconciliation
      return failure_result('Transação não encontrada') unless transaction
      return failure_result('Conciliação não está editável') unless reconciliation.editable?
      return failure_result('Transação não pertence a esta conciliação') unless transaction.bank_reconciliation_id == reconciliation.id

      ActiveRecord::Base.transaction do
        transaction.update!(reconciliation_status: :pendente)
        reconciliation.update_statistics!
        reconciliation.calculate_difference
        reconciliation.save!
      end

      Result.new(
        success?: true,
        reconciliation: reconciliation.reload,
        errors: [],
        matched_count: 0,
        unmatched_count: reconciliation.pending_transactions
      )
    rescue StandardError => e
      Result.new(
        success?: false,
        reconciliation: reconciliation,
        errors: [e.message],
        matched_count: 0,
        unmatched_count: 0
      )
    end

    def mark_divergent(reconciliation, transaction)
      return failure_result('Conciliação não encontrada') unless reconciliation
      return failure_result('Transação não encontrada') unless transaction
      return failure_result('Conciliação não está editável') unless reconciliation.editable?
      return failure_result('Transação não pertence a esta conciliação') unless transaction.bank_reconciliation_id == reconciliation.id

      ActiveRecord::Base.transaction do
        transaction.update!(reconciliation_status: :divergente)
        reconciliation.update_statistics!
        reconciliation.calculate_difference
        reconciliation.save!
      end

      Result.new(
        success?: true,
        reconciliation: reconciliation.reload,
        errors: [],
        matched_count: 0,
        unmatched_count: reconciliation.pending_transactions
      )
    rescue StandardError => e
      Result.new(
        success?: false,
        reconciliation: reconciliation,
        errors: [e.message],
        matched_count: 0,
        unmatched_count: 0
      )
    end

    private

    def validate_inputs!
      @errors << 'Conta bancária é obrigatória' unless @bank_account
      @errors << 'Data inicial é obrigatória' unless @start_date
      @errors << 'Data final é obrigatória' unless @end_date
      @errors << 'Usuário é obrigatório' unless @user

      if @start_date && @end_date && @end_date < @start_date
        @errors << 'Data final deve ser posterior à data inicial'
      end
    end

    def build_reconciliation
      BankReconciliation.new(
        company: @company,
        bank_account: @bank_account,
        bank_statement: @bank_statement,
        user: @user,
        reconciliation_date: Date.current,
        start_date: @start_date,
        end_date: @end_date,
        status: :in_progress,
        statement_opening_balance: calculate_statement_opening_balance,
        statement_closing_balance: calculate_statement_closing_balance,
        system_opening_balance: calculate_system_opening_balance,
        system_closing_balance: calculate_system_closing_balance
      )
    end

    def calculate_statement_opening_balance
      return @bank_statement.opening_balance if @bank_statement&.opening_balance

      # Use bank account opening balance if statement not provided
      @bank_account.opening_balance || 0
    end

    def calculate_statement_closing_balance
      return @bank_statement.closing_balance if @bank_statement&.closing_balance

      # Calculate from transactions if no statement
      calculate_system_closing_balance
    end

    def calculate_system_opening_balance
      # Sum of all confirmed transactions before start_date
      prior_transactions = @bank_account.bank_transactions
        .where(status: :confirmed)
        .where('transaction_date < ?', @start_date)

      opening = @bank_account.opening_balance || 0

      prior_transactions.find_each do |txn|
        if txn.deposito? || (txn.transferencia? && txn.amount.positive?)
          opening += txn.amount
        else
          opening -= txn.amount
        end
      end

      opening
    end

    def calculate_system_closing_balance
      opening = calculate_system_opening_balance

      # Add period transactions
      period_transactions = @bank_account.bank_transactions
        .where(status: :confirmed)
        .where(transaction_date: @start_date..@end_date)

      period_transactions.find_each do |txn|
        if txn.deposito? || (txn.transferencia? && txn.amount.positive?)
          opening += txn.amount
        else
          opening -= txn.amount
        end
      end

      opening
    end

    def load_transactions(reconciliation)
      # Get all transactions in the date range for this bank account
      transactions = @bank_account.bank_transactions
        .where(transaction_date: @start_date..@end_date)
        .where(bank_reconciliation_id: nil)

      transactions.update_all(
        bank_reconciliation_id: reconciliation.id,
        reconciliation_status: 0  # pendente
      )

      reconciliation.total_statement_transactions = transactions.count
      reconciliation.total_system_transactions = transactions.count
    end

    def find_potential_match(reconciliation, transaction)
      # This is a simplified matching algorithm
      # In production, you'd want more sophisticated matching
      return nil unless @bank_statement

      # Look for statement transactions with matching amount
      statement_transactions = @bank_statement.bank_transactions
        .where(amount: transaction.amount)
        .where('ABS(JULIANDAY(transaction_date) - JULIANDAY(?)) <= 3', transaction.transaction_date)

      if statement_transactions.any?
        stmt_txn = statement_transactions.first
        {
          statement_id: stmt_txn.statement_id || stmt_txn.id.to_s,
          description: stmt_txn.description
        }
      end
    end

    def failure_result(message = nil)
      Result.new(
        success?: false,
        reconciliation: nil,
        errors: message ? [message] : @errors,
        matched_count: 0,
        unmatched_count: 0
      )
    end
  end
end
