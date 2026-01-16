# frozen_string_literal: true

class BankTransaction < ApplicationRecord
  include CompanyScoped
  include Auditable

  # Transaction types (Tipo de Transacao)
  enum :transaction_type, {
    deposito: 0,        # Deposito/Recebimento
    saque: 1,           # Saque/Pagamento
    transferencia: 2    # Transferencia
  }

  # Transaction categories
  enum :category, {
    outros: 0,                    # Outros
    vendas: 1,                    # Vendas/Receitas
    fornecedores: 2,              # Pagamento a Fornecedores
    folha_pagamento: 3,           # Folha de Pagamento
    impostos: 4,                  # Impostos e Tributos
    despesas_operacionais: 5,     # Despesas Operacionais
    investimentos: 6,             # Investimentos
    emprestimos: 7,               # Emprestimos
    juros: 8,                     # Juros/Rendimentos
    tarifas: 9                    # Tarifas Bancarias
  }

  # Reconciliation status
  enum :reconciliation_status, {
    pendente: 0,        # Pendente de conciliacao
    conciliado: 1,      # Conciliado
    divergente: 2       # Divergente
  }, prefix: :reconciliation

  # Transaction status
  enum :status, {
    pending: 0,         # Pendente
    confirmed: 1,       # Confirmado
    cancelled: 2        # Cancelado
  }

  # Document types for transactions
  DOCUMENT_TYPES = {
    "PIX" => "PIX",
    "TED" => "TED",
    "DOC" => "DOC",
    "Boleto" => "Boleto",
    "Cheque" => "Cheque",
    "Cartao" => "Cartao",
    "Dinheiro" => "Dinheiro",
    "Debito Automatico" => "Debito Automatico",
    "Outros" => "Outros"
  }.freeze

  # Associations
  belongs_to :bank_account
  belongs_to :user
  belongs_to :entity, optional: true
  belongs_to :reconciled_by, class_name: "User", optional: true
  belongs_to :journal_entry, optional: true
  belongs_to :bank_reconciliation, optional: true

  # Validations
  validates :transaction_date, presence: true
  validates :amount, presence: true, numericality: { greater_than: 0 }
  validates :description, presence: true
  validates :transaction_number, uniqueness: { scope: :company_id }, allow_nil: true
  validates :document_type, inclusion: { in: DOCUMENT_TYPES.keys }, allow_blank: true

  # Callbacks
  before_create :assign_transaction_number
  before_save :set_competence_date
  after_save :update_bank_account_balance, if: :saved_change_to_status?

  # Scopes
  scope :ordered, -> { order(transaction_date: :desc, transaction_number: :desc) }
  scope :by_date_range, ->(start_date, end_date) { where(transaction_date: start_date..end_date) }
  scope :by_type, ->(type) { where(transaction_type: type) }
  scope :by_category, ->(category) { where(category: category) }
  scope :deposits, -> { where(transaction_type: :deposito) }
  scope :withdrawals, -> { where(transaction_type: :saque) }
  scope :transfers, -> { where(transaction_type: :transferencia) }
  scope :pending_reconciliation, -> { where(reconciliation_status: :pendente) }
  scope :reconciled, -> { where(reconciliation_status: :conciliado) }
  scope :this_month, -> { where(transaction_date: Date.current.beginning_of_month..Date.current.end_of_month) }
  scope :search, ->(term) {
    where("description LIKE ? OR counterparty_name LIKE ? OR document_number LIKE ?",
          "%#{term}%", "%#{term}%", "%#{term}%")
  }

  # Format transaction number with leading zeros
  def formatted_transaction_number
    return "-" unless transaction_number
    transaction_number.to_s.rjust(8, "0")
  end

  # Transaction type label in Portuguese
  def transaction_type_label
    {
      "deposito" => "Deposito",
      "saque" => "Saque/Pagamento",
      "transferencia" => "Transferencia"
    }[transaction_type]
  end

  # Category label in Portuguese
  def category_label
    {
      "outros" => "Outros",
      "vendas" => "Vendas/Receitas",
      "fornecedores" => "Pagamento Fornecedores",
      "folha_pagamento" => "Folha de Pagamento",
      "impostos" => "Impostos/Tributos",
      "despesas_operacionais" => "Despesas Operacionais",
      "investimentos" => "Investimentos",
      "emprestimos" => "Emprestimos",
      "juros" => "Juros/Rendimentos",
      "tarifas" => "Tarifas Bancarias"
    }[category]
  end

  # Reconciliation status label
  def reconciliation_status_label
    {
      "pendente" => "Pendente",
      "conciliado" => "Conciliado",
      "divergente" => "Divergente"
    }[reconciliation_status]
  end

  # Transaction status label
  def status_label
    {
      "pending" => "Pendente",
      "confirmed" => "Confirmado",
      "cancelled" => "Cancelado"
    }[status]
  end

  # Status color for badges
  def status_color
    {
      "pending" => "yellow",
      "confirmed" => "green",
      "cancelled" => "gray"
    }[status]
  end

  # Transaction type color
  def transaction_type_color
    {
      "deposito" => "green",
      "saque" => "red",
      "transferencia" => "blue"
    }[transaction_type]
  end

  # Reconciliation status color
  def reconciliation_status_color
    {
      "pendente" => "yellow",
      "conciliado" => "green",
      "divergente" => "red"
    }[reconciliation_status]
  end

  # Formatted amount with sign
  def formatted_amount
    prefix = deposito? ? "+" : "-"
    "#{prefix} #{format_currency(amount)}"
  end

  # Formatted amount without sign
  def formatted_amount_abs
    format_currency(amount)
  end

  # Formatted balance before
  def formatted_balance_before
    format_currency(balance_before)
  end

  # Formatted balance after
  def formatted_balance_after
    format_currency(balance_after)
  end

  # Check if transaction is a credit (increases balance)
  def credit?
    deposito? || (transferencia? && amount > 0)
  end

  # Check if transaction is a debit (decreases balance)
  def debit?
    saque? || (transferencia? && amount < 0)
  end

  # Effective amount (positive for credits, negative for debits)
  def effective_amount
    credit? ? amount : -amount
  end

  # Display counterparty info
  def counterparty_info
    if entity.present?
      entity.display_name
    elsif counterparty_name.present?
      counterparty_name
    else
      "-"
    end
  end

  # Document info
  def document_info
    return nil unless document_type.present? || document_number.present?
    parts = []
    parts << document_type if document_type.present?
    parts << document_number if document_number.present?
    parts.join(": ")
  end

  # Mark as reconciled
  def reconcile!(user)
    return false if reconciliation_conciliado?

    update!(
      reconciliation_status: :conciliado,
      reconciled_at: Time.current,
      reconciled_by: user
    )
  end

  # Mark as divergent
  def mark_divergent!
    update!(reconciliation_status: :divergente)
  end

  # Confirm transaction
  def confirm!
    return false unless pending?

    transaction do
      update!(status: :confirmed)
      calculate_and_set_balances!
    end

    true
  end

  # Cancel transaction
  def cancel!
    return false if cancelled?
    return false if reconciliation_conciliado?

    update!(status: :cancelled)
  end

  private

  def assign_transaction_number
    max_number = company.bank_transactions.unscoped.where(company: company).maximum(:transaction_number).to_i
    self.transaction_number = max_number + 1
  end

  def set_competence_date
    self.competence_date ||= transaction_date
  end

  def update_bank_account_balance
    return unless confirmed? || cancelled?

    bank_account.recalculate_balance!
  end

  def calculate_and_set_balances!
    self.balance_before = bank_account.current_balance
    self.balance_after = balance_before + effective_amount
    save!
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
