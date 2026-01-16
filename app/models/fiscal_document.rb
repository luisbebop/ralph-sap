# frozen_string_literal: true

class FiscalDocument < ApplicationRecord
  include CompanyScoped
  include Auditable

  # Document types (Tipo de Documento Fiscal)
  enum :document_type, {
    nfe: 0,      # Nota Fiscal Eletronica (modelo 55)
    nfce: 1,     # Nota Fiscal de Consumidor Eletronica (modelo 65)
    nfse: 2,     # Nota Fiscal de Servicos Eletronica
    cte: 3,      # Conhecimento de Transporte Eletronico
    mdfe: 4      # Manifesto de Documentos Fiscais
  }

  # Operation types (Entrada/Saida)
  enum :operation_type, {
    incoming: 0, # Entrada
    outgoing: 1  # Saida
  }, prefix: :operation

  # Purpose (Finalidade de Emissao)
  enum :purpose, {
    normal: 0,        # NFe normal
    complementary: 1, # NFe complementar
    adjustment: 2,    # NFe de ajuste
    return: 3         # NFe de devolucao
  }, prefix: :purpose

  # Status workflow
  enum :status, {
    draft: 0,           # Rascunho
    validated: 1,       # Validado (pronto para envio)
    sent_to_sefaz: 2,   # Enviado para SEFAZ
    authorized: 3,      # Autorizado
    cancelled: 4,       # Cancelado
    rejected: 5,        # Rejeitado
    denied: 6           # Denegado (uso nao autorizado)
  }

  # Freight modes (Modalidade de Frete)
  FREIGHT_MODES = {
    0 => "Por conta do Emitente",
    1 => "Por conta do Destinatario",
    2 => "Por conta de Terceiros",
    3 => "Proprio por conta do Remetente",
    4 => "Proprio por conta do Destinatario",
    9 => "Sem Frete"
  }.freeze

  # Payment indicators (Indicador de Pagamento)
  PAYMENT_INDICATORS = {
    0 => "Pagamento a Vista",
    1 => "Pagamento a Prazo",
    2 => "Outros"
  }.freeze

  # Payment methods (Meio de Pagamento)
  PAYMENT_METHODS = {
    1 => "Dinheiro",
    2 => "Cheque",
    3 => "Cartao de Credito",
    4 => "Cartao de Debito",
    5 => "Credito Loja",
    10 => "Vale Alimentacao",
    11 => "Vale Refeicao",
    12 => "Vale Presente",
    13 => "Vale Combustivel",
    14 => "Duplicata Mercantil",
    15 => "Boleto Bancario",
    16 => "Deposito Bancario",
    17 => "PIX",
    18 => "Transferencia",
    19 => "Programa Fidelidade",
    90 => "Sem Pagamento",
    99 => "Outros"
  }.freeze

  # Associations
  belongs_to :entity
  belongs_to :user
  belongs_to :cancelled_by, class_name: "User", optional: true
  belongs_to :receivable, optional: true
  belongs_to :payable, optional: true

  has_many :items, class_name: "FiscalDocumentItem", dependent: :destroy
  accepts_nested_attributes_for :items, allow_destroy: true, reject_if: :all_blank

  # Validations
  validates :entity, presence: true
  validates :user, presence: true
  validates :series, presence: true
  validates :issue_date, presence: true
  validates :nature_of_operation, presence: true
  validates :nfe_key, uniqueness: { scope: :company_id }, allow_nil: true
  validates :nfe_key, length: { is: 44 }, allow_nil: true
  validate :nfe_key_format, if: -> { nfe_key.present? }
  validate :entity_type_matches_operation

  # Callbacks
  before_validation :set_defaults, on: :create
  before_save :calculate_totals

  # Scopes
  scope :ordered, -> { order(issue_date: :desc, id: :desc) }
  scope :by_status, ->(status) { where(status: status) }
  scope :by_type, ->(type) { where(document_type: type) }
  scope :by_operation, ->(op) { where(operation_type: op) }
  scope :by_entity, ->(entity_id) { where(entity_id: entity_id) }
  scope :by_date_range, ->(start_date, end_date) { where(issue_date: start_date.beginning_of_day..end_date.end_of_day) }
  scope :pending_authorization, -> { where(status: [ :draft, :validated, :sent_to_sefaz ]) }
  scope :sales, -> { outgoing.where(operation_type: :outgoing) }
  scope :purchases, -> { incoming.where(operation_type: :incoming) }

  # Status labels in Portuguese
  def status_label
    {
      "draft" => "Rascunho",
      "validated" => "Validado",
      "sent_to_sefaz" => "Enviado",
      "authorized" => "Autorizado",
      "cancelled" => "Cancelado",
      "rejected" => "Rejeitado",
      "denied" => "Denegado"
    }[status]
  end

  # Status badge color
  def status_color
    {
      "draft" => "gray",
      "validated" => "yellow",
      "sent_to_sefaz" => "blue",
      "authorized" => "green",
      "cancelled" => "red",
      "rejected" => "red",
      "denied" => "red"
    }[status]
  end

  # Document type label
  def document_type_label
    {
      "nfe" => "NF-e",
      "nfce" => "NFC-e",
      "nfse" => "NFS-e",
      "cte" => "CT-e",
      "mdfe" => "MDF-e"
    }[document_type]
  end

  # Operation type label
  def operation_type_label
    operation_incoming? ? "Entrada" : "Saida"
  end

  # Purpose label
  def purpose_label
    {
      "normal" => "Normal",
      "complementary" => "Complementar",
      "adjustment" => "Ajuste",
      "return" => "Devolucao"
    }[purpose]
  end

  # Freight mode label
  def freight_mode_label
    FREIGHT_MODES[freight_mode] || "Nao informado"
  end

  # Payment indicator label
  def payment_indicator_label
    PAYMENT_INDICATORS[payment_indicator] || "Outros"
  end

  # Payment method label
  def payment_method_label
    PAYMENT_METHODS[payment_method] || "Outros"
  end

  # Formatted document number
  def formatted_document_number
    return "-" unless document_number.present?
    document_number.to_s.rjust(9, "0")
  end

  # Full document identification
  def full_document_number
    "#{formatted_document_number}/#{series}"
  end

  # Formatted NFe key (with separators for readability)
  def formatted_nfe_key
    return "-" unless nfe_key.present?
    nfe_key.scan(/.{4}/).join(" ")
  end

  # Short NFe key (first and last 8 digits)
  def short_nfe_key
    return "-" unless nfe_key.present?
    "#{nfe_key[0..7]}...#{nfe_key[-8..]}"
  end

  # Display name for listings
  def display_name
    "#{document_type_label} #{full_document_number}"
  end

  # Short identification
  def short_identification
    "#{display_name} - #{entity.display_name}"
  end

  # Can be edited?
  def editable?
    draft? || validated? || rejected?
  end

  # Can be sent to SEFAZ?
  def can_send_to_sefaz?
    (draft? || validated? || rejected?) && items.any?
  end

  # Can be cancelled?
  def can_cancel?
    authorized? && !cancelled?
  end

  # Total taxes
  def total_taxes
    icms_amount.to_d + icms_st_amount.to_d + ipi_amount.to_d +
      pis_amount.to_d + cofins_amount.to_d + iss_amount.to_d + ii_amount.to_d
  end

  # Total withholdings
  def total_withholdings
    irrf_amount.to_d + csll_amount.to_d + inss_amount.to_d +
      pis_withholding.to_d + cofins_withholding.to_d
  end

  # Formatted currency amounts
  def formatted_total_products
    format_currency(total_products)
  end

  def formatted_total_services
    format_currency(total_services)
  end

  def formatted_total_nfe
    format_currency(total_nfe)
  end

  def formatted_total_taxes
    format_currency(total_taxes)
  end

  def formatted_total_withholdings
    format_currency(total_withholdings)
  end

  def formatted_icms_amount
    format_currency(icms_amount)
  end

  def formatted_ipi_amount
    format_currency(ipi_amount)
  end

  def formatted_pis_amount
    format_currency(pis_amount)
  end

  def formatted_cofins_amount
    format_currency(cofins_amount)
  end

  # Validate the document
  def validate!
    return false unless draft? || rejected?
    return false if items.empty?

    calculate_totals
    update!(status: :validated)
  end

  # Mark as sent to SEFAZ
  def mark_as_sent!
    return false unless validated?
    update!(status: :sent_to_sefaz)
  end

  # Authorize with SEFAZ response
  def authorize!(protocol:, authorization_date:, status_code:, status_message:, xml_authorized: nil)
    update!(
      status: :authorized,
      protocol_number: protocol,
      authorization_date: authorization_date,
      sefaz_status_code: status_code,
      sefaz_status_message: status_message,
      xml_authorized: xml_authorized
    )
  end

  # Reject with SEFAZ response
  def reject!(status_code:, status_message:)
    update!(
      status: :rejected,
      sefaz_status_code: status_code,
      sefaz_status_message: status_message
    )
  end

  # Cancel the document
  def cancel!(user:, reason:, protocol: nil)
    return false unless can_cancel?

    update!(
      status: :cancelled,
      cancelled_at: Time.current,
      cancelled_by: user,
      cancellation_reason: reason,
      cancellation_protocol: protocol
    )
  end

  # Generate NFe key (Chave de Acesso)
  def generate_nfe_key
    return nfe_key if nfe_key.present?

    # Structure: cUF + AAMM + CNPJ + mod + serie + nNF + tpEmis + cNF + cDV
    cuf = state_code                           # 2 digits - UF code
    aamm = issue_date.strftime("%y%m")         # 4 digits - Year/Month
    cnpj = company.cnpj.gsub(/\D/, "")         # 14 digits - CNPJ
    mod = document_model                        # 2 digits - Model (55 or 65)
    serie = series.to_s.rjust(3, "0")          # 3 digits - Series
    nnf = document_number.to_s.rjust(9, "0")   # 9 digits - Document number
    tp_emis = "1"                               # 1 digit - Emission type (1=Normal)
    cnf = SecureRandom.random_number(99999999).to_s.rjust(8, "0") # 8 digits - Random code

    # Calculate check digit (DV)
    base_key = "#{cuf}#{aamm}#{cnpj}#{mod}#{serie}#{nnf}#{tp_emis}#{cnf}"
    cdv = calculate_check_digit(base_key)

    self.nfe_key = "#{base_key}#{cdv}"
  end

  private

  def set_defaults
    self.series ||= "1"
    self.issue_date ||= Time.current
    self.freight_mode ||= 9
    self.payment_indicator ||= 0
    self.payment_method ||= 1
  end

  def calculate_totals
    self.total_products = items.sum { |i| i.total_value.to_d - (i.iss_amount.to_d > 0 ? i.total_value.to_d : 0) }
    self.total_services = items.sum { |i| i.iss_amount.to_d > 0 ? i.total_value.to_d : 0 }

    # Calculate tax totals
    self.icms_base = items.sum(&:icms_base)
    self.icms_amount = items.sum(&:icms_amount)
    self.icms_st_base = items.sum(&:icms_st_base)
    self.icms_st_amount = items.sum(&:icms_st_amount)
    self.ipi_base = items.sum(&:ipi_base)
    self.ipi_amount = items.sum(&:ipi_amount)
    self.pis_base = items.sum(&:pis_base)
    self.pis_amount = items.sum(&:pis_amount)
    self.cofins_base = items.sum(&:cofins_base)
    self.cofins_amount = items.sum(&:cofins_amount)
    self.iss_base = items.sum(&:iss_base)
    self.iss_amount = items.sum(&:iss_amount)

    # Calculate total NFe
    self.total_nfe = total_products.to_d + total_services.to_d +
                     freight_amount.to_d + insurance_amount.to_d +
                     other_expenses.to_d + icms_st_amount.to_d + ipi_amount.to_d -
                     total_discount.to_d
  end

  def nfe_key_format
    return if nfe_key.blank?
    return if nfe_key.match?(/^\d{44}$/)
    errors.add(:nfe_key, "deve conter exatamente 44 digitos numericos")
  end

  def entity_type_matches_operation
    return unless entity.present?

    if operation_outgoing? && !entity.is_customer?
      errors.add(:entity, "deve ser um cliente para operacoes de saida")
    elsif operation_incoming? && !entity.is_supplier?
      errors.add(:entity, "deve ser um fornecedor para operacoes de entrada")
    end
  end

  # Get state code (UF) from company
  def state_code
    state_codes = {
      "AC" => "12", "AL" => "27", "AM" => "13", "AP" => "16",
      "BA" => "29", "CE" => "23", "DF" => "53", "ES" => "32",
      "GO" => "52", "MA" => "21", "MG" => "31", "MS" => "50",
      "MT" => "51", "PA" => "15", "PB" => "25", "PE" => "26",
      "PI" => "22", "PR" => "41", "RJ" => "33", "RN" => "24",
      "RO" => "11", "RR" => "14", "RS" => "43", "SC" => "42",
      "SE" => "28", "SP" => "35", "TO" => "17"
    }
    state_codes[company.state] || "35" # Default to SP
  end

  # Get document model
  def document_model
    case document_type
    when "nfe" then "55"
    when "nfce" then "65"
    when "nfse" then "99"
    when "cte" then "57"
    when "mdfe" then "58"
    else "55"
    end
  end

  # Calculate NFe key check digit (modulo 11)
  def calculate_check_digit(base_key)
    weights = [ 2, 3, 4, 5, 6, 7, 8, 9 ]
    sum = 0

    base_key.reverse.chars.each_with_index do |char, index|
      sum += char.to_i * weights[index % 8]
    end

    remainder = sum % 11
    remainder < 2 ? 0 : 11 - remainder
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
