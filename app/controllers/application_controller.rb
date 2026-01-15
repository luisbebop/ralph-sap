# frozen_string_literal: true

class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  before_action :configure_permitted_parameters, if: :devise_controller?
  before_action :set_current_attributes

  # Helper method to access current company in views
  helper_method :current_company

  def current_company
    current_user&.active_company
  end

  protected

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up, keys: [ :name, :cpf ])
    devise_parameter_sanitizer.permit(:account_update, keys: [ :name, :cpf ])
  end

  private

  def set_current_attributes
    Current.user = current_user if current_user
  end

  # Require user to have an active company for protected actions
  def require_company!
    return if current_company.present?

    redirect_to new_company_path, alert: "Você precisa criar ou selecionar uma empresa primeiro."
  end
end
