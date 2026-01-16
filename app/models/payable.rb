# frozen_string_literal: true

class Payable < ApplicationRecord
  include CompanyScoped
  include Auditable

  # Status (Situacao da Conta a Pagar)
  enum :status, {
    pending: 0,     # A Pagar
    partial: 1,     # Parcialmente Pago
    paid: 2,        # Pago/Quitado
    cancelled: 3,   # Cancelado
    overdue: 4      # Vencido
  }

  # Document types (Tipo de Documento de Origem)
  DOCUMENT_TYPES = {
    "NFe" => "Nota Fiscal Eletronica",
    "NFSe" => "Nota Fiscal de Servicos",
    "Contrato" => "Contrato",
    "Boleto" => "Boleto",
    "Fatura" => "Fatura",
    "Duplicata" => "Duplicata",
    "Recibo" => "Recibo",
    "Outros" => "Outros"
  }.freeze

  # Associations
  belongs_to :entity
  belongs_to :user
  belongs_to :expense_account, class_name: "Account", optional: true
  belongs_to :payable_account, class_name: "Account", optional: true

  has_many :installments, class_name: "PayableInstallment", dependent: :destroy
  accepts_nested_attributes_for :installments, allow_destroy: true, reject_if: :all_blank

  # Validations
  validates :entity, presence: true
  validates :gross_amount, presence: true, numericality: { greater_than: 0 }
  validates :issue_date, presence: true
  validates :due_date, presence: true
  validates :installment_count, presence: true, numericality: { greater_than: 0, less_than_or_equal_to: 120 }
  validates :installment_interval, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :payable_number, uniqueness: { scope: :company_id }, allow_nil: true
  validates :document_type, inclusion: { in: DOCUMENT_TYPES.keys }, allow_blank: true
  validate :entity_must_be_supplier

  # Callbacks
  before_validation :calculate_net_amount
  before_create :assign_payable_number

  # Scopes
  scope :ordered, -> { order(due_date: :asc, payable_number: :desc) }
  scope :by_status, ->(status) { where(status: status) }
  scope :by_entity, ->(entity_id) { where(entity_id: entity_id) }
  scope :by_date_range, ->(start_date, end_date) { where(due_date: start_date..end_date) }
  scope :overdue_pending, -> { pending.where("due_date < ?", Date.current) }
  scope :due_today, -> { pending.where(due_date: Date.current) }
  scope :due_this_week, -> { pending.where(due_date: Date.current..Date.current.end_of_week) }
  scope :due_this_month, -> { pending.where(due_date: Date.current..Date.current.end_of_month) }

  # Status labels in Portuguese
  def status_label
    {
      "pending" => "A Pagar",
      "partial" => "Parcial",
      "paid" => "Quitado",
      "cancelled" => "Cancelado",
      "overdue" => "Vencido"
    }[status]
  end

  # Status badge color
  def status_color
    {
      "pending" => "yellow",
      "partial" => "blue",
      "paid" => "green",
      "cancelled" => "gray",
      "overdue" => "red"
    }[status]
  end

  # Format payable number with leading zeros
  def formatted_payable_number
    return "-" unless payable_number
    payable_number.to_s.rjust(8, "0")
  end

  # Total tax withholdings (Retencoes)
  def total_withholdings
    irrf_amount.to_d + pis_amount.to_d + cofins_amount.to_d +
      csll_amount.to_d + iss_amount.to_d + inss_amount.to_d
  end

  # Total taxes (including product taxes)
  def total_taxes
    total_withholdings + ipi_amount.to_d + icms_amount.to_d
  end

  # Calculate total paid amount from installments
  def total_paid
    installments.sum(:paid_amount)
  end

  # Calculate remaining balance
  def remaining_balance
    net_amount.to_d - total_paid
  end

  # Check if fully paid
  def fully_paid?
    remaining_balance <= 0
  end

  # Check if overdue
  def is_overdue?
    pending? && due_date < Date.current
  end

  # Days until due (or days overdue if negative)
  def days_until_due
    (due_date - Date.current).to_i
  end

  # Update status based on installments
  def update_status!
    return if cancelled?

    total_paid_amount = total_paid
    if total_paid_amount >= net_amount
      update!(status: :paid)
    elsif total_paid_amount > 0
      update!(status: :partial)
    elsif due_date < Date.current
      update!(status: :overdue)
    else
      update!(status: :pending)
    end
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

  def formatted_total_paid
    format_currency(total_paid)
  end

  def formatted_remaining_balance
    format_currency(remaining_balance)
  end

  def formatted_total_withholdings
    format_currency(total_withholdings)
  end

  def formatted_total_taxes
    format_currency(total_taxes)
  end

  # Document type label
  def document_type_label
    DOCUMENT_TYPES[document_type] || document_type
  end

  # Display description
  def display_description
    description.presence || "Conta a Pagar ##{formatted_payable_number}"
  end

  # Short identification for listings
  def short_identification
    "#{formatted_payable_number} - #{entity.display_name}"
  end

  # Number of pending installments
  def pending_installments_count
    installments.pending.count + installments.overdue.count
  end

  # Number of paid installments
  def paid_installments_count
    installments.paid.count
  end

  # Generate installments based on configuration
  def generate_installments!
    return false if installments.any?

    installment_value = (net_amount / installment_count).round(2)
    remainder = net_amount - (installment_value * installment_count)

    transaction do
      installment_count.times do |i|
        installment_due_date = due_date + (i * installment_interval.days)
        amount = installment_value
        # Add remainder to last installment
        amount += remainder if i == installment_count - 1

        installments.create!(
          company: company,
          installment_number: i + 1,
          gross_amount: amount,
          net_amount: amount,
          due_date: installment_due_date,
          status: :pending
        )
      end
    end

    true
  rescue ActiveRecord::RecordInvalid
    false
  end

  # Cancel payable and all installments
  def cancel!
    return false if paid? || partial?

    transaction do
      installments.update_all(status: :cancelled)
      update!(status: :cancelled)
    end

    true
  end

  private

  def calculate_net_amount
    self.net_amount = gross_amount.to_d - discount_amount.to_d +
                      addition_amount.to_d - total_withholdings
  end

  def assign_payable_number
    max_number = company.payables.unscoped.where(company: company).maximum(:payable_number).to_i
    self.payable_number = max_number + 1
  end

  def entity_must_be_supplier
    return unless entity.present?
    return if entity.is_supplier?

    errors.add(:entity, "deve ser um fornecedor")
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
