# frozen_string_literal: true

class Account < ApplicationRecord
  include CompanyScoped
  include Auditable

  # Account types (Tipos de Conta - Brazilian CPC/IFRS structure)
  # 1 ATIVO (Assets)
  # 2 PASSIVO (Liabilities)
  # 2.03 PATRIMÔNIO LÍQUIDO (Equity) - treated as liability in double-entry
  # 3 RECEITAS (Revenue)
  # 4 CUSTOS (Costs - CPV/CMV/CSP)
  # 5 DESPESAS (Expenses)
  enum :account_type, {
    asset: 0,       # ATIVO
    liability: 1,   # PASSIVO
    equity: 2,      # PATRIMÔNIO LÍQUIDO
    revenue: 3,     # RECEITAS
    cost: 4,        # CUSTOS (CPV/CMV/CSP)
    expense: 5      # DESPESAS
  }

  # Account nature (for double-entry bookkeeping)
  enum :nature, {
    debit: 0,   # Normal balance is debit (increases with debits)
    credit: 1   # Normal balance is credit (increases with credits)
  }

  # Classification level
  # 1 = Synthetic Group (e.g., "1 - ATIVO")
  # 2 = Synthetic Subgroup (e.g., "1.01 - ATIVO CIRCULANTE")
  # 3 = Analytical (can receive entries) (e.g., "1.01.01.001 - Caixa Geral")
  enum :classification_level, {
    synthetic_group: 1,
    synthetic_subgroup: 2,
    analytical: 3
  }

  # Associations
  belongs_to :parent, class_name: "Account", optional: true
  has_many :children, class_name: "Account", foreign_key: :parent_id, dependent: :restrict_with_error
  has_many :journal_entry_lines, dependent: :restrict_with_error
  has_many :ledger_entries, dependent: :restrict_with_error

  # Validations
  validates :code, presence: true
  validates :code, uniqueness: { scope: :company_id, message: "já existe nesta empresa" }
  validates :name, presence: true
  validates :account_type, presence: true
  validates :nature, presence: true
  validates :classification_level, presence: true

  # Custom validations
  validate :parent_must_be_synthetic, if: -> { parent.present? }
  validate :analytical_must_allow_entries
  validate :code_format_valid

  # Scopes
  scope :active, -> { where(active: true) }
  scope :inactive, -> { where(active: false) }
  scope :synthetic, -> { where(classification_level: [:synthetic_group, :synthetic_subgroup]) }
  scope :analytical, -> { where(classification_level: :analytical) }
  scope :allows_entries, -> { where(allows_entries: true) }
  scope :ordered, -> { order(:code) }
  scope :roots, -> { where(parent_id: nil) }

  # Scopes by account type
  scope :assets, -> { where(account_type: :asset) }
  scope :liabilities, -> { where(account_type: :liability) }
  scope :equity, -> { where(account_type: :equity) }
  scope :revenues, -> { where(account_type: :revenue) }
  scope :costs, -> { where(account_type: :cost) }
  scope :expenses, -> { where(account_type: :expense) }

  # Balance sheet accounts (Patrimoniais)
  scope :balance_sheet, -> { where(account_type: [:asset, :liability, :equity]) }

  # Income statement accounts (Resultado)
  scope :income_statement, -> { where(account_type: [:revenue, :cost, :expense]) }

  # Callbacks
  before_validation :set_nature_from_type, on: :create
  before_validation :set_allows_entries_from_level

  # Returns the full hierarchical name with code
  def full_name
    "#{code} - #{name}"
  end

  # Returns account type label in Portuguese
  def account_type_label
    {
      "asset" => "Ativo",
      "liability" => "Passivo",
      "equity" => "Patrimônio Líquido",
      "revenue" => "Receita",
      "cost" => "Custo",
      "expense" => "Despesa"
    }[account_type]
  end

  # Returns nature label in Portuguese
  def nature_label
    {
      "debit" => "Devedora",
      "credit" => "Credora"
    }[nature]
  end

  # Returns classification level label in Portuguese
  def classification_level_label
    {
      "synthetic_group" => "Sintetica (Grupo)",
      "synthetic_subgroup" => "Sintetica (Subgrupo)",
      "analytical" => "Analitica"
    }[classification_level]
  end

  # Check if account is synthetic (group or subgroup)
  def synthetic?
    synthetic_group? || synthetic_subgroup?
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

  # Returns the depth level based on code structure
  def depth
    code.count(".")
  end

  # Check if this account can be a parent of another account
  def can_be_parent?
    synthetic? && active?
  end

  # Returns formatted balance with Brazilian currency
  def formatted_balance
    ActionController::Base.helpers.number_to_currency(
      current_balance,
      unit: "R$ ",
      separator: ",",
      delimiter: ".",
      precision: 2
    )
  end

  # Returns the first digit of the code (account class)
  def account_class
    code.first
  end

  private

  def set_nature_from_type
    return if nature.present?

    # Brazilian accounting: Assets, Costs, Expenses are debit nature
    # Liabilities, Equity, Revenues are credit nature
    self.nature = case account_type
    when "asset", "cost", "expense"
                    "debit"
    when "liability", "equity", "revenue"
                    "credit"
    else
                    "debit"
    end
  end

  def set_allows_entries_from_level
    # Only analytical accounts can receive journal entries
    self.allows_entries = analytical? if allows_entries.nil? || classification_level_changed?
  end

  def parent_must_be_synthetic
    return if parent.synthetic?

    errors.add(:parent, "deve ser uma conta sintética (grupo ou subgrupo)")
  end

  def analytical_must_allow_entries
    return unless analytical? && !allows_entries

    errors.add(:allows_entries, "deve ser habilitado para contas analíticas")
  end

  def code_format_valid
    return if code.blank?

    # Code must start with a digit and contain only digits and dots
    unless code.match?(/\A\d+(\.\d+)*\z/)
      errors.add(:code, "formato inválido (use apenas números separados por ponto, ex: 1.01.001)")
    end
  end
end
