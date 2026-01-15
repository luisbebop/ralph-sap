# frozen_string_literal: true

module Accounting
  class JournalEntriesController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!
    before_action :set_journal_entry, only: %i[show edit update destroy post reverse]
    before_action :require_editable, only: %i[edit update destroy]

    def index
      @journal_entries = current_company.journal_entries.ordered.includes(:user, lines: :account)

      # Filters
      @journal_entries = @journal_entries.by_status(params[:status]) if params[:status].present?

      if params[:start_date].present? && params[:end_date].present?
        @journal_entries = @journal_entries.by_date_range(
          Date.parse(params[:start_date]),
          Date.parse(params[:end_date])
        )
      end
    end

    def show
      @lines = @journal_entry.lines.ordered.includes(:account)
    end

    def new
      @journal_entry = current_company.journal_entries.build(
        entry_date: Date.current,
        competence_date: Date.current,
        user: current_user
      )
      # Start with 2 empty lines (minimum for double-entry)
      2.times do |i|
        @journal_entry.lines.build(line_number: i + 1)
      end
      load_accounts
    end

    def edit
      load_accounts
      # Ensure at least 2 lines exist
      while @journal_entry.lines.size < 2
        @journal_entry.lines.build(line_number: @journal_entry.lines.size + 1)
      end
    end

    def create
      @journal_entry = current_company.journal_entries.build(journal_entry_params)
      @journal_entry.user = current_user

      # Renumber lines
      @journal_entry.lines.each_with_index do |line, index|
        line.line_number = index + 1
      end

      if @journal_entry.save
        redirect_to accounting_journal_entry_path(@journal_entry),
                    notice: "Lancamento criado com sucesso."
      else
        load_accounts
        render :new, status: :unprocessable_entity
      end
    end

    def update
      # Renumber lines
      params_lines = journal_entry_params[:lines_attributes]&.values || []
      params_lines.each_with_index do |line_params, index|
        line_params[:line_number] = index + 1 unless line_params[:_destroy] == "1"
      end

      if @journal_entry.update(journal_entry_params)
        redirect_to accounting_journal_entry_path(@journal_entry),
                    notice: "Lancamento atualizado com sucesso."
      else
        load_accounts
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      @journal_entry.destroy
      redirect_to accounting_journal_entries_path,
                  notice: "Lancamento excluido com sucesso."
    end

    def post
      validator = Accounting::JournalEntryValidator.new(@journal_entry)

      if validator.valid_for_posting?
        if @journal_entry.post!(current_user)
          redirect_to accounting_journal_entry_path(@journal_entry),
                      notice: "Lançamento contabilizado com sucesso. Número: #{@journal_entry.formatted_entry_number}."
        else
          redirect_to accounting_journal_entry_path(@journal_entry),
                      alert: "Erro ao contabilizar: #{@journal_entry.errors.full_messages.join(', ')}"
        end
      else
        redirect_to accounting_journal_entry_path(@journal_entry),
                    alert: validation_alert(validator.errors)
      end
    end

    def reverse
      if (reversal = @journal_entry.reverse!(current_user))
        redirect_to accounting_journal_entry_path(reversal),
                    notice: "Estorno realizado com sucesso. Este e o lancamento de estorno."
      else
        redirect_to accounting_journal_entry_path(@journal_entry),
                    alert: "Nao foi possivel estornar este lancamento."
      end
    end

    private

    def set_journal_entry
      @journal_entry = current_company.journal_entries.find(params[:id])
    end

    def require_editable
      return if @journal_entry.editable?

      redirect_to accounting_journal_entry_path(@journal_entry),
                  alert: "Este lancamento nao pode ser editado (status: #{@journal_entry.status_label})."
    end

    def load_accounts
      @accounts = current_company.accounts.analytical.active.ordered
      @cost_centers = current_company.cost_centers.analytical_only.active.ordered
    end

    def journal_entry_params
      params.require(:journal_entry).permit(
        :entry_date, :competence_date, :description, :notes,
        :document_type, :document_number, :document_date,
        lines_attributes: [
          :id, :account_id, :cost_center_id, :description, :debit_amount, :credit_amount, :_destroy
        ]
      )
    end

    def validation_alert(errors)
      if errors.size == 1
        errors.first
      else
        "Não foi possível contabilizar:\n• #{errors.join("\n• ")}"
      end
    end
  end
end
