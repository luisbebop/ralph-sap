# frozen_string_literal: true

class CostCenter < ApplicationRecord
  include CompanyScoped
  include Auditable

  # Classification level (Centro de Custo structure)
  # 1 = Synthetic/Group (aggregates children, no direct allocations)
  # 2 = Analytical (can receive cost allocations)
  enum :classification_level, {
    synthetic: 1,
    analytical: 2
  }

  # Associations
  belongs_to :parent, class_name: "CostCenter", optional: true
  has_many :children, class_name: "CostCenter", foreign_key: :parent_id, dependent: :restrict_with_error
  has_many :journal_entry_lines, dependent: :restrict_with_error
  has_many :ledger_entries, dependent: :restrict_with_error

  # Validations
  validates :code, presence: true
  validates :code, uniqueness: { scope: :company_id, message: "ja existe nesta empresa" }
  validates :name, presence: true
  validates :classification_level, presence: true

  # Custom validations
  validate :parent_must_be_synthetic, if: -> { parent.present? }
  validate :analytical_must_allow_allocation

  # Scopes
  scope :active, -> { where(active: true) }
  scope :inactive, -> { where(active: false) }
  scope :synthetic_only, -> { where(classification_level: :synthetic) }
  scope :analytical_only, -> { where(classification_level: :analytical) }
  scope :allows_allocation, -> { where(allows_allocation: true) }
  scope :ordered, -> { order(:code) }
  scope :roots, -> { where(parent_id: nil) }

  # Callbacks
  before_validation :set_allows_allocation_from_level

  # Returns the full hierarchical name with code
  def full_name
    "#{code} - #{name}"
  end

  # Returns classification level label in Portuguese
  def classification_level_label
    {
      "synthetic" => "Sintetico (Grupo)",
      "analytical" => "Analitico"
    }[classification_level]
  end

  # Check if cost center is synthetic (group)
  def synthetic?
    classification_level == "synthetic"
  end

  # Check if cost center is analytical
  def analytical?
    classification_level == "analytical"
  end

  # Returns all ancestors (parent, grandparent, etc.)
  def ancestors
    result = []
    current = parent
    while current
      result << current
      current = current.parent
    end
    result.reverse
  end

  # Returns all descendants (children, grandchildren, etc.)
  def descendants
    result = []
    children.each do |child|
      result << child
      result.concat(child.descendants)
    end
    result
  end

  # Returns the depth level based on hierarchy
  def depth
    ancestors.count
  end

  # Check if this cost center can be a parent of another
  def can_be_parent?
    synthetic? && active?
  end

  # Returns formatted budget amount with Brazilian currency
  def formatted_budget
    format_currency(budget_amount)
  end

  # Returns formatted current balance with Brazilian currency
  def formatted_balance
    format_currency(current_balance)
  end

  # Calculate total balance including children
  def total_balance
    if synthetic?
      children.sum { |child| child.total_balance }
    else
      current_balance
    end
  end

  # Returns formatted total balance with Brazilian currency
  def formatted_total_balance
    format_currency(total_balance)
  end

  # Budget utilization percentage
  def budget_utilization
    return 0 if budget_amount.to_d.zero?
    (current_balance.to_d / budget_amount.to_d * 100).round(2)
  end

  # Check if over budget
  def over_budget?
    budget_amount.to_d > 0 && current_balance.to_d > budget_amount.to_d
  end

  private

  def set_allows_allocation_from_level
    # Only analytical cost centers can receive allocations
    self.allows_allocation = analytical? if allows_allocation.nil? || classification_level_changed?
  end

  def parent_must_be_synthetic
    return if parent.synthetic?

    errors.add(:parent, "deve ser um centro de custo sintetico (grupo)")
  end

  def analytical_must_allow_allocation
    return unless analytical? && !allows_allocation

    errors.add(:allows_allocation, "deve ser habilitado para centros de custo analiticos")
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
