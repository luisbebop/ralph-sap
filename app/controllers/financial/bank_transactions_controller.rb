# frozen_string_literal: true

module Financial
  class BankTransactionsController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!
    before_action :set_bank_transaction, only: %i[show edit update destroy confirm cancel reconcile]

    def index
      @bank_transactions = current_company.bank_transactions.includes(:bank_account, :entity).ordered

      # Filter by bank account
      if params[:bank_account_id].present?
        @bank_transactions = @bank_transactions.where(bank_account_id: params[:bank_account_id])
      end

      # Filter by transaction type
      if params[:transaction_type].present?
        @bank_transactions = @bank_transactions.by_type(params[:transaction_type])
      end

      # Filter by category
      if params[:category].present?
        @bank_transactions = @bank_transactions.by_category(params[:category])
      end

      # Filter by status
      if params[:status].present?
        @bank_transactions = @bank_transactions.where(status: params[:status])
      end

      # Filter by reconciliation status
      if params[:reconciliation_status].present?
        @bank_transactions = @bank_transactions.where(reconciliation_status: params[:reconciliation_status])
      end

      # Filter by date range
      if params[:start_date].present? && params[:end_date].present?
        @bank_transactions = @bank_transactions.by_date_range(params[:start_date], params[:end_date])
      elsif params[:period].present?
        case params[:period]
        when "today"
          @bank_transactions = @bank_transactions.where(transaction_date: Date.current)
        when "this_week"
          @bank_transactions = @bank_transactions.where(transaction_date: Date.current.beginning_of_week..Date.current.end_of_week)
        when "this_month"
          @bank_transactions = @bank_transactions.this_month
        end
      end

      # Search
      if params[:search].present?
        @bank_transactions = @bank_transactions.search(params[:search])
      end

      # Store filters for view
      @bank_account_filter = params[:bank_account_id]
      @type_filter = params[:transaction_type]
      @category_filter = params[:category]
      @status_filter = params[:status]
      @reconciliation_filter = params[:reconciliation_status]
      @period_filter = params[:period]
      @search_term = params[:search]

      # Load bank accounts for filter dropdown
      @bank_accounts = current_company.bank_accounts.active.ordered

      # Summary stats
      @summary = {
        total_deposits: current_company.bank_transactions.confirmed.deposits.this_month.sum(:amount),
        total_withdrawals: current_company.bank_transactions.confirmed.withdrawals.this_month.sum(:amount),
        pending_count: current_company.bank_transactions.pending.count,
        pending_reconciliation: current_company.bank_transactions.confirmed.pending_reconciliation.count
      }
    end

    def show
    end

    def new
      @bank_transaction = current_company.bank_transactions.build(
        transaction_date: Date.current,
        competence_date: Date.current,
        transaction_type: :deposito,
        category: :outros,
        status: :pending
      )
      @bank_accounts = current_company.bank_accounts.active.ordered
      @entities = current_company.entities.active.ordered
    end

    def edit
      @bank_accounts = current_company.bank_accounts.active.ordered
      @entities = current_company.entities.active.ordered
    end

    def create
      @bank_transaction = current_company.bank_transactions.build(bank_transaction_params)
      @bank_transaction.user = current_user

      if @bank_transaction.save
        redirect_to financial_bank_transaction_path(@bank_transaction),
          notice: "Transacao bancaria criada com sucesso."
      else
        @bank_accounts = current_company.bank_accounts.active.ordered
        @entities = current_company.entities.active.ordered
        render :new, status: :unprocessable_entity
      end
    end

    def update
      if @bank_transaction.pending?
        if @bank_transaction.update(bank_transaction_params)
          redirect_to financial_bank_transaction_path(@bank_transaction),
            notice: "Transacao bancaria atualizada com sucesso."
        else
          @bank_accounts = current_company.bank_accounts.active.ordered
          @entities = current_company.entities.active.ordered
          render :edit, status: :unprocessable_entity
        end
      else
        redirect_to financial_bank_transaction_path(@bank_transaction),
          alert: "Nao e possivel editar transacao confirmada ou cancelada."
      end
    end

    def destroy
      if @bank_transaction.pending?
        @bank_transaction.destroy
        redirect_to financial_bank_transactions_path,
          notice: "Transacao bancaria excluida com sucesso."
      else
        redirect_to financial_bank_transaction_path(@bank_transaction),
          alert: "Nao e possivel excluir transacao confirmada ou cancelada."
      end
    end

    # POST /financial/bank_transactions/:id/confirm
    def confirm
      if @bank_transaction.confirm!
        redirect_to financial_bank_transaction_path(@bank_transaction),
          notice: "Transacao confirmada com sucesso."
      else
        redirect_to financial_bank_transaction_path(@bank_transaction),
          alert: "Nao foi possivel confirmar a transacao."
      end
    end

    # POST /financial/bank_transactions/:id/cancel
    def cancel
      if @bank_transaction.cancel!
        redirect_to financial_bank_transaction_path(@bank_transaction),
          notice: "Transacao cancelada com sucesso."
      else
        redirect_to financial_bank_transaction_path(@bank_transaction),
          alert: "Nao foi possivel cancelar a transacao."
      end
    end

    # POST /financial/bank_transactions/:id/reconcile
    def reconcile
      if @bank_transaction.reconcile!(current_user)
        redirect_to financial_bank_transaction_path(@bank_transaction),
          notice: "Transacao conciliada com sucesso."
      else
        redirect_to financial_bank_transaction_path(@bank_transaction),
          alert: "Nao foi possivel conciliar a transacao."
      end
    end

    private

    def set_bank_transaction
      @bank_transaction = current_company.bank_transactions.find(params[:id])
    end

    def bank_transaction_params
      params.require(:bank_transaction).permit(
        :bank_account_id, :transaction_date, :competence_date,
        :transaction_type, :category, :amount, :description, :notes,
        :document_type, :document_number, :entity_id,
        :counterparty_name, :counterparty_document,
        :statement_id, :statement_description
      )
    end
  end
end
