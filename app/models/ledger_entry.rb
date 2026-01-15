# frozen_string_literal: true

class LedgerEntry < ApplicationRecord
  include CompanyScoped

  # Associations
  belongs_to :account
  belongs_to :journal_entry
  belongs_to :journal_entry_line
  belongs_to :cost_center, optional: true

  # Validations
  validates :entry_date, presence: true
  validates :entry_number, presence: true
  validate :amounts_must_be_positive
  validate :must_have_debit_or_credit

  # Scopes
  scope :ordered, -> { order(:entry_date, :entry_number) }
  scope :by_account, ->(account_id) { where(account_id: account_id) }
  scope :by_cost_center, ->(cost_center_id) { where(cost_center_id: cost_center_id) }
  scope :by_date_range, ->(start_date, end_date) { where(entry_date: start_date..end_date) }
  scope :debits, -> { where("debit_amount > 0") }
  scope :credits, -> { where("credit_amount > 0") }
  scope :with_cost_center, -> { where.not(cost_center_id: nil) }

  # Is this a debit entry?
  def debit?
    debit_amount.to_d > 0
  end

  # Is this a credit entry?
  def credit?
    credit_amount.to_d > 0
  end

  # Movement type label in Portuguese
  def movement_type
    if debit?
      "D"
    elsif credit?
      "C"
    else
      "-"
    end
  end

  # Movement type label in Portuguese (full)
  def movement_type_label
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

  # Formatted debit with Brazilian currency
  def formatted_debit
    return "" if debit_amount.to_d.zero?

    format_currency(debit_amount)
  end

  # Formatted credit with Brazilian currency
  def formatted_credit
    return "" if credit_amount.to_d.zero?

    format_currency(credit_amount)
  end

  # Formatted balance before
  def formatted_balance_before
    format_currency_with_type(balance_before, balance_type_before)
  end

  # Formatted balance after
  def formatted_balance_after
    format_currency_with_type(balance_after, balance_type)
  end

  # Formatted amount with Brazilian currency
  def formatted_amount
    format_currency(amount)
  end

  # Balance type before this movement
  def balance_type_before
    return "D" if balance_before.to_d.zero?

    # Determine based on account nature and balance
    if balance_before.to_d.positive?
      account.debit? ? "D" : "C"
    else
      account.debit? ? "C" : "D"
    end
  end

  private

  def amounts_must_be_positive
    if debit_amount.to_d.negative?
      errors.add(:debit_amount, "nao pode ser negativo")
    end

    if credit_amount.to_d.negative?
      errors.add(:credit_amount, "nao pode ser negativo")
    end
  end

  def must_have_debit_or_credit
    return if debit_amount.to_d > 0 || credit_amount.to_d > 0

    errors.add(:base, "Deve ter valor de debito ou credito")
  end

  def format_currency(value)
    ActionController::Base.helpers.number_to_currency(
      value.to_d.abs,
      unit: "R$ ",
      separator: ",",
      delimiter: ".",
      precision: 2
    )
  end

  def format_currency_with_type(value, type)
    formatted = format_currency(value)
    return "#{formatted} (#{type})" if type.present?

    formatted
  end
end
