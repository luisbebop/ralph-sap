# frozen_string_literal: true

class Entity < ApplicationRecord
  include CompanyScoped
  include Auditable

  # Entity types (Tipo de Entidade)
  enum :entity_type, {
    customer: 0,         # Cliente
    supplier: 1,         # Fornecedor
    both: 2              # Cliente e Fornecedor
  }

  # Document types (Tipo de Documento)
  enum :document_type, {
    cpf: 0,              # Pessoa Fisica
    cnpj: 1              # Pessoa Juridica
  }

  # Bank account types
  enum :bank_account_type, {
    conta_corrente: 0,   # Conta Corrente
    poupanca: 1          # Poupanca
  }

  # ICMS contributor status
  ICMS_CONTRIBUTOR_OPTIONS = {
    1 => "Contribuinte ICMS",
    2 => "Nao Contribuinte",
    9 => "Isento de IE"
  }.freeze

  # Validations
  validates :name, presence: true
  validates :document_number, presence: true
  validates :document_number, uniqueness: { scope: :company_id, message: "ja cadastrado" }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validates :state, length: { is: 2 }, allow_blank: true
  validates :icms_contributor, inclusion: { in: [1, 2, 9] }, allow_nil: true
  validate :document_number_valid

  # Callbacks
  before_validation :normalize_document_number

  # Scopes
  scope :active, -> { where(active: true) }
  scope :inactive, -> { where(active: false) }
  scope :customers, -> { where(entity_type: [:customer, :both]) }
  scope :suppliers, -> { where(entity_type: [:supplier, :both]) }
  scope :customers_only, -> { where(entity_type: :customer) }
  scope :suppliers_only, -> { where(entity_type: :supplier) }
  scope :ordered, -> { order(:name) }
  scope :search_by_name, ->(term) { where("name ILIKE ? OR trade_name ILIKE ?", "%#{term}%", "%#{term}%") }
  scope :search_by_document, ->(term) { where("document_number LIKE ?", "%#{term.gsub(/\D/, "")}%") }

  # Returns formatted document (CPF or CNPJ)
  def formatted_document
    return nil unless document_number.present?

    cleaned = document_number.to_s.gsub(/\D/, "")

    if cpf?
      return document_number unless cleaned.length == 11
      "#{cleaned[0..2]}.#{cleaned[3..5]}.#{cleaned[6..8]}-#{cleaned[9..10]}"
    else
      return document_number unless cleaned.length == 14
      "#{cleaned[0..1]}.#{cleaned[2..4]}.#{cleaned[5..7]}/#{cleaned[8..11]}-#{cleaned[12..13]}"
    end
  end

  # Returns display name (trade_name or name)
  def display_name
    trade_name.presence || name
  end

  # Full name with document type indicator
  def full_identification
    type_label = cpf? ? "PF" : "PJ"
    "#{name} (#{type_label}: #{formatted_document})"
  end

  # Returns full address as string
  def full_address
    parts = []
    parts << "#{street}, #{number}" if street.present?
    parts << complement if complement.present?
    parts << neighborhood if neighborhood.present?
    parts << "#{city} - #{state}" if city.present?
    parts << zip_code if zip_code.present?
    parts.join(", ")
  end

  # Entity type label in Portuguese
  def entity_type_label
    {
      "customer" => "Cliente",
      "supplier" => "Fornecedor",
      "both" => "Cliente/Fornecedor"
    }[entity_type]
  end

  # Document type label
  def document_type_label
    cpf? ? "CPF (Pessoa Fisica)" : "CNPJ (Pessoa Juridica)"
  end

  # Short document type label
  def document_type_short
    cpf? ? "PF" : "PJ"
  end

  # ICMS contributor label
  def icms_contributor_label
    ICMS_CONTRIBUTOR_OPTIONS[icms_contributor] || "-"
  end

  # Bank account type label
  def bank_account_type_label
    {
      "conta_corrente" => "Conta Corrente",
      "poupanca" => "Poupanca"
    }[bank_account_type]
  end

  # Formatted credit limit
  def formatted_credit_limit
    return "R$ 0,00" if credit_limit.nil? || credit_limit.zero?
    "R$ #{format_brazilian_number(credit_limit)}"
  end

  # Check if entity is a customer (customer or both)
  def is_customer?
    customer? || both?
  end

  # Check if entity is a supplier (supplier or both)
  def is_supplier?
    supplier? || both?
  end

  # Full bank info for display
  def bank_info
    return nil unless bank_code.present? || bank_agency.present?
    parts = []
    parts << "Banco: #{bank_code} - #{bank_name}" if bank_code.present?
    parts << "Ag: #{bank_agency}" if bank_agency.present?
    parts << "CC: #{bank_account}" if bank_account.present?
    parts.join(" | ")
  end

  private

  def normalize_document_number
    self.document_number = document_number.to_s.gsub(/\D/, "") if document_number.present?
  end

  def document_number_valid
    return unless document_number.present?

    if cpf?
      errors.add(:document_number, "CPF invalido") unless valid_cpf?(document_number)
    else
      errors.add(:document_number, "CNPJ invalido") unless valid_cnpj?(document_number)
    end
  end

  def valid_cpf?(cpf)
    cpf = cpf.to_s.gsub(/\D/, "")
    return false if cpf.length != 11
    return false if cpf.chars.uniq.length == 1

    # Calculate first verification digit
    sum = 0
    9.times { |i| sum += cpf[i].to_i * (10 - i) }
    d1 = (sum * 10 % 11) % 10

    # Calculate second verification digit
    sum = 0
    10.times { |i| sum += cpf[i].to_i * (11 - i) }
    d2 = (sum * 10 % 11) % 10

    cpf[9].to_i == d1 && cpf[10].to_i == d2
  end

  def valid_cnpj?(cnpj)
    cnpj = cnpj.to_s.gsub(/\D/, "")
    return false if cnpj.length != 14
    return false if cnpj.chars.uniq.length == 1

    # Calculate first verification digit
    weights1 = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]
    sum = 0
    12.times { |i| sum += cnpj[i].to_i * weights1[i] }
    d1 = sum % 11
    d1 = d1 < 2 ? 0 : 11 - d1

    # Calculate second verification digit
    weights2 = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]
    sum = 0
    13.times { |i| sum += cnpj[i].to_i * weights2[i] }
    d2 = sum % 11
    d2 = d2 < 2 ? 0 : 11 - d2

    cnpj[12].to_i == d1 && cnpj[13].to_i == d2
  end

  def format_brazilian_number(number)
    return "0,00" if number.nil?
    parts = format("%.2f", number).split(".")
    integer_part = parts[0].reverse.gsub(/(\d{3})(?=\d)/, '\\1.').reverse
    "#{integer_part},#{parts[1]}"
  end
end
