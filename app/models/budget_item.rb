# frozen_string_literal: true

class BudgetItem < ApplicationRecord
  include CompanyScoped

  # Associations
  belongs_to :budget
  belongs_to :account
  belongs_to :cost_center, optional: true

  # Validations
  validates :account_id, presence: true
  validates :account_id, uniqueness: {
    scope: [:budget_id, :cost_center_id],
    message: "ja existe um item para esta conta e centro de custo"
  }
  validate :account_must_be_analytical
  validate :account_must_be_active
  validate :amounts_must_be_non_negative

  # Scopes
  scope :active, -> { where(active: true) }
  scope :ordered, -> { joins(:account).order("accounts.code") }
  scope :by_account_type, ->(type) { joins(:account).where(accounts: { account_type: type }) }
  scope :revenue_items, -> { by_account_type(:revenue) }
  scope :expense_items, -> { by_account_type(:expense) }
  scope :cost_items, -> { by_account_type(:cost) }
  scope :with_cost_center, -> { where.not(cost_center_id: nil) }
  scope :without_cost_center, -> { where(cost_center_id: nil) }

  # Callbacks
  before_save :calculate_annual_total

  # Month field names
  MONTHS = %w[january february march april may june july august september october november december].freeze

  # Month names in Portuguese
  MONTH_NAMES_PT = {
    "january" => "Jan",
    "february" => "Fev",
    "march" => "Mar",
    "april" => "Abr",
    "may" => "Mai",
    "june" => "Jun",
    "july" => "Jul",
    "august" => "Ago",
    "september" => "Set",
    "october" => "Out",
    "november" => "Nov",
    "december" => "Dez"
  }.freeze

  MONTH_FULL_NAMES_PT = {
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

  # Returns the display name (account code + name)
  def display_name
    if cost_center.present?
      "#{account.full_name} - #{cost_center.full_name}"
    else
      account.full_name
    end
  end

  # Get amount for a specific month (1-12 or month name)
  def month_amount(month)
    month_name = month.is_a?(Integer) ? MONTHS[month - 1] : month.to_s.downcase
    send(month_name) || 0
  end

  # Set amount for a specific month (1-12 or month name)
  def set_month_amount(month, amount)
    month_name = month.is_a?(Integer) ? MONTHS[month - 1] : month.to_s.downcase
    send("#{month_name}=", amount)
  end

  # Get formatted amount for a specific month
  def formatted_month_amount(month)
    format_currency(month_amount(month))
  end

  # Get formatted annual total
  def formatted_annual_total
    format_currency(annual_total)
  end

  # Calculate annual total from monthly amounts
  def calculate_annual_total
    self.annual_total = MONTHS.sum { |month| send(month).to_d }
  end

  # Recalculate annual total and save
  def recalculate!
    calculate_annual_total
    save!
  end

  # Check if item has any budget values
  def has_values?
    annual_total.to_d > 0
  end

  # Check if item has values for a specific month
  def has_value_for_month?(month)
    month_amount(month).to_d > 0
  end

  # Distribute annual amount evenly across all months
  def distribute_evenly!(total_amount)
    monthly_amount = (total_amount.to_d / 12).round(2)
    remainder = total_amount.to_d - (monthly_amount * 12)

    MONTHS.each_with_index do |month, index|
      amount = monthly_amount
      # Add remainder to last month
      amount += remainder if index == 11
      set_month_amount(month, amount)
    end

    calculate_annual_total
    save!
  end

  # Distribute based on weights (array of 12 percentages)
  def distribute_by_weights!(total_amount, weights)
    raise ArgumentError, "Weights must have 12 elements" unless weights.length == 12

    MONTHS.each_with_index do |month, index|
      amount = (total_amount.to_d * weights[index].to_d / 100).round(2)
      set_month_amount(month, amount)
    end

    calculate_annual_total
    save!
  end

  # Copy amounts from another budget item
  def copy_from!(other_item)
    MONTHS.each do |month|
      set_month_amount(month, other_item.month_amount(month))
    end
    calculate_annual_total
    save!
  end

  # Apply percentage increase to all months
  def apply_percentage!(percentage)
    multiplier = 1 + (percentage.to_d / 100)
    MONTHS.each do |month|
      current = month_amount(month)
      set_month_amount(month, (current * multiplier).round(2))
    end
    calculate_annual_total
    save!
  end

  # Get account type (revenue, expense, cost)
  def account_type
    account&.account_type
  end

  # Check if this is a revenue item
  def revenue?
    account_type == "revenue"
  end

  # Check if this is an expense item
  def expense?
    account_type == "expense"
  end

  # Check if this is a cost item
  def cost?
    account_type == "cost"
  end

  # Returns monthly amounts as hash
  def monthly_amounts
    MONTHS.each_with_object({}) do |month, hash|
      hash[month] = month_amount(month)
    end
  end

  # Returns monthly amounts as array (for charts)
  def monthly_amounts_array
    MONTHS.map { |month| month_amount(month) }
  end

  private

  def account_must_be_analytical
    return unless account.present? && !account.analytical?

    errors.add(:account, "deve ser uma conta analitica")
  end

  def account_must_be_active
    return unless account.present? && !account.active?

    errors.add(:account, "deve ser uma conta ativa")
  end

  def amounts_must_be_non_negative
    MONTHS.each do |month|
      value = send(month)
      if value.present? && value < 0
        errors.add(month.to_sym, "nao pode ser negativo")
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
