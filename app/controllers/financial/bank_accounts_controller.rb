# frozen_string_literal: true

module Financial
  class BankAccountsController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!
    before_action :set_bank_account, only: %i[show edit update destroy set_main]

    def index
      @bank_accounts = current_company.bank_accounts.ordered

      # Filter by status
      if params[:status].present?
        @bank_accounts = @bank_accounts.where(active: params[:status] == "active")
      end

      # Filter by bank
      if params[:bank_code].present?
        @bank_accounts = @bank_accounts.by_bank(params[:bank_code])
      end

      # Search
      if params[:search].present?
        term = "%#{params[:search]}%"
        @bank_accounts = @bank_accounts.where(
          "name ILIKE ? OR account_number LIKE ? OR bank_name ILIKE ?",
          term, term, term
        )
      end

      @status_filter = params[:status]
      @bank_filter = params[:bank_code]
      @search_term = params[:search]

      # Summary stats
      @summary = {
        total_balance: current_company.bank_accounts.active.sum(:current_balance),
        positive_balance: current_company.bank_accounts.active.where("current_balance >= 0").sum(:current_balance),
        negative_balance: current_company.bank_accounts.active.where("current_balance < 0").sum(:current_balance),
        count_active: current_company.bank_accounts.active.count,
        count_inactive: current_company.bank_accounts.inactive.count
      }
    end

    def show
      @recent_transactions = @bank_account.bank_transactions.ordered.limit(10)
    end

    def new
      @bank_account = current_company.bank_accounts.build(
        opening_balance_date: Date.current,
        active: true,
        account_type: :corrente
      )
      @accounts = current_company.accounts.analytical.active.ordered
    end

    def edit
      @accounts = current_company.accounts.analytical.active.ordered
    end

    def create
      @bank_account = current_company.bank_accounts.build(bank_account_params)

      if @bank_account.save
        redirect_to financial_bank_account_path(@bank_account),
          notice: "Conta bancaria criada com sucesso."
      else
        @accounts = current_company.accounts.analytical.active.ordered
        render :new, status: :unprocessable_entity
      end
    end

    def update
      if @bank_account.update(bank_account_params)
        redirect_to financial_bank_account_path(@bank_account),
          notice: "Conta bancaria atualizada com sucesso."
      else
        @accounts = current_company.accounts.analytical.active.ordered
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @bank_account.can_be_deleted?
        @bank_account.destroy
        redirect_to financial_bank_accounts_path,
          notice: "Conta bancaria excluida com sucesso."
      else
        redirect_to financial_bank_account_path(@bank_account),
          alert: "Nao e possivel excluir conta bancaria com transacoes."
      end
    end

    # POST /financial/bank_accounts/:id/set_main
    def set_main
      @bank_account.update!(main_account: true)
      redirect_to financial_bank_account_path(@bank_account),
        notice: "Conta definida como principal."
    end

    private

    def set_bank_account
      @bank_account = current_company.bank_accounts.find(params[:id])
    end

    def bank_account_params
      params.require(:bank_account).permit(
        :bank_code, :bank_name, :agency, :agency_digit,
        :account_number, :account_digit, :name, :description,
        :account_type, :holder_name, :holder_document,
        :accounting_account_id, :opening_balance, :opening_balance_date,
        :current_balance, :pix_key, :pix_key_type,
        :active, :allow_negative_balance, :main_account
      )
    end
  end
end
