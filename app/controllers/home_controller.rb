# frozen_string_literal: true

class HomeController < ApplicationController
  def index
    return unless user_signed_in? && current_company.present?

    @stats = Dashboard::StatsService.new(current_company).call
  end
end
