# frozen_string_literal: true

module Accounting
  class CostCentersController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!
    before_action :set_cost_center, only: %i[show edit update destroy]

    def index
      @cost_centers = current_company.cost_centers.roots.ordered.includes(:children)
      @filter_active = params[:active]

      if @filter_active.present?
        @cost_centers = current_company.cost_centers.where(active: @filter_active == "true").ordered
      end
    end

    def tree
      @cost_centers = current_company.cost_centers.roots.ordered.includes(:children)
    end

    def show
      @children = @cost_center.children.ordered
      @ledger_entries = @cost_center.ledger_entries.ordered.limit(20)
    end

    def new
      @cost_center = current_company.cost_centers.build
      @cost_center.parent_id = params[:parent_id] if params[:parent_id].present?

      # Pre-fill based on parent
      if @cost_center.parent.present?
        suggest_next_code
      end

      @parent_cost_centers = current_company.cost_centers.synthetic_only.active.ordered
    end

    def edit
      @parent_cost_centers = current_company.cost_centers
                                            .synthetic_only
                                            .active
                                            .where.not(id: @cost_center.id)
                                            .where.not(id: @cost_center.descendants.pluck(:id))
                                            .ordered
    end

    def create
      @cost_center = current_company.cost_centers.build(cost_center_params)

      if @cost_center.save
        redirect_to accounting_cost_center_path(@cost_center), notice: "Centro de custo criado com sucesso."
      else
        @parent_cost_centers = current_company.cost_centers.synthetic_only.active.ordered
        render :new, status: :unprocessable_entity
      end
    end

    def update
      if @cost_center.update(cost_center_params)
        redirect_to accounting_cost_center_path(@cost_center), notice: "Centro de custo atualizado com sucesso."
      else
        @parent_cost_centers = current_company.cost_centers
                                              .synthetic_only
                                              .active
                                              .where.not(id: @cost_center.id)
                                              .where.not(id: @cost_center.descendants.pluck(:id))
                                              .ordered
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @cost_center.children.any?
        redirect_to accounting_cost_centers_path, alert: "Nao e possivel excluir centro de custo com sub-centros."
      elsif @cost_center.current_balance != 0
        redirect_to accounting_cost_centers_path, alert: "Nao e possivel excluir centro de custo com saldo."
      elsif @cost_center.ledger_entries.any?
        redirect_to accounting_cost_centers_path, alert: "Nao e possivel excluir centro de custo com lancamentos."
      else
        @cost_center.destroy
        redirect_to accounting_cost_centers_path, notice: "Centro de custo excluido com sucesso."
      end
    end

    private

    def set_cost_center
      @cost_center = current_company.cost_centers.find(params[:id])
    end

    def cost_center_params
      params.require(:cost_center).permit(
        :code, :name, :description, :classification_level,
        :parent_id, :budget_amount, :manager_name, :manager_email,
        :allows_allocation, :active
      )
    end

    def suggest_next_code
      return unless @cost_center.parent.present?

      siblings = @cost_center.parent.children.ordered
      if siblings.any?
        last_code = siblings.last.code
        # Try to increment the last segment
        if last_code.include?(".")
          parts = last_code.split(".")
          parts[-1] = (parts[-1].to_i + 1).to_s.rjust(parts[-1].length, "0")
          @cost_center.code = parts.join(".")
        else
          # No separator, just increment
          @cost_center.code = (last_code.to_i + 1).to_s.rjust(last_code.length, "0")
        end
      else
        # First child
        @cost_center.code = "#{@cost_center.parent.code}.01"
      end
    end
  end
end
