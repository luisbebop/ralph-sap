# frozen_string_literal: true

module Fiscal
  class SpedEcfController < ApplicationController
    before_action :require_company!

    def index
      @years = available_years
    end

    def generate
      start_date = Date.new(params[:year].to_i, 1, 1)
      end_date = Date.new(params[:year].to_i, 12, 31)
      situation = params[:situation]&.to_sym || :regular

      result = Sped::EcfGenerator.new(
        company: current_company,
        start_date: start_date,
        end_date: end_date,
        situation: situation,
        signatory_name: params[:signatory_name],
        signatory_cpf: params[:signatory_cpf],
        accountant_name: params[:accountant_name],
        accountant_cpf: params[:accountant_cpf],
        accountant_crc: params[:accountant_crc]
      ).call

      if result.success?
        send_data(
          result.content,
          filename: result.filename,
          type: "text/plain; charset=ISO-8859-1",
          disposition: "attachment"
        )
      else
        redirect_to fiscal_sped_ecf_index_path, alert: result.errors.join(", ")
      end
    end

    def preview
      start_date = Date.new(params[:year].to_i, 1, 1)
      end_date = Date.new(params[:year].to_i, 12, 31)
      situation = params[:situation]&.to_sym || :regular

      result = Sped::EcfGenerator.new(
        company: current_company,
        start_date: start_date,
        end_date: end_date,
        situation: situation,
        signatory_name: params[:signatory_name],
        signatory_cpf: params[:signatory_cpf],
        accountant_name: params[:accountant_name],
        accountant_cpf: params[:accountant_cpf],
        accountant_crc: params[:accountant_crc]
      ).call

      if result.success?
        @content = result.content
        @filename = result.filename
        @register_count = result.register_count
        @year = params[:year].to_i
        render :preview
      else
        redirect_to fiscal_sped_ecf_index_path, alert: result.errors.join(", ")
      end
    end

    private

    def available_years
      # Get years with posted journal entries (database-agnostic)
      years = current_company.journal_entries
                             .where(status: :posted)
                             .pluck(:entry_date)
                             .map(&:year)
                             .uniq
                             .sort
                             .reverse

      # If no entries, show current year
      years.presence || [Date.current.year]
    end
  end
end
