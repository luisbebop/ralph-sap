# frozen_string_literal: true

class SettingsController < ApplicationController
  before_action :authenticate_user!

  def index
    @user = current_user
    @company = current_company
  end

  def update
    @user = current_user

    if @user.update(user_params)
      redirect_to settings_path, notice: "Configuracoes salvas com sucesso."
    else
      render :index, status: :unprocessable_entity
    end
  end

  private

  def user_params
    params.require(:user).permit(:name, :email)
  end
end
