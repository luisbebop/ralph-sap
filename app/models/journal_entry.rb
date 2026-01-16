# frozen_string_literal: true

class JournalEntry < ApplicationRecord
  include CompanyScoped
  include Auditable

  # Status enum
  enum :status, {
    draft: 0,     # Rascunho - can be edited
    posted: 1,    # Contabilizado - locked
    reversed: 2   # Estornado - has reversal entry
  }

  # Associations
  belongs_to :user
  belongs_to :posted_by, class_name: "User", optional: true
  belongs_to :reversed_by, class_name: "User", optional: true
  belongs_to :reversal_entry, class_name: "JournalEntry", optional: true

  has_many :lines, class_name: "JournalEntryLine", dependent: :destroy, inverse_of: :journal_entry
  has_many :ledger_entries, dependent: :destroy
  has_one :original_entry, class_name: "JournalEntry", foreign_key: :reversal_entry_id

  # Nested attributes for dynamic form
  accepts_nested_attributes_for :lines, allow_destroy: true, reject_if: :all_blank

  # Validations
  validates :entry_date, presence: true
  validates :description, presence: true
  validates :entry_number, uniqueness: { scope: :company_id }, allow_nil: true

  # Double-entry validations - always validate balance for posted entries
  validate :must_have_at_least_two_lines_for_posting, if: :posting?
  validate :totals_must_balance_for_posting, if: :posting?
  validate :lines_must_not_have_simultaneous_debit_credit
  validate :lines_must_have_positive_amounts

  # Scopes
  scope :ordered, -> { order(entry_date: :desc, entry_number: :desc) }
  scope :by_date_range, ->(start_date, end_date) { where(entry_date: start_date..end_date) }
  scope :by_status, ->(status) { where(status: status) }

  # Callbacks
  before_save :calculate_totals
  before_save :assign_entry_number, if: -> { entry_number.nil? && posted? }
  before_save :set_posted_info, if: -> { status_changed? && posted? }

  # Status labels in Portuguese
  def status_label
    {
      "draft" => "Rascunho",
      "posted" => "Contabilizado",
      "reversed" => "Estornado"
    }[status]
  end

  # Status badge color
  def status_color
    {
      "draft" => "yellow",
      "posted" => "green",
      "reversed" => "red"
    }[status]
  end

  # Check if entry is balanced (debits = credits)
  def balanced?
    calculate_totals
    total_debit == total_credit
  end

  # Difference between debits and credits
  def balance_difference
    calculate_totals
    (total_debit - total_credit).abs
  end

  # Format entry number with leading zeros
  def formatted_entry_number
    return "Rascunho" unless entry_number

    entry_number.to_s.rjust(6, "0")
  end

  # Format total debit with Brazilian currency
  def formatted_total_debit
    format_currency(total_debit)
  end

  # Format total credit with Brazilian currency
  def formatted_total_credit
    format_currency(total_credit)
  end

  # Can be edited?
  def editable?
    draft?
  end

  # Can be posted?
  def can_post?
    draft? && lines.size >= 2 && balanced?
  end

  # Can be reversed?
  def can_reverse?
    posted? && reversal_entry.nil?
  end

  # Post the entry (contabilizar)
  def post!(posting_user)
    return false unless can_post?

    @posting = true
    success = false

    transaction do
      self.status = :posted
      self.posted_at = Time.current
      self.posted_by = posting_user
      save!

      # Create ledger entries (Razão)
      result = Accounting::LedgerPostingService.new(self).call
      unless result.success?
        errors.add(:base, result.errors.join(", "))
        raise ActiveRecord::Rollback
      end

      success = true
    end

    success
  rescue ActiveRecord::RecordInvalid => e
    errors.add(:base, e.message) if errors.empty?
    false
  ensure
    @posting = false
  end

  # Check if currently in posting process
  def posting?
    @posting == true || (status_changed? && posted?)
  end

  # Create reversal entry (estorno)
  def reverse!(reversing_user, reversal_date: Date.current)
    return false unless can_reverse?

    transaction do
      # Create reversal entry as draft first (to avoid validation issues)
      reversal = company.journal_entries.create!(
        user: reversing_user,
        entry_date: reversal_date,
        competence_date: competence_date,
        description: "ESTORNO: #{description}",
        document_type: document_type,
        document_number: document_number,
        document_date: document_date,
        status: :draft
      )

      # Create reversed lines (swap debit/credit)
      lines.each do |line|
        reversal.lines.create!(
          account: line.account,
          line_number: line.line_number,
          description: "ESTORNO: #{line.description}",
          debit_amount: line.credit_amount,
          credit_amount: line.debit_amount
        )
      end

      # Now post the reversal entry (which will create ledger entries)
      unless reversal.post!(reversing_user)
        raise ActiveRecord::Rollback
      end

      update!(
        status: :reversed,
        reversed_at: Time.current,
        reversed_by: reversing_user,
        reversal_entry: reversal
      )

      reversal
    end
  end

  private

  def calculate_totals
    self.total_debit = lines.sum(&:debit_amount)
    self.total_credit = lines.sum(&:credit_amount)
  end

  def assign_entry_number
    max_number = company.journal_entries.maximum(:entry_number) || 0
    self.entry_number = max_number + 1
  end

  def set_posted_info
    self.posted_at ||= Time.current
    self.posted_by ||= Current.user
  end

  def must_have_at_least_two_lines_for_posting
    active_lines = lines.reject(&:marked_for_destruction?)
    return if active_lines.size >= 2

    errors.add(:base, "O lançamento deve ter no mínimo 2 partidas para ser contabilizado. Encontrado: #{active_lines.size}.")
  end

  def totals_must_balance_for_posting
    calculate_totals
    return if balanced?

    errors.add(:base, "O lançamento não está equilibrado. Débitos: #{formatted_total_debit}, Créditos: #{formatted_total_credit}. Diferença: #{format_currency(balance_difference)}.")
  end

  def lines_must_not_have_simultaneous_debit_credit
    lines.reject(&:marked_for_destruction?).each_with_index do |line, index|
      next unless line.debit_amount.to_d > 0 && line.credit_amount.to_d > 0

      errors.add(:base, "Partida #{index + 1}: não pode ter débito e crédito simultaneamente.")
    end
  end

  def lines_must_have_positive_amounts
    lines.reject(&:marked_for_destruction?).each_with_index do |line, index|
      if line.debit_amount.to_d.negative?
        errors.add(:base, "Partida #{index + 1}: débito não pode ser negativo.")
      end

      if line.credit_amount.to_d.negative?
        errors.add(:base, "Partida #{index + 1}: crédito não pode ser negativo.")
      end
    end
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
