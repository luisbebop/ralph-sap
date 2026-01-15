# frozen_string_literal: true

module Budgets
  class BudgetItemsController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!
    before_action :set_budget
    before_action :set_budget_item, only: %i[show edit update destroy distribute]

    def index
      @budget_items = @budget.budget_items.ordered.includes(:account, :cost_center)

      # Filter by account type
      if params[:account_type].present?
        @budget_items = @budget_items.by_account_type(params[:account_type])
      end

      # Filter by cost center
      if params[:cost_center_id].present?
        if params[:cost_center_id] == "none"
          @budget_items = @budget_items.without_cost_center
        else
          @budget_items = @budget_items.where(cost_center_id: params[:cost_center_id])
        end
      end
    end

    def show
    end

    def new
      @budget_item = @budget.budget_items.build(company: current_company)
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
      @budget_item = @budget.budget_items.build(budget_item_params)
      @budget_item.company = current_company

      if @budget_item.save
        @budget.recalculate_totals!
        redirect_to budgets_budget_path(@budget), notice: "Item de orcamento criado com sucesso."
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

      if @budget_item.update(budget_item_params)
        @budget.recalculate_totals!
        redirect_to budgets_budget_path(@budget), notice: "Item de orcamento atualizado com sucesso."
      else
        load_form_data
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      unless @budget.editable?
        redirect_to budgets_budget_path(@budget),
          alert: "Este orcamento nao pode ser editado. Status: #{@budget.status_label}"
        return
      end

      @budget_item.destroy
      @budget.recalculate_totals!
      redirect_to budgets_budget_path(@budget), notice: "Item de orcamento excluido com sucesso."
    end

    # Distribute amount evenly or by weights
    def distribute
      unless @budget.editable?
        redirect_to budgets_budget_path(@budget),
          alert: "Este orcamento nao pode ser editado. Status: #{@budget.status_label}"
        return
      end

      total_amount = params[:total_amount].to_d
      distribution_type = params[:distribution_type]

      if total_amount <= 0
        redirect_to edit_budgets_budget_budget_item_path(@budget, @budget_item),
          alert: "Valor total deve ser maior que zero."
        return
      end

      case distribution_type
      when "even"
        @budget_item.distribute_evenly!(total_amount)
      when "weights"
        weights = params[:weights].to_s.split(",").map(&:to_d)
        if weights.length != 12
          redirect_to edit_budgets_budget_budget_item_path(@budget, @budget_item),
            alert: "Pesos devem ter 12 valores separados por virgula."
          return
        end
        @budget_item.distribute_by_weights!(total_amount, weights)
      else
        redirect_to edit_budgets_budget_budget_item_path(@budget, @budget_item),
          alert: "Tipo de distribuicao invalido."
        return
      end

      @budget.recalculate_totals!
      redirect_to budgets_budget_path(@budget), notice: "Valores distribuidos com sucesso."
    end

    private

    def set_budget
      @budget = current_company.budgets.find(params[:budget_id])
    end

    def set_budget_item
      @budget_item = @budget.budget_items.find(params[:id])
    end

    def budget_item_params
      params.require(:budget_item).permit(
        :account_id, :cost_center_id, :description, :active,
        :january, :february, :march, :april, :may, :june,
        :july, :august, :september, :october, :november, :december
      )
    end

    def load_form_data
      @accounts = current_company.accounts.analytical_only.active.ordered
      @cost_centers = current_company.cost_centers.analytical_only.active.ordered
    end
  end
end
