# frozen_string_literal: true

class CompaniesController < ApplicationController
  before_action :authenticate_user!
  before_action :set_company, only: %i[show edit update destroy switch]

  def index
    @companies = current_user.company.present? ? [ current_user.company ] : []
  end

  def show
  end

  def new
    @company = Company.new
  end

  def edit
  end

  def create
    @company = Company.new(company_params)

    if @company.save
      # Associate company with current user as owner
      current_user.update!(company: @company, current_company: @company, role: :owner)
      redirect_to @company, notice: "Empresa criada com sucesso."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    if @company.update(company_params)
      redirect_to @company, notice: "Empresa atualizada com sucesso."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @company.update!(active: false)
    redirect_to companies_path, notice: "Empresa desativada com sucesso."
  end

  def switch
    if current_user.has_access_to?(@company)
      current_user.switch_company!(@company)
      redirect_to root_path, notice: "Empresa alterada para #{@company.display_name}."
    else
      redirect_to companies_path, alert: "Você não tem acesso a esta empresa."
    end
  end

  private

  def set_company
    @company = Company.find(params[:id])
    authorize_company!
  end

  def authorize_company!
    return if current_user.has_access_to?(@company)

    redirect_to companies_path, alert: "Você não tem acesso a esta empresa."
  end

  def company_params
    params.require(:company).permit(
      :name, :trade_name, :cnpj, :tax_regime,
      :street, :number, :complement, :neighborhood, :city, :state, :zip_code,
      :phone, :email,
      :state_registration, :municipal_registration, :cnae
    )
  end
end
