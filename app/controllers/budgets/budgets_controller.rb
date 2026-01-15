# frozen_string_literal: true

module Budgets
  class BudgetsController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!
    before_action :set_budget, only: %i[show edit update destroy submit approve reject lock unlock add_item]

    def index
      @budgets = current_company.budgets.ordered.includes(:budget_items, :created_by, :approved_by)

      # Filter by year
      if params[:year].present?
        @budgets = @budgets.for_year(params[:year])
      end

      # Filter by status
      if params[:status].present?
        @budgets = @budgets.where(status: params[:status])
      end

      # Summary stats
      @total_budgets = current_company.budgets.count
      @approved_budgets = current_company.budgets.approved.count
      @draft_budgets = current_company.budgets.draft.count
      @pending_budgets = current_company.budgets.pending_approval.count

      # Available years for filter
      @years = current_company.budgets.distinct.pluck(:year).sort.reverse
    end

    def show
      @budget_items = @budget.budget_items.ordered.includes(:account, :cost_center)

      # Group items by account type for display
      @revenue_items = @budget_items.revenue_items
      @expense_items = @budget_items.expense_items
      @cost_items = @budget_items.cost_items

      # Calculate monthly totals
      @monthly_totals = calculate_monthly_totals
    end

    def new
      @budget = current_company.budgets.build(
        year: Date.current.year,
        version: "1.0",
        created_by: current_user
      )
      load_form_data
    end

    def edit
      unless @budget.editable?
        redirect_to budgets_budget_path(@budget),
          alert: "Este orcamento nao pode ser editado. Status: #{@budget.status_label}"
        return
      end
      load_form_data
    end

    def create
      @budget = current_company.budgets.build(budget_params)
      @budget.created_by = current_user

      if @budget.save
        redirect_to budgets_budget_path(@budget), notice: "Orcamento criado com sucesso."
      else
        load_form_data
        render :new, status: :unprocessable_entity
      end
    end

    def update
      unless @budget.editable?
        redirect_to budgets_budget_path(@budget),
          alert: "Este orcamento nao pode ser editado. Status: #{@budget.status_label}"
        return
      end

      if @budget.update(budget_params)
        @budget.recalculate_totals!
        redirect_to budgets_budget_path(@budget), notice: "Orcamento atualizado com sucesso."
      else
        load_form_data
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @budget.budget_items.any?
        redirect_to budgets_budgets_path, alert: "Nao e possivel excluir orcamento com itens. Remova os itens primeiro."
      elsif !@budget.editable?
        redirect_to budgets_budgets_path, alert: "Nao e possivel excluir orcamento com status: #{@budget.status_label}"
      else
        @budget.destroy
        redirect_to budgets_budgets_path, notice: "Orcamento excluido com sucesso."
      end
    end

    # Submit for approval
    def submit
      if @budget.submit!
        redirect_to budgets_budget_path(@budget), notice: "Orcamento enviado para aprovacao."
      else
        redirect_to budgets_budget_path(@budget), alert: "Nao foi possivel enviar o orcamento para aprovacao."
      end
    end

    # Approve budget
    def approve
      if @budget.approve!(current_user)
        redirect_to budgets_budget_path(@budget), notice: "Orcamento aprovado com sucesso."
      else
        redirect_to budgets_budget_path(@budget), alert: "Nao foi possivel aprovar o orcamento."
      end
    end

    # Reject budget
    def reject
      reason = params[:rejection_reason]
      if reason.blank?
        redirect_to budgets_budget_path(@budget), alert: "Motivo da rejeicao e obrigatorio."
        return
      end

      if @budget.reject!(reason)
        redirect_to budgets_budget_path(@budget), notice: "Orcamento rejeitado."
      else
        redirect_to budgets_budget_path(@budget), alert: "Nao foi possivel rejeitar o orcamento."
      end
    end

    # Lock budget
    def lock
      if @budget.lock!
        redirect_to budgets_budget_path(@budget), notice: "Orcamento bloqueado com sucesso."
      else
        redirect_to budgets_budget_path(@budget), alert: "Nao foi possivel bloquear o orcamento."
      end
    end

    # Unlock budget
    def unlock
      if @budget.unlock!
        redirect_to budgets_budget_path(@budget), notice: "Orcamento desbloqueado com sucesso."
      else
        redirect_to budgets_budget_path(@budget), alert: "Nao foi possivel desbloquear o orcamento."
      end
    end

    # Add budget item (for AJAX)
    def add_item
      @budget_item = @budget.budget_items.build(budget_item_params)
      @budget_item.company = current_company

      if @budget_item.save
        @budget.recalculate_totals!
        redirect_to budgets_budget_path(@budget), notice: "Item adicionado com sucesso."
      else
        redirect_to budgets_budget_path(@budget), alert: @budget_item.errors.full_messages.join(", ")
      end
    end

    private

    def set_budget
      @budget = current_company.budgets.find(params[:id])
    end

    def budget_params
      params.require(:budget).permit(
        :name, :description, :year, :version, :notes,
        budget_items_attributes: [
          :id, :account_id, :cost_center_id, :description, :active,
          :january, :february, :march, :april, :may, :june,
          :july, :august, :september, :october, :november, :december,
          :_destroy
        ]
      )
    end

    def budget_item_params
      params.require(:budget_item).permit(
        :account_id, :cost_center_id, :description,
        :january, :february, :march, :april, :may, :june,
        :july, :august, :september, :october, :november, :december
      )
    end

    def load_form_data
      @accounts = current_company.accounts.analytical_only.active.ordered
      @cost_centers = current_company.cost_centers.analytical_only.active.ordered
    end

    def calculate_monthly_totals
      totals = {}
      BudgetItem::MONTHS.each do |month|
        totals[month] = {
          revenue: @budget.budget_items.joins(:account).where(accounts: { account_type: :revenue }).sum(month),
          expense: @budget.budget_items.joins(:account).where(accounts: { account_type: :expense }).sum(month),
          cost: @budget.budget_items.joins(:account).where(accounts: { account_type: :cost }).sum(month)
        }
        totals[month][:net] = totals[month][:revenue] - totals[month][:expense] - totals[month][:cost]
      end
      totals
    end
  end
end
