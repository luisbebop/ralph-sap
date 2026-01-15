# frozen_string_literal: true

module Accounting
  # Service class for validating journal entries before posting
  #
  # Validates:
  # - Double-entry balance (debits = credits)
  # - Minimum number of lines
  # - Account eligibility
  # - Entry status (must be draft)
  #
  # Usage:
  #   validator = Accounting::JournalEntryValidator.new(journal_entry)
  #   if validator.valid?
  #     journal_entry.post!(user)
  #   else
  #     errors = validator.errors
  #   end
  #
  class JournalEntryValidator
    attr_reader :errors

    MINIMUM_LINES = 2
    BALANCE_TOLERANCE = 0.001

    def initialize(journal_entry)
      @journal_entry = journal_entry
      @errors = []
    end

    def valid?
      @errors = []
      validate_all
      @errors.empty?
    end

    def valid_for_posting?
      @errors = []
      validate_draft_status
      validate_all
      @errors.empty?
    end

    private

    def validate_all
      validate_minimum_lines
      validate_balance
      validate_line_integrity
      validate_accounts
    end

    def validate_draft_status
      return if @journal_entry.draft?

      @errors << "Apenas lançamentos em rascunho podem ser contabilizados. " \
                 "Status atual: #{@journal_entry.status_label}."
    end

    def validate_minimum_lines
      active_lines = @journal_entry.lines.reject(&:marked_for_destruction?)
      return if active_lines.size >= MINIMUM_LINES

      @errors << "O lançamento deve ter no mínimo #{MINIMUM_LINES} partidas. " \
                 "Encontrado: #{active_lines.size}."
    end

    def validate_balance
      total_debit = calculate_total_debit
      total_credit = calculate_total_credit
      difference = (total_debit - total_credit).abs

      return if difference <= BALANCE_TOLERANCE

      @errors << "O lançamento não está equilibrado (débitos ≠ créditos). " \
                 "Débitos: #{format_currency(total_debit)}, " \
                 "Créditos: #{format_currency(total_credit)}. " \
                 "Diferença: #{format_currency(difference)}."
    end

    def validate_line_integrity
      active_lines.each_with_index do |line, index|
        line_num = index + 1
        validate_line_amounts(line, line_num)
        validate_no_simultaneous_debit_credit(line, line_num)
      end
    end

    def validate_line_amounts(line, line_num)
      if line.debit_amount.to_d.negative?
        @errors << "Partida #{line_num}: débito não pode ser negativo."
      end

      if line.credit_amount.to_d.negative?
        @errors << "Partida #{line_num}: crédito não pode ser negativo."
      end

      if line.debit_amount.to_d.zero? && line.credit_amount.to_d.zero?
        @errors << "Partida #{line_num}: deve ter valor de débito ou crédito."
      end
    end

    def validate_no_simultaneous_debit_credit(line, line_num)
      has_debit = line.debit_amount.to_d > 0
      has_credit = line.credit_amount.to_d > 0

      return unless has_debit && has_credit

      @errors << "Partida #{line_num}: não pode ter débito e crédito simultaneamente."
    end

    def validate_accounts
      active_lines.each_with_index do |line, index|
        line_num = index + 1

        unless line.account.present?
          @errors << "Partida #{line_num}: conta é obrigatória."
          next
        end

        unless line.account.allows_entries?
          @errors << "Partida #{line_num}: conta '#{line.account.full_name}' não aceita lançamentos (conta sintética)."
        end

        unless line.account.active?
          @errors << "Partida #{line_num}: conta '#{line.account.full_name}' está inativa."
        end

        unless line.account.company_id == @journal_entry.company_id
          @errors << "Partida #{line_num}: conta deve pertencer à mesma empresa."
        end
      end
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
