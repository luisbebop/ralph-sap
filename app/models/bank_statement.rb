# frozen_string_literal: true

# BankStatement model for tracking imported bank statements.
# Supports OFX and CSV file formats for Brazilian banks.
class BankStatement < ApplicationRecord
  include CompanyScoped

  # Relationships
  belongs_to :bank_account
  belongs_to :user
  has_many :bank_transactions, foreign_key: :statement_id, dependent: :nullify
  has_many :bank_reconciliations, dependent: :nullify

  # Enums
  enum :status, {
    pending: "pending",
    processing: "processing",
    completed: "completed",
    failed: "failed"
  }, default: :pending

  enum :file_type, {
    ofx: "ofx",
    csv: "csv"
  }

  # Validations
  validates :statement_number, presence: true
  validates :statement_number, uniqueness: { scope: [:company_id, :bank_account_id] }
  validates :file_name, presence: true
  validates :file_type, presence: true
  validates :start_date, presence: true
  validates :end_date, presence: true
  validates :total_transactions, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :imported_transactions, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :duplicate_transactions, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :error_transactions, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :end_date_after_start_date, if: -> { start_date.present? && end_date.present? }
  validate :bank_account_belongs_to_company

  # Callbacks
  before_validation :generate_statement_number, on: :create, if: -> { statement_number.blank? }

  # Scopes
  scope :ordered, -> { order(created_at: :desc) }
  scope :by_status, ->(status) { where(status: status) }
  scope :by_bank_account, ->(bank_account_id) { where(bank_account_id: bank_account_id) }
  scope :by_date_range, ->(start_date, end_date) {
    where("start_date >= ? AND end_date <= ?", start_date, end_date)
  }

  # Status labels in Portuguese
  STATUS_LABELS = {
    "pending" => "Pendente",
    "processing" => "Processando",
    "completed" => "Concluido",
    "failed" => "Falhou"
  }.freeze

  STATUS_COLORS = {
    "pending" => "yellow",
    "processing" => "blue",
    "completed" => "green",
    "failed" => "red"
  }.freeze

  FILE_TYPE_LABELS = {
    "ofx" => "OFX",
    "csv" => "CSV"
  }.freeze

  def status_label
    STATUS_LABELS[status] || status.titleize
  end

  def status_color
    STATUS_COLORS[status] || "gray"
  end

  def file_type_label
    FILE_TYPE_LABELS[file_type] || file_type&.upcase
  end

  def display_name
    "##{statement_number} - #{bank_account.name} (#{period_description})"
  end

  def period_description
    return "N/A" unless start_date.present? && end_date.present?

    if start_date.month == end_date.month && start_date.year == end_date.year
      I18n.l(start_date, format: "%B %Y")
    else
      "#{I18n.l(start_date, format: :short)} - #{I18n.l(end_date, format: :short)}"
    end
  end

  def formatted_opening_balance
    return "N/A" unless opening_balance.present?

    number_to_brazilian_currency(opening_balance)
  end

  def formatted_closing_balance
    return "N/A" unless closing_balance.present?

    number_to_brazilian_currency(closing_balance)
  end

  def import_success_rate
    return 0 if total_transactions.zero?

    ((imported_transactions.to_f / total_transactions) * 100).round(1)
  end

  def has_errors?
    error_transactions.positive? || error_messages.present?
  end

  def can_be_deleted?
    bank_transactions.empty?
  end

  def mark_processing!
    update!(status: :processing)
  end

  def mark_completed!(stats = {})
    update!(
      status: :completed,
      processed_at: Time.current,
      imported_transactions: stats[:imported] || imported_transactions,
      duplicate_transactions: stats[:duplicates] || duplicate_transactions,
      error_transactions: stats[:errors] || error_transactions,
      error_messages: stats[:error_messages]
    )
  end

  def mark_failed!(error_message)
    update!(
      status: :failed,
      processed_at: Time.current,
      error_messages: error_message
    )
  end

  private

  def generate_statement_number
    last_number = company.bank_statements.maximum(:statement_number)&.to_i || 0
    self.statement_number = format("%06d", last_number + 1)
  end

  def end_date_after_start_date
    if end_date < start_date
      errors.add(:end_date, "deve ser maior ou igual a data inicial")
    end
  end

  def bank_account_belongs_to_company
    return unless bank_account.present? && company.present?

    unless bank_account.company_id == company_id
      errors.add(:bank_account, "deve pertencer a mesma empresa")
    end
  end

  def number_to_brazilian_currency(value)
    return "R$ 0,00" unless value

    formatted = format("%.2f", value.abs).gsub(".", ",")
    parts = formatted.split(",")
    parts[0] = parts[0].reverse.gsub(/(\d{3})(?=\d)/, '\\1.').reverse
    prefix = value.negative? ? "-" : ""
    "#{prefix}R$ #{parts.join(',')}"
  end
end
