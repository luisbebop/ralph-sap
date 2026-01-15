# frozen_string_literal: true

module Accounting
  class AccountsController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!
    before_action :set_account, only: %i[show edit update destroy]

    def index
      @accounts = current_company.accounts.roots.ordered.includes(:children)
      @filter_type = params[:type]

      if @filter_type.present?
        @accounts = current_company.accounts.where(account_type: @filter_type).ordered
      end
    end

    def tree
      @accounts = current_company.accounts.roots.ordered.includes(:children)
    end

    def show
      @children = @account.children.ordered
    end

    def new
      @account = current_company.accounts.build
      @account.parent_id = params[:parent_id] if params[:parent_id].present?

      # Pre-fill code based on parent
      if @account.parent.present?
        @account.account_type = @account.parent.account_type
        suggest_next_code
      end

      @parent_accounts = current_company.accounts.synthetic.active.ordered
    end

    def edit
      @parent_accounts = current_company.accounts
                                        .synthetic
                                        .active
                                        .where.not(id: @account.id)
                                        .where.not(id: @account.descendants.pluck(:id))
                                        .ordered
    end

    def create
      @account = current_company.accounts.build(account_params)

      if @account.save
        redirect_to accounting_account_path(@account), notice: "Conta criada com sucesso."
      else
        @parent_accounts = current_company.accounts.synthetic.active.ordered
        render :new, status: :unprocessable_entity
      end
    end

    def update
      if @account.update(account_params)
        redirect_to accounting_account_path(@account), notice: "Conta atualizada com sucesso."
      else
        @parent_accounts = current_company.accounts
                                          .synthetic
                                          .active
                                          .where.not(id: @account.id)
                                          .where.not(id: @account.descendants.pluck(:id))
                                          .ordered
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @account.children.any?
        redirect_to accounting_accounts_path, alert: "Não é possível excluir conta com subcontas."
      elsif @account.current_balance != 0
        redirect_to accounting_accounts_path, alert: "Não é possível excluir conta com saldo."
      else
        @account.destroy
        redirect_to accounting_accounts_path, notice: "Conta excluída com sucesso."
      end
    end

    private

    def set_account
      @account = current_company.accounts.find(params[:id])
    end

    def account_params
      params.require(:account).permit(
        :code, :name, :account_type, :nature, :classification_level,
        :parent_id, :sped_code, :sped_description, :cpc_reference,
        :allows_entries, :active
      )
    end

    def suggest_next_code
      return unless @account.parent.present?

      siblings = @account.parent.children.ordered
      if siblings.any?
        last_code = siblings.last.code
        # Try to increment the last segment
        parts = last_code.split(".")
        parts[-1] = (parts[-1].to_i + 1).to_s.rjust(parts[-1].length, "0")
        @account.code = parts.join(".")
      else
        # First child, add ".01" or ".001" based on parent level
        @account.code = "#{@account.parent.code}.01"
      end
    end
  end
end
