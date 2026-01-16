# frozen_string_literal: true

class Company < ApplicationRecord
  has_paper_trail

  # Tax regimes (Regimes Tributários)
  enum :tax_regime, {
    simples_nacional: 0,
    lucro_presumido: 1,
    lucro_real: 2
  }

  # NFe environment (Ambiente NFe)
  enum :nfe_environment, {
    homologacao: 0, # Homologacao (testing)
    producao: 1     # Producao (production)
  }, prefix: :nfe

  # Associations
  has_many :users, dependent: :nullify
  has_many :accounts, dependent: :destroy
  has_many :journal_entries, dependent: :destroy
  has_many :ledger_entries, dependent: :destroy
  has_many :cost_centers, dependent: :destroy
  has_many :entities, dependent: :destroy
  has_many :receivables, dependent: :destroy
  has_many :receivable_installments, dependent: :destroy
  has_many :payables, dependent: :destroy
  has_many :payable_installments, dependent: :destroy
  has_many :bank_accounts, dependent: :destroy
  has_many :bank_transactions, dependent: :destroy
  has_many :bank_statements, dependent: :destroy
  has_many :bank_reconciliations, dependent: :destroy
  has_many :budgets, dependent: :destroy
  has_many :budget_items, dependent: :destroy
  has_many :fiscal_documents, dependent: :destroy
  has_many :fiscal_document_items, dependent: :destroy

  # Validations
  validates :name, presence: true
  validates :cnpj, presence: true, uniqueness: true
  validate :cnpj_valid, if: -> { cnpj.present? }
  validates :state, length: { is: 2 }, allow_blank: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true

  # Scopes
  scope :active, -> { where(active: true) }

  # Callbacks
  before_validation :normalize_cnpj

  # Returns formatted CNPJ (XX.XXX.XXX/XXXX-XX)
  def formatted_cnpj
    return nil unless cnpj.present?

    cleaned = cnpj.to_s.gsub(/\D/, "")
    return cnpj unless cleaned.length == 14

    "#{cleaned[0..1]}.#{cleaned[2..4]}.#{cleaned[5..7]}/#{cleaned[8..11]}-#{cleaned[12..13]}"
  end

  # Returns display name (trade_name or name)
  def display_name
    trade_name.presence || name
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

  # Returns tax regime label in Portuguese
  def tax_regime_label
    {
      "simples_nacional" => "Simples Nacional",
      "lucro_presumido" => "Lucro Presumido",
      "lucro_real" => "Lucro Real"
    }[tax_regime]
  end

  # Check if certificate is valid
  def certificate_valid?
    certificate_data.present? &&
      certificate_expires_at.present? &&
      certificate_expires_at > Time.current
  end

  # NFe environment label in Portuguese
  def nfe_environment_label
    {
      "homologacao" => "Homologacao (Testes)",
      "producao" => "Producao"
    }[nfe_environment]
  end

  # Check if using production NFe environment
  def nfe_production?
    nfe_producao?
  end

  private

  def normalize_cnpj
    self.cnpj = cnpj.to_s.gsub(/\D/, "") if cnpj.present?
  end

  def cnpj_valid
    return if valid_cnpj?(cnpj)

    errors.add(:cnpj, "invalido")
  end

  def valid_cnpj?(cnpj)
    cnpj = cnpj.to_s.gsub(/\D/, "")
    return false if cnpj.length != 14
    return false if cnpj.chars.uniq.length == 1

    # Calculate first verification digit
    weights1 = [ 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2 ]
    sum = 0
    12.times { |i| sum += cnpj[i].to_i * weights1[i] }
    d1 = sum % 11
    d1 = d1 < 2 ? 0 : 11 - d1

    # Calculate second verification digit
    weights2 = [ 6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2 ]
    sum = 0
    13.times { |i| sum += cnpj[i].to_i * weights2[i] }
    d2 = sum % 11
    d2 = d2 < 2 ? 0 : 11 - d2

    cnpj[12].to_i == d1 && cnpj[13].to_i == d2
  end
end
