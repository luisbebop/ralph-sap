# frozen_string_literal: true

module Financial
  class EntitiesController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!
    before_action :set_entity, only: %i[show edit update destroy]

    def index
      @entities = current_company.entities.ordered

      # Filter by entity type
      if params[:entity_type].present?
        case params[:entity_type]
        when "customer"
          @entities = @entities.customers
        when "supplier"
          @entities = @entities.suppliers
        end
      end

      # Filter by status
      if params[:active].present?
        @entities = @entities.where(active: params[:active] == "true")
      end

      # Search by name or document
      if params[:search].present?
        term = params[:search]
        @entities = @entities.where(
          "name LIKE ? OR trade_name LIKE ? OR document_number LIKE ?",
          "%#{term}%", "%#{term}%", "%#{term.gsub(/\D/, "")}%"
        )
      end

      @entity_type_filter = params[:entity_type]
      @active_filter = params[:active]
      @search_term = params[:search]
    end

    def show
    end

    def new
      @entity = current_company.entities.build
      @entity.entity_type = params[:entity_type] if params[:entity_type].present?
    end

    def edit
    end

    def create
      @entity = current_company.entities.build(entity_params)

      if @entity.save
        redirect_to financial_entity_path(@entity), notice: "#{@entity.entity_type_label} criado com sucesso."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def update
      if @entity.update(entity_params)
        redirect_to financial_entity_path(@entity), notice: "#{@entity.entity_type_label} atualizado com sucesso."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      entity_type = @entity.entity_type_label
      @entity.destroy
      redirect_to financial_entities_path, notice: "#{entity_type} excluido com sucesso."
    end

    private

    def set_entity
      @entity = current_company.entities.find(params[:id])
    end

    def entity_params
      params.require(:entity).permit(
        :entity_type, :document_type, :document_number,
        :name, :trade_name,
        :email, :phone, :mobile_phone, :website, :contact_name,
        :street, :number, :complement, :neighborhood, :city, :state, :zip_code, :country,
        :state_registration, :municipal_registration, :suframa, :icms_contributor,
        :credit_limit, :payment_term_days,
        :bank_code, :bank_name, :bank_agency, :bank_account, :bank_account_type,
        :notes, :active
      )
    end
  end
end
