# frozen_string_literal: true

class Budget < ApplicationRecord
  include CompanyScoped
  include Auditable

  # Override PaperTrail's version method to access our version column
  # PaperTrail adds a `version` method that conflicts with our `version` attribute
  def version
    read_attribute(:version)
  end

  def version=(value)
    write_attribute(:version, value)
  end

  # Status workflow (Fluxo de Status do Orcamento)
  enum :status, {
    draft: 0,       # Rascunho - pode ser editado
    submitted: 1,   # Enviado para aprovacao
    approved: 2,    # Aprovado - pode ser usado para comparativos
    rejected: 3,    # Rejeitado - precisa de revisao
    locked: 4       # Bloqueado - nao pode ser alterado
  }

  # Associations
  belongs_to :created_by, class_name: "User", optional: true
  belongs_to :approved_by, class_name: "User", optional: true
  has_many :budget_items, dependent: :destroy

  # Nested attributes for budget items
  accepts_nested_attributes_for :budget_items, allow_destroy: true,
    reject_if: proc { |attrs| attrs["account_id"].blank? }

  # Validations
  validates :name, presence: true
  validates :year, presence: true,
    numericality: { only_integer: true, greater_than: 2000, less_than: 2100 }
  validates :version, presence: true
  validates :year, uniqueness: { scope: [:company_id, :version],
    message: "ja existe um orcamento para este ano e versao" }
  validate :rejection_reason_required_when_rejected

  # Scopes
  scope :ordered, -> { order(year: :desc, version: :desc) }
  scope :for_year, ->(year) { where(year: year) }
  scope :active_budgets, -> { where(status: [:approved, :locked]) }
  scope :editable, -> { where(status: [:draft, :rejected]) }
  scope :pending_approval, -> { where(status: :submitted) }

  # Callbacks
  before_save :calculate_totals

  # Month names in Portuguese
  MONTHS = %w[january february march april may june july august september october november december].freeze
  MONTH_NAMES_PT = {
    "january" => "Janeiro",
    "february" => "Fevereiro",
    "march" => "Marco",
    "april" => "Abril",
    "may" => "Maio",
    "june" => "Junho",
    "july" => "Julho",
    "august" => "Agosto",
    "september" => "Setembro",
    "october" => "Outubro",
    "november" => "Novembro",
    "december" => "Dezembro"
  }.freeze

  # Returns status label in Portuguese
  def status_label
    {
      "draft" => "Rascunho",
      "submitted" => "Enviado",
      "approved" => "Aprovado",
      "rejected" => "Rejeitado",
      "locked" => "Bloqueado"
    }[status]
  end

  # Returns status CSS color class
  def status_color
    {
      "draft" => "gray",
      "submitted" => "yellow",
      "approved" => "green",
      "rejected" => "red",
      "locked" => "blue"
    }[status]
  end

  # Check if budget can be edited
  def editable?
    draft? || rejected?
  end

  # Check if budget can be submitted for approval
  def can_submit?
    draft? || rejected?
  end

  # Check if budget can be approved
  def can_approve?
    submitted?
  end

  # Check if budget can be rejected
  def can_reject?
    submitted?
  end

  # Check if budget can be locked
  def can_lock?
    approved?
  end

  # Check if budget can be unlocked
  def can_unlock?
    locked?
  end

  # Submit for approval
  def submit!
    return false unless can_submit?

    update!(status: :submitted, submitted_at: Time.current)
  end

  # Approve budget
  def approve!(user)
    return false unless can_approve?

    update!(
      status: :approved,
      approved_by: user,
      approved_at: Time.current,
      rejection_reason: nil
    )
  end

  # Reject budget
  def reject!(reason)
    return false unless can_reject?

    update!(
      status: :rejected,
      rejected_at: Time.current,
      rejection_reason: reason
    )
  end

  # Lock budget (prevent further changes)
  def lock!
    return false unless can_lock?

    update!(status: :locked, locked_at: Time.current)
  end

  # Unlock budget (allow changes again)
  def unlock!
    return false unless can_unlock?

    update!(status: :approved, locked_at: nil)
  end

  # Display name with year and version
  def display_name
    "#{name} - #{year} (v#{version})"
  end

  # Calculate totals from items
  def calculate_totals
    revenue_items = budget_items.joins(:account).where(accounts: { account_type: :revenue })
    expense_items = budget_items.joins(:account).where(accounts: { account_type: :expense })
    cost_items = budget_items.joins(:account).where(accounts: { account_type: :cost })

    self.total_revenue = revenue_items.sum(:annual_total)
    self.total_expense = expense_items.sum(:annual_total)
    self.total_cost = cost_items.sum(:annual_total)
    self.net_result = total_revenue - total_expense - total_cost
  end

  # Recalculate and save totals
  def recalculate_totals!
    calculate_totals
    save!
  end

  # Get budget amount for a specific month (1-12)
  def month_total(month_number)
    month_name = MONTHS[month_number - 1]
    budget_items.sum(month_name)
  end

  # Get revenue for a specific month (1-12)
  def revenue_for_month(month_number)
    month_name = MONTHS[month_number - 1]
    budget_items.joins(:account)
                .where(accounts: { account_type: :revenue })
                .sum(month_name)
  end

  # Get expense for a specific month (1-12)
  def expense_for_month(month_number)
    month_name = MONTHS[month_number - 1]
    budget_items.joins(:account)
                .where(accounts: { account_type: :expense })
                .sum(month_name)
  end

  # Get cost for a specific month (1-12)
  def cost_for_month(month_number)
    month_name = MONTHS[month_number - 1]
    budget_items.joins(:account)
                .where(accounts: { account_type: :cost })
                .sum(month_name)
  end

  # Get net result for a specific month (1-12)
  def net_result_for_month(month_number)
    revenue_for_month(month_number) - expense_for_month(month_number) - cost_for_month(month_number)
  end

  # Formatted amounts
  def formatted_total_revenue
    format_currency(total_revenue)
  end

  def formatted_total_expense
    format_currency(total_expense)
  end

  def formatted_total_cost
    format_currency(total_cost)
  end

  def formatted_net_result
    format_currency(net_result)
  end

  # Check if result is profit or loss
  def profit?
    net_result > 0
  end

  def loss?
    net_result < 0
  end

  private

  def rejection_reason_required_when_rejected
    if rejected? && rejection_reason.blank?
      errors.add(:rejection_reason, "e obrigatorio quando o orcamento e rejeitado")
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
