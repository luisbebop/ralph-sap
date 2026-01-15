# frozen_string_literal: true

class ReceivableInstallment < ApplicationRecord
  include CompanyScoped

  # Status (Situacao da Parcela)
  enum :status, {
    pending: 0,     # A Receber
    paid: 1,        # Recebido
    cancelled: 2,   # Cancelado
    overdue: 3      # Vencido
  }

  # Payment methods (Formas de Pagamento)
  PAYMENT_METHODS = {
    "dinheiro" => "Dinheiro",
    "pix" => "PIX",
    "transferencia" => "Transferencia Bancaria",
    "boleto" => "Boleto",
    "cartao_credito" => "Cartao de Credito",
    "cartao_debito" => "Cartao de Debito",
    "cheque" => "Cheque",
    "deposito" => "Deposito",
    "outros" => "Outros"
  }.freeze

  # Associations
  belongs_to :receivable
  belongs_to :journal_entry, optional: true

  # Validations
  validates :installment_number, presence: true, numericality: { greater_than: 0 }
  validates :installment_number, uniqueness: { scope: :receivable_id }
  validates :gross_amount, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :net_amount, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :due_date, presence: true
  validates :paid_amount, numericality: { greater_than_or_equal_to: 0 }
  validates :payment_method, inclusion: { in: PAYMENT_METHODS.keys }, allow_blank: true
  validate :payment_date_required_when_paid

  # Callbacks
  before_validation :calculate_net_amount
  after_save :update_receivable_status

  # Scopes
  scope :ordered, -> { order(:installment_number) }
  scope :by_due_date, -> { order(:due_date) }
  scope :overdue_pending, -> { pending.where("due_date < ?", Date.current) }
  scope :due_today, -> { pending.where(due_date: Date.current) }
  scope :due_this_week, -> { pending.where(due_date: Date.current..Date.current.end_of_week) }
  scope :due_this_month, -> { pending.where(due_date: Date.current..Date.current.end_of_month) }
  scope :by_date_range, ->(start_date, end_date) { where(due_date: start_date..end_date) }

  # Delegation
  delegate :entity, :formatted_receivable_number, to: :receivable

  # Status labels in Portuguese
  def status_label
    {
      "pending" => "A Receber",
      "paid" => "Recebido",
      "cancelled" => "Cancelado",
      "overdue" => "Vencido"
    }[status]
  end

  # Status badge color
  def status_color
    {
      "pending" => "yellow",
      "paid" => "green",
      "cancelled" => "gray",
      "overdue" => "red"
    }[status]
  end

  # Installment identification (e.g., "1/3", "2/3")
  def installment_label
    "#{installment_number}/#{receivable.installment_count}"
  end

  # Full installment identification
  def full_identification
    "#{receivable.formatted_receivable_number} - Parcela #{installment_label}"
  end

  # Calculate remaining amount to pay
  def remaining_amount
    net_amount.to_d - paid_amount.to_d
  end

  # Check if fully paid
  def fully_paid?
    paid_amount >= net_amount
  end

  # Check if overdue
  def is_overdue?
    pending? && due_date < Date.current
  end

  # Days until due (negative if overdue)
  def days_until_due
    (due_date - Date.current).to_i
  end

  # Days overdue (positive if overdue, 0 otherwise)
  def days_overdue
    is_overdue? ? (Date.current - due_date).to_i : 0
  end

  # Formatted currency amounts
  def formatted_gross_amount
    format_currency(gross_amount)
  end

  def formatted_discount_amount
    format_currency(discount_amount)
  end

  def formatted_addition_amount
    format_currency(addition_amount)
  end

  def formatted_net_amount
    format_currency(net_amount)
  end

  def formatted_paid_amount
    format_currency(paid_amount)
  end

  def formatted_remaining_amount
    format_currency(remaining_amount)
  end

  # Payment method label
  def payment_method_label
    PAYMENT_METHODS[payment_method] || payment_method
  end

  # Receive payment (Baixar parcela)
  def receive_payment!(amount:, payment_date: Date.current, payment_method: nil, notes: nil)
    return false unless pending? || overdue?
    return false if amount <= 0

    transaction do
      new_paid_amount = paid_amount + amount
      new_status = new_paid_amount >= net_amount ? :paid : :pending

      update!(
        paid_amount: new_paid_amount,
        payment_date: payment_date,
        payment_method: payment_method || self.payment_method,
        status: new_status,
        notes: [self.notes, notes].compact.join("\n").presence
      )

      receivable.update_status!
    end

    true
  rescue ActiveRecord::RecordInvalid
    false
  end

  # Cancel installment
  def cancel!
    return false if paid?

    update!(status: :cancelled)
    receivable.update_status!
    true
  end

  # Update to overdue if past due date
  def check_overdue!
    return unless pending?
    return unless due_date < Date.current

    update!(status: :overdue)
  end

  private

  def calculate_net_amount
    self.net_amount = gross_amount.to_d - discount_amount.to_d + addition_amount.to_d
  end

  def payment_date_required_when_paid
    return unless paid?
    return if payment_date.present?

    errors.add(:payment_date, "e obrigatoria para parcelas recebidas")
  end

  def update_receivable_status
    receivable.update_status! if saved_change_to_status? || saved_change_to_paid_amount?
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
