# frozen_string_literal: true

module Financial
  class BankReconciliationsController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!
    before_action :set_bank_reconciliation, only: [:show, :edit, :update, :destroy, :worksheet, :complete, :cancel, :auto_match, :reconcile_transaction, :unreconcile_transaction, :mark_divergent]
    before_action :set_bank_accounts, only: [:index, :new, :create, :edit, :update]

    def index
      @bank_reconciliations = current_company.bank_reconciliations
        .includes(:bank_account, :user)
        .by_bank_account(params[:bank_account_id])
        .by_status(params[:status])
        .ordered

      # Summary statistics
      @total_count = @bank_reconciliations.count
      @completed_count = @bank_reconciliations.status_completed.count
      @in_progress_count = @bank_reconciliations.status_in_progress.count
      @draft_count = @bank_reconciliations.status_draft.count
    end

    def show
      @transactions = @bank_reconciliation.bank_transactions
        .includes(:entity)
        .order(transaction_date: :desc, created_at: :desc)
    end

    def new
      @bank_reconciliation = current_company.bank_reconciliations.build(
        reconciliation_date: Date.current,
        start_date: Date.current.beginning_of_month,
        end_date: Date.current.end_of_month,
        user: current_user
      )

      # Pre-select bank account if provided
      if params[:bank_account_id].present?
        @bank_reconciliation.bank_account_id = params[:bank_account_id]
      end

      # Pre-select bank statement if provided
      if params[:bank_statement_id].present?
        statement = current_company.bank_statements.find_by(id: params[:bank_statement_id])
        if statement
          @bank_reconciliation.bank_statement = statement
          @bank_reconciliation.bank_account = statement.bank_account
          @bank_reconciliation.start_date = statement.start_date
          @bank_reconciliation.end_date = statement.end_date
          @bank_reconciliation.statement_opening_balance = statement.opening_balance
          @bank_reconciliation.statement_closing_balance = statement.closing_balance
        end
      end
    end

    def create
      service = Financial::BankReconciliationService.new(
        bank_account: current_company.bank_accounts.find_by(id: reconciliation_params[:bank_account_id]),
        start_date: reconciliation_params[:start_date],
        end_date: reconciliation_params[:end_date],
        user: current_user,
        bank_statement: current_company.bank_statements.find_by(id: reconciliation_params[:bank_statement_id])
      )

      result = service.create_reconciliation

      if result.success?
        redirect_to worksheet_financial_bank_reconciliation_path(result.reconciliation),
                    notice: "Conciliação ##{result.reconciliation.reconciliation_number} criada com #{result.unmatched_count} transações para conciliar."
      else
        @bank_reconciliation = current_company.bank_reconciliations.build(reconciliation_params)
        @bank_reconciliation.user = current_user
        flash.now[:alert] = result.errors.join(', ')
        render :new, status: :unprocessable_entity
      end
    end

    def edit
      unless @bank_reconciliation.editable?
        redirect_to financial_bank_reconciliation_path(@bank_reconciliation),
                    alert: 'Esta conciliação não pode ser editada.'
      end
    end

    def update
      if @bank_reconciliation.editable? && @bank_reconciliation.update(reconciliation_params)
        redirect_to financial_bank_reconciliation_path(@bank_reconciliation),
                    notice: 'Conciliação atualizada com sucesso.'
      else
        flash.now[:alert] = 'Erro ao atualizar conciliação.'
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @bank_reconciliation.editable?
        @bank_reconciliation.cancel!
        @bank_reconciliation.destroy
        redirect_to financial_bank_reconciliations_path, notice: 'Conciliação excluída com sucesso.'
      else
        redirect_to financial_bank_reconciliation_path(@bank_reconciliation),
                    alert: 'Esta conciliação não pode ser excluída.'
      end
    end

    # Worksheet view - main reconciliation interface
    def worksheet
      @pending_transactions = @bank_reconciliation.bank_transactions
        .reconciliation_pendente
        .order(transaction_date: :desc)

      @reconciled_transactions = @bank_reconciliation.bank_transactions
        .reconciliation_conciliado
        .order(transaction_date: :desc)

      @divergent_transactions = @bank_reconciliation.bank_transactions
        .reconciliation_divergente
        .order(transaction_date: :desc)

      # Calculate totals
      @pending_deposits = @pending_transactions.select(&:deposito?).sum(&:amount)
      @pending_withdrawals = @pending_transactions.reject(&:deposito?).sum(&:amount)
      @reconciled_deposits = @reconciled_transactions.select(&:deposito?).sum(&:amount)
      @reconciled_withdrawals = @reconciled_transactions.reject(&:deposito?).sum(&:amount)
    end

    # Complete reconciliation
    def complete
      if @bank_reconciliation.complete!(current_user)
        redirect_to financial_bank_reconciliation_path(@bank_reconciliation),
                    notice: 'Conciliação finalizada com sucesso.'
      else
        redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation),
                    alert: 'Não foi possível finalizar a conciliação. Verifique se todas as transações foram conciliadas.'
      end
    end

    # Cancel reconciliation
    def cancel
      if @bank_reconciliation.cancel!
        redirect_to financial_bank_reconciliations_path,
                    notice: 'Conciliação cancelada com sucesso.'
      else
        redirect_to financial_bank_reconciliation_path(@bank_reconciliation),
                    alert: 'Erro ao cancelar conciliação.'
      end
    end

    # Auto-match transactions
    def auto_match
      service = Financial::BankReconciliationService.new(
        bank_account: @bank_reconciliation.bank_account,
        start_date: @bank_reconciliation.start_date,
        end_date: @bank_reconciliation.end_date,
        user: current_user,
        bank_statement: @bank_reconciliation.bank_statement
      )

      result = service.auto_match(@bank_reconciliation)

      if result.success?
        redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation),
                    notice: "#{result.matched_count} transações conciliadas automaticamente. #{result.unmatched_count} pendentes."
      else
        redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation),
                    alert: result.errors.join(', ')
      end
    end

    # Reconcile a single transaction
    def reconcile_transaction
      transaction = @bank_reconciliation.bank_transactions.find_by(id: params[:transaction_id])

      service = Financial::BankReconciliationService.new(
        bank_account: @bank_reconciliation.bank_account,
        start_date: @bank_reconciliation.start_date,
        end_date: @bank_reconciliation.end_date,
        user: current_user
      )

      result = service.reconcile_transaction(@bank_reconciliation, transaction)

      respond_to do |format|
        if result.success?
          format.html { redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation), notice: 'Transação conciliada.' }
          format.turbo_stream { redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation), notice: 'Transação conciliada.' }
        else
          format.html { redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation), alert: result.errors.join(', ') }
          format.turbo_stream { redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation), alert: result.errors.join(', ') }
        end
      end
    end

    # Unreconcile a single transaction
    def unreconcile_transaction
      transaction = @bank_reconciliation.bank_transactions.find_by(id: params[:transaction_id])

      service = Financial::BankReconciliationService.new(
        bank_account: @bank_reconciliation.bank_account,
        start_date: @bank_reconciliation.start_date,
        end_date: @bank_reconciliation.end_date,
        user: current_user
      )

      result = service.unreconcile_transaction(@bank_reconciliation, transaction)

      respond_to do |format|
        if result.success?
          format.html { redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation), notice: 'Transação desconciliada.' }
          format.turbo_stream { redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation), notice: 'Transação desconciliada.' }
        else
          format.html { redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation), alert: result.errors.join(', ') }
          format.turbo_stream { redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation), alert: result.errors.join(', ') }
        end
      end
    end

    # Mark transaction as divergent
    def mark_divergent
      transaction = @bank_reconciliation.bank_transactions.find_by(id: params[:transaction_id])

      service = Financial::BankReconciliationService.new(
        bank_account: @bank_reconciliation.bank_account,
        start_date: @bank_reconciliation.start_date,
        end_date: @bank_reconciliation.end_date,
        user: current_user
      )

      result = service.mark_divergent(@bank_reconciliation, transaction)

      respond_to do |format|
        if result.success?
          format.html { redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation), notice: 'Transação marcada como divergente.' }
          format.turbo_stream { redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation), notice: 'Transação marcada como divergente.' }
        else
          format.html { redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation), alert: result.errors.join(', ') }
          format.turbo_stream { redirect_to worksheet_financial_bank_reconciliation_path(@bank_reconciliation), alert: result.errors.join(', ') }
        end
      end
    end

    private

    def set_bank_reconciliation
      @bank_reconciliation = current_company.bank_reconciliations
        .includes(:bank_account, :bank_statement, :user)
        .find(params[:id])
    end

    def set_bank_accounts
      @bank_accounts = current_company.bank_accounts.active.ordered
      @bank_statements = current_company.bank_statements.where(status: :completed).order(created_at: :desc)
    end

    def reconciliation_params
      params.require(:bank_reconciliation).permit(
        :bank_account_id,
        :bank_statement_id,
        :reconciliation_date,
        :start_date,
        :end_date,
        :statement_opening_balance,
        :statement_closing_balance,
        :notes
      )
    end
  end
end
