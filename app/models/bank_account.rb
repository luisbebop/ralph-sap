# frozen_string_literal: true

class BankAccount < ApplicationRecord
  include CompanyScoped
  include Auditable

  # Account types (Tipo de Conta)
  enum :account_type, {
    corrente: 0,        # Conta Corrente
    poupanca: 1,        # Poupanca
    investimento: 2     # Investimento
  }

  # PIX key types
  PIX_KEY_TYPES = {
    "cpf" => "CPF",
    "cnpj" => "CNPJ",
    "email" => "E-mail",
    "telefone" => "Telefone",
    "aleatoria" => "Chave Aleatoria"
  }.freeze

  # Brazilian bank codes (main banks)
  BRAZILIAN_BANKS = {
    "001" => "Banco do Brasil S.A.",
    "033" => "Banco Santander (Brasil) S.A.",
    "104" => "Caixa Economica Federal",
    "237" => "Banco Bradesco S.A.",
    "341" => "Itau Unibanco S.A.",
    "356" => "Banco Real S.A.",
    "389" => "Banco Mercantil do Brasil S.A.",
    "399" => "HSBC Bank Brasil S.A.",
    "422" => "Banco Safra S.A.",
    "453" => "Banco Rural S.A.",
    "633" => "Banco Rendimento S.A.",
    "652" => "Itau Unibanco Holding S.A.",
    "745" => "Banco Citibank S.A.",
    "748" => "Banco Cooperativo Sicredi S.A.",
    "756" => "Banco Cooperativo do Brasil S.A. (Bancoob)",
    "260" => "Nu Pagamentos S.A. (Nubank)",
    "077" => "Banco Inter S.A.",
    "212" => "Banco Original S.A.",
    "336" => "Banco C6 S.A.",
    "380" => "PicPay Servicos S.A.",
    "290" => "Pagseguro Internet S.A."
  }.freeze

  # Associations
  belongs_to :accounting_account, class_name: "Account", optional: true
  has_many :bank_transactions, dependent: :restrict_with_error
  has_many :bank_statements, dependent: :restrict_with_error
  has_many :bank_reconciliations, dependent: :restrict_with_error

  # Validations
  validates :bank_code, presence: true
  validates :bank_name, presence: true
  validates :agency, presence: true
  validates :account_number, presence: true
  validates :name, presence: true
  validates :opening_balance, numericality: true
  validates :current_balance, numericality: true
  validates :pix_key_type, inclusion: { in: PIX_KEY_TYPES.keys }, allow_blank: true
  validates :account_number, uniqueness: {
    scope: [:company_id, :bank_code, :agency],
    message: "ja cadastrada para este banco e agencia"
  }

  # Callbacks
  before_save :ensure_single_main_account

  # Scopes
  scope :active, -> { where(active: true) }
  scope :inactive, -> { where(active: false) }
  scope :main, -> { where(main_account: true) }
  scope :ordered, -> { order(:name) }
  scope :by_bank, ->(bank_code) { where(bank_code: bank_code) }

  # Returns full account identification
  def full_account_number
    parts = []
    parts << "Ag: #{agency}"
    parts << "-#{agency_digit}" if agency_digit.present?
    parts << " CC: #{account_number}"
    parts << "-#{account_digit}" if account_digit.present?
    parts.join
  end

  # Returns bank info line
  def bank_info
    "#{bank_code} - #{bank_name}"
  end

  # Returns display name with bank
  def display_name
    "#{name} (#{bank_code} - Ag: #{agency} CC: #{account_number})"
  end

  # Returns short display name
  def short_display_name
    "#{name} - #{account_number}"
  end

  # Account type label in Portuguese
  def account_type_label
    {
      "corrente" => "Conta Corrente",
      "poupanca" => "Poupanca",
      "investimento" => "Investimento"
    }[account_type]
  end

  # PIX key type label
  def pix_key_type_label
    PIX_KEY_TYPES[pix_key_type]
  end

  # Formatted balances
  def formatted_opening_balance
    format_currency(opening_balance)
  end

  def formatted_current_balance
    format_currency(current_balance)
  end

  # Check balance status
  def positive_balance?
    current_balance >= 0
  end

  def negative_balance?
    current_balance < 0
  end

  # Update balance from transactions
  def recalculate_balance!
    total_deposits = bank_transactions.confirmed.deposits.sum(:amount)
    total_withdrawals = bank_transactions.confirmed.withdrawals.sum(:amount)
    total_transfers_in = bank_transactions.confirmed.transfers.where("amount > 0").sum(:amount)
    total_transfers_out = bank_transactions.confirmed.transfers.where("amount < 0").sum(:amount).abs

    new_balance = opening_balance.to_d + total_deposits - total_withdrawals + total_transfers_in - total_transfers_out
    update!(current_balance: new_balance)
  end

  # Check if can be deleted
  def can_be_deleted?
    bank_transactions.empty?
  end

  # Status label
  def status_label
    active? ? "Ativa" : "Inativa"
  end

  # Status color
  def status_color
    active? ? "green" : "gray"
  end

  # Full PIX info
  def pix_info
    return nil unless pix_key.present?
    "#{pix_key_type_label}: #{pix_key}"
  end

  private

  def ensure_single_main_account
    return unless main_account? && main_account_changed?

    company.bank_accounts.where.not(id: id).update_all(main_account: false)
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
