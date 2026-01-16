# frozen_string_literal: true

class BankReconciliation < ApplicationRecord
  include CompanyScoped
  include Auditable

  belongs_to :bank_account
  belongs_to :bank_statement, optional: true
  belongs_to :user
  belongs_to :completed_by, class_name: 'User', optional: true

  has_many :bank_transactions, dependent: :nullify

  enum :status, {
    draft: 0,
    in_progress: 1,
    completed: 2,
    cancelled: 3
  }, prefix: true

  validates :reconciliation_number, presence: true, uniqueness: { scope: :company_id }
  validates :reconciliation_date, presence: true
  validates :start_date, presence: true
  validates :end_date, presence: true
  validates :statement_opening_balance, :statement_closing_balance, numericality: true
  validates :system_opening_balance, :system_closing_balance, numericality: true
  validate :end_date_after_start_date

  before_validation :set_reconciliation_number, on: :create

  scope :ordered, -> { order(reconciliation_date: :desc, created_at: :desc) }
  scope :by_bank_account, ->(bank_account_id) { where(bank_account_id: bank_account_id) if bank_account_id.present? }
  scope :by_status, ->(status) { where(status: status) if status.present? }
  scope :by_date_range, ->(start_date, end_date) {
    where(reconciliation_date: start_date..end_date) if start_date.present? && end_date.present?
  }

  # Status labels in Portuguese
  def status_label
    {
      'draft' => 'Rascunho',
      'in_progress' => 'Em Andamento',
      'completed' => 'Concluída',
      'cancelled' => 'Cancelada'
    }[status]
  end

  def status_color
    {
      'draft' => 'gray',
      'in_progress' => 'yellow',
      'completed' => 'green',
      'cancelled' => 'red'
    }[status]
  end

  # Formatted amounts
  def formatted_statement_opening_balance
    number_to_currency(statement_opening_balance, unit: 'R$ ', separator: ',', delimiter: '.')
  end

  def formatted_statement_closing_balance
    number_to_currency(statement_closing_balance, unit: 'R$ ', separator: ',', delimiter: '.')
  end

  def formatted_system_opening_balance
    number_to_currency(system_opening_balance, unit: 'R$ ', separator: ',', delimiter: '.')
  end

  def formatted_system_closing_balance
    number_to_currency(system_closing_balance, unit: 'R$ ', separator: ',', delimiter: '.')
  end

  def formatted_difference
    number_to_currency(difference, unit: 'R$ ', separator: ',', delimiter: '.')
  end

  def formatted_total_reconciled
    number_to_currency(total_reconciled, unit: 'R$ ', separator: ',', delimiter: '.')
  end

  def formatted_total_pending
    number_to_currency(total_pending, unit: 'R$ ', separator: ',', delimiter: '.')
  end

  # Calculate difference between statement and system
  def calculate_difference
    self.difference = statement_closing_balance - system_closing_balance
  end

  # Check if reconciliation is balanced (tolerance of 1 cent)
  def balanced?
    (difference || 0).abs < 0.015
  end

  # Period description
  def period_description
    if start_date == end_date
      start_date.strftime('%d/%m/%Y')
    else
      "#{start_date.strftime('%d/%m/%Y')} - #{end_date.strftime('%d/%m/%Y')}"
    end
  end

  # Can edit?
  def editable?
    status_draft? || status_in_progress?
  end

  # Can complete?
  def can_complete?
    status_in_progress? && pending_transactions == 0
  end

  # Complete reconciliation
  def complete!(user)
    return false unless status_in_progress?

    transaction do
      update!(
        status: :completed,
        completed_at: Time.current,
        completed_by: user
      )

      # Mark all pending transactions as reconciled
      bank_transactions.where(reconciliation_status: :pendente).find_each do |txn|
        txn.reconcile!(user)
      end

      true
    end
  rescue ActiveRecord::RecordInvalid
    false
  end

  # Cancel reconciliation
  def cancel!
    return false unless editable?

    transaction do
      # Remove reconciliation reference from transactions
      bank_transactions.update_all(
        bank_reconciliation_id: nil,
        reconciliation_status: 0  # pendente
      )

      update!(status: :cancelled)
      true
    end
  rescue ActiveRecord::RecordInvalid
    false
  end

  # Start reconciliation (move from draft to in_progress)
  def start!
    return false unless status_draft?

    update(status: :in_progress)
  end

  # Update statistics
  def update_statistics!
    update!(
      reconciled_transactions: bank_transactions.reconciliation_conciliado.count,
      pending_transactions: bank_transactions.reconciliation_pendente.count,
      divergent_transactions: bank_transactions.reconciliation_divergente.count,
      total_reconciled: bank_transactions.reconciliation_conciliado.sum(:amount),
      total_pending: bank_transactions.reconciliation_pendente.sum(:amount)
    )
  end

  private

  def set_reconciliation_number
    return if reconciliation_number.present?
    return unless company.present?

    last_number = company.bank_reconciliations.maximum(:reconciliation_number)&.to_i || 0
    self.reconciliation_number = format('%06d', last_number + 1)
  end

  def end_date_after_start_date
    return unless start_date.present? && end_date.present?

    if end_date < start_date
      errors.add(:end_date, 'deve ser posterior à data inicial')
    end
  end

  def number_to_currency(value, options = {})
    return 'R$ 0,00' if value.nil?

    format_string = "#{options[:unit]}%.2f"
    formatted = format(format_string, value.abs)
    formatted = formatted.gsub('.', 'X').gsub(',', '.').gsub('X', ',') if options[:separator] == ','

    # Manual Brazilian formatting
    parts = value.abs.to_s.split('.')
    integer_part = parts[0].reverse.gsub(/(\d{3})(?=\d)/, '\\1.').reverse
    decimal_part = format('%.2f', value.abs).split('.').last

    result = "#{options[:unit]}#{integer_part},#{decimal_part}"
    value.negative? ? "-#{result}" : result
  end
end
