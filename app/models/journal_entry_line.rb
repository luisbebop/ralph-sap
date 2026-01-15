# frozen_string_literal: true

class JournalEntryLine < ApplicationRecord
  # Associations
  belongs_to :journal_entry, inverse_of: :lines
  belongs_to :account
  belongs_to :cost_center, optional: true
  has_one :ledger_entry, dependent: :destroy

  # Validations
  validates :line_number, presence: true, numericality: { greater_than: 0 }
  validates :account, presence: true
  validate :must_have_debit_or_credit
  validate :account_must_allow_entries
  validate :account_must_be_from_same_company

  # Scopes
  scope :ordered, -> { order(:line_number) }
  scope :debits, -> { where("debit_amount > 0") }
  scope :credits, -> { where("credit_amount > 0") }

  # Callbacks
  before_validation :ensure_amounts_not_nil

  # Is this a debit line?
  def debit?
    debit_amount.to_d > 0
  end

  # Is this a credit line?
  def credit?
    credit_amount.to_d > 0
  end

  # Type label in Portuguese
  def type_label
    if debit?
      "Debito"
    elsif credit?
      "Credito"
    else
      "Indefinido"
    end
  end

  # Amount (whichever is non-zero)
  def amount
    debit? ? debit_amount : credit_amount
  end

  # Format debit with Brazilian currency
  def formatted_debit
    return "" if debit_amount.to_d.zero?

    format_currency(debit_amount)
  end

  # Format credit with Brazilian currency
  def formatted_credit
    return "" if credit_amount.to_d.zero?

    format_currency(credit_amount)
  end

  # Format amount with Brazilian currency
  def formatted_amount
    format_currency(amount)
  end

  private

  def ensure_amounts_not_nil
    self.debit_amount ||= 0
    self.credit_amount ||= 0
  end

  def must_have_debit_or_credit
    return if debit_amount.to_d > 0 || credit_amount.to_d > 0

    errors.add(:base, "A partida deve ter valor de debito ou credito")
  end

  def account_must_allow_entries
    return unless account.present?
    return if account.allows_entries?

    errors.add(:account, "nao aceita lancamentos (conta sintetica)")
  end

  def account_must_be_from_same_company
    return unless account.present? && journal_entry.present?
    return if account.company_id == journal_entry.company_id

    errors.add(:account, "deve pertencer a mesma empresa do lancamento")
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
