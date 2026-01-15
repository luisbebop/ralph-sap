# frozen_string_literal: true

module Accounting
  # Service class for creating and validating journal entries with double-entry accounting
  #
  # Responsibilities:
  # - Validate double-entry principle (debits = credits)
  # - Ensure minimum 2 lines per entry
  # - Validate account eligibility for entries
  # - Handle atomic creation with proper error handling
  #
  # Usage:
  #   result = Accounting::JournalEntryCreator.new(company, user, params).call
  #   if result.success?
  #     journal_entry = result.journal_entry
  #   else
  #     errors = result.errors
  #   end
  #
  class JournalEntryCreator
    Result = Struct.new(:success?, :journal_entry, :errors, keyword_init: true)

    MINIMUM_LINES = 2
    BALANCE_TOLERANCE = 0.001 # Tolerance for floating point comparison

    def initialize(company, user, params)
      @company = company
      @user = user
      @params = params
      @errors = []
    end

    def call
      build_journal_entry
      validate_double_entry

      if @errors.empty? && save_entry
        Result.new(success?: true, journal_entry: @journal_entry, errors: [])
      else
        Result.new(success?: false, journal_entry: @journal_entry, errors: @errors)
      end
    end

    private

    def build_journal_entry
      @journal_entry = @company.journal_entries.build(@params)
      @journal_entry.user = @user

      # Renumber lines sequentially
      active_lines.each_with_index do |line, index|
        line.line_number = index + 1
      end
    end

    def validate_double_entry
      validate_minimum_lines
      validate_balance
      validate_positive_amounts
      validate_no_simultaneous_debit_credit
    end

    def validate_minimum_lines
      return if active_lines.size >= MINIMUM_LINES

      @errors << "O lançamento deve ter no mínimo #{MINIMUM_LINES} partidas (linhas). " \
                 "Encontrado: #{active_lines.size}."
    end

    def validate_balance
      total_debit = calculate_total_debit
      total_credit = calculate_total_credit
      difference = (total_debit - total_credit).abs

      return if difference <= BALANCE_TOLERANCE

      @errors << "O lançamento não está equilibrado. " \
                 "Total de débitos: #{format_currency(total_debit)}, " \
                 "Total de créditos: #{format_currency(total_credit)}. " \
                 "Diferença: #{format_currency(difference)}."
    end

    def validate_positive_amounts
      active_lines.each_with_index do |line, index|
        line_num = index + 1

        if line.debit_amount.to_d.negative?
          @errors << "Linha #{line_num}: valor de débito não pode ser negativo."
        end

        if line.credit_amount.to_d.negative?
          @errors << "Linha #{line_num}: valor de crédito não pode ser negativo."
        end
      end
    end

    def validate_no_simultaneous_debit_credit
      active_lines.each_with_index do |line, index|
        line_num = index + 1
        has_debit = line.debit_amount.to_d > 0
        has_credit = line.credit_amount.to_d > 0

        if has_debit && has_credit
          @errors << "Linha #{line_num}: uma partida não pode ter débito e crédito simultaneamente."
        end
      end
    end

    def save_entry
      ActiveRecord::Base.transaction do
        unless @journal_entry.save
          @errors.concat(@journal_entry.errors.full_messages)
          raise ActiveRecord::Rollback
        end
        true
      end
    rescue StandardError => e
      @errors << "Erro ao salvar: #{e.message}"
      false
    end

    def active_lines
      @active_lines ||= @journal_entry.lines.reject(&:marked_for_destruction?)
    end

    def calculate_total_debit
      active_lines.sum { |line| line.debit_amount.to_d }
    end

    def calculate_total_credit
      active_lines.sum { |line| line.credit_amount.to_d }
    end

    def format_currency(value)
      ActionController::Base.helpers.number_to_currency(
        value || 0,
        unit: "R$ ",
        separator: ",",
        delimiter: ".",
        precision: 2
      )
    end
  end
end
