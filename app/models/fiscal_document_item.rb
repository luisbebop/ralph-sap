# frozen_string_literal: true

class FiscalDocumentItem < ApplicationRecord
  include CompanyScoped

  # ICMS Origin (Origem da mercadoria)
  ICMS_ORIGINS = {
    "0" => "Nacional",
    "1" => "Estrangeira - Importacao Direta",
    "2" => "Estrangeira - Adquirida no Mercado Interno",
    "3" => "Nacional - Conteudo Importacao > 40%",
    "4" => "Nacional - Processos Produtivos Basicos",
    "5" => "Nacional - Conteudo Importacao <= 40%",
    "6" => "Estrangeira - Importacao Direta (sem similar nacional)",
    "7" => "Estrangeira - Mercado Interno (sem similar nacional)",
    "8" => "Nacional - Conteudo Importacao > 70%"
  }.freeze

  # ICMS CST (Codigo de Situacao Tributaria) - Regime Normal
  ICMS_CST = {
    "00" => "Tributada integralmente",
    "10" => "Tributada com ST",
    "20" => "Com reducao de base",
    "30" => "Isenta com ST",
    "40" => "Isenta",
    "41" => "Nao tributada",
    "50" => "Suspensao",
    "51" => "Diferimento",
    "60" => "ICMS cobrado anteriormente por ST",
    "70" => "Com reducao e ST",
    "90" => "Outros"
  }.freeze

  # ICMS CSOSN (Simples Nacional)
  ICMS_CSOSN = {
    "101" => "Tributada com permissao de credito",
    "102" => "Tributada sem permissao de credito",
    "103" => "Isencao do ICMS para faixa de receita bruta",
    "201" => "Tributada com permissao de credito e ST",
    "202" => "Tributada sem permissao de credito e ST",
    "203" => "Isencao do ICMS para faixa de receita bruta e ST",
    "300" => "Imune",
    "400" => "Nao tributada",
    "500" => "ICMS cobrado anteriormente por ST",
    "900" => "Outros"
  }.freeze

  # IPI CST
  IPI_CST = {
    "00" => "Entrada com recuperacao de credito",
    "01" => "Entrada tributada com aliquota zero",
    "02" => "Entrada isenta",
    "03" => "Entrada nao-tributada",
    "04" => "Entrada imune",
    "05" => "Entrada com suspensao",
    "49" => "Outras entradas",
    "50" => "Saida tributada",
    "51" => "Saida tributada com aliquota zero",
    "52" => "Saida isenta",
    "53" => "Saida nao-tributada",
    "54" => "Saida imune",
    "55" => "Saida com suspensao",
    "99" => "Outras saidas"
  }.freeze

  # PIS/COFINS CST
  PIS_COFINS_CST = {
    "01" => "Operacao Tributavel (BC = Valor Operacao Aliq Normal)",
    "02" => "Operacao Tributavel (BC = Valor Operacao Aliq Diferenciada)",
    "03" => "Operacao Tributavel (BC = Quantidade Vendida x Aliq por Unidade)",
    "04" => "Operacao Tributavel Monofasica - Revenda Aliquota Zero",
    "05" => "Operacao Tributavel por Substituicao Tributaria",
    "06" => "Operacao Tributavel Aliquota Zero",
    "07" => "Operacao Isenta da Contribuicao",
    "08" => "Operacao sem Incidencia da Contribuicao",
    "09" => "Operacao com Suspensao da Contribuicao",
    "49" => "Outras Operacoes de Saida",
    "50" => "Operacao com Direito a Credito - Vinculada Exclusivamente a Receita Tributada",
    "51" => "Operacao com Direito a Credito - Vinculada Exclusivamente a Receita Nao Tributada",
    "52" => "Operacao com Direito a Credito - Vinculada a Receitas Tributadas e Nao Tributadas",
    "53" => "Operacao com Direito a Credito - Vinculada a Receita de Exportacao",
    "54" => "Operacao com Direito a Credito - Vinculada a Receitas Tributadas e de Exportacao",
    "55" => "Operacao com Direito a Credito - Vinculada a Receitas Nao Tributadas e de Exportacao",
    "56" => "Operacao com Direito a Credito - Vinculada a Receitas Tributadas, Nao Tributadas e de Exportacao",
    "60" => "Credito Presumido - Vinculada Exclusivamente a Receita Tributada",
    "61" => "Credito Presumido - Vinculada Exclusivamente a Receita Nao Tributada",
    "62" => "Credito Presumido - Vinculada a Receitas Tributadas e Nao Tributadas",
    "63" => "Credito Presumido - Vinculada a Receita de Exportacao",
    "64" => "Credito Presumido - Vinculada a Receitas Tributadas e de Exportacao",
    "65" => "Credito Presumido - Vinculada a Receitas Nao Tributadas e de Exportacao",
    "66" => "Credito Presumido - Vinculada a Receitas Tributadas, Nao Tributadas e de Exportacao",
    "67" => "Credito Presumido - Outras Operacoes",
    "70" => "Operacao de Aquisicao sem Direito a Credito",
    "71" => "Operacao de Aquisicao com Isencao",
    "72" => "Operacao de Aquisicao com Suspensao",
    "73" => "Operacao de Aquisicao a Aliquota Zero",
    "74" => "Operacao de Aquisicao sem Incidencia da Contribuicao",
    "75" => "Operacao de Aquisicao por Substituicao Tributaria",
    "98" => "Outras Operacoes de Entrada",
    "99" => "Outras Operacoes"
  }.freeze

  # Common units of measure
  UNITS_OF_MEASURE = {
    "UN" => "Unidade",
    "PC" => "Peca",
    "KG" => "Quilograma",
    "G" => "Grama",
    "L" => "Litro",
    "ML" => "Mililitro",
    "M" => "Metro",
    "M2" => "Metro Quadrado",
    "M3" => "Metro Cubico",
    "CX" => "Caixa",
    "FD" => "Fardo",
    "PAR" => "Par",
    "DZ" => "Duzia",
    "CT" => "Cartela",
    "JG" => "Jogo",
    "KT" => "Kit",
    "PT" => "Pacote",
    "RL" => "Rolo",
    "SC" => "Saco",
    "TON" => "Tonelada"
  }.freeze

  # Associations
  belongs_to :fiscal_document

  # Validations
  validates :item_number, presence: true, numericality: { greater_than: 0 }
  validates :item_number, uniqueness: { scope: :fiscal_document_id }
  validates :product_description, presence: true
  validates :cfop_code, presence: true, format: { with: /\A\d{4}\z/, message: "deve ter 4 digitos" }
  validates :ncm_code, format: { with: /\A\d{8}\z/, message: "deve ter 8 digitos" }, allow_blank: true
  validates :quantity, presence: true, numericality: { greater_than: 0 }
  validates :unit_price, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :total_value, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :icms_origin, inclusion: { in: ICMS_ORIGINS.keys }, allow_blank: true
  validates :icms_cst, inclusion: { in: ICMS_CST.keys }, allow_blank: true
  validates :icms_csosn, inclusion: { in: ICMS_CSOSN.keys }, allow_blank: true
  validates :pis_cst, inclusion: { in: PIS_COFINS_CST.keys }, allow_blank: true
  validates :cofins_cst, inclusion: { in: PIS_COFINS_CST.keys }, allow_blank: true

  # Callbacks
  before_validation :set_defaults, on: :create
  before_validation :calculate_total_value, if: -> { quantity.present? && unit_price.present? }
  before_save :calculate_taxes

  # Scopes
  scope :ordered, -> { order(item_number: :asc) }
  scope :by_product, ->(code) { where(product_code: code) }
  scope :by_ncm, ->(ncm) { where(ncm_code: ncm) }
  scope :by_cfop, ->(cfop) { where(cfop_code: cfop) }

  # ICMS Origin label
  def icms_origin_label
    ICMS_ORIGINS[icms_origin] || icms_origin
  end

  # ICMS CST label
  def icms_cst_label
    ICMS_CST[icms_cst] || icms_cst
  end

  # ICMS CSOSN label
  def icms_csosn_label
    ICMS_CSOSN[icms_csosn] || icms_csosn
  end

  # IPI CST label
  def ipi_cst_label
    IPI_CST[ipi_cst] || ipi_cst
  end

  # PIS CST label
  def pis_cst_label
    PIS_COFINS_CST[pis_cst] || pis_cst
  end

  # COFINS CST label
  def cofins_cst_label
    PIS_COFINS_CST[cofins_cst] || cofins_cst
  end

  # Unit label
  def unit_of_measure_label
    UNITS_OF_MEASURE[unit_of_measure] || unit_of_measure
  end

  # Display name
  def display_name
    "#{item_number}. #{product_description}"
  end

  # Short product description (for listings)
  def short_description
    product_description.truncate(50)
  end

  # Formatted NCM code (with dots)
  def formatted_ncm
    return "-" unless ncm_code.present?
    "#{ncm_code[0..3]}.#{ncm_code[4..5]}.#{ncm_code[6..7]}"
  end

  # Total taxes for this item
  def total_taxes
    icms_amount.to_d + icms_st_amount.to_d + ipi_amount.to_d +
      pis_amount.to_d + cofins_amount.to_d + ii_amount.to_d + iss_amount.to_d
  end

  # Formatted currency amounts
  def formatted_unit_price
    format_currency(unit_price, 4)
  end

  def formatted_total_value
    format_currency(total_value)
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

  def formatted_total_taxes
    format_currency(total_taxes)
  end

  # Is this item a service?
  def service?
    iss_amount.to_d > 0 || cfop_code.to_s.match?(/^[5679]\d{3}$/)
  end

  # Is this item a product?
  def product?
    !service?
  end

  private

  def set_defaults
    self.icms_origin ||= "0"
    self.unit_of_measure ||= "UN"
    self.tax_unit_of_measure ||= unit_of_measure
    self.tax_quantity ||= quantity
    self.tax_unit_price ||= unit_price
  end

  def calculate_total_value
    self.total_value = (quantity * unit_price).round(2)
  end

  def calculate_taxes
    calculate_icms
    calculate_pis
    calculate_cofins
    calculate_ipi
  end

  def calculate_icms
    return if icms_cst.blank? && icms_csosn.blank?

    # Taxable ICMS situations
    taxable_cst = %w[00 10 20 70 90]
    taxable_csosn = %w[101 201 900]

    if (icms_cst.present? && taxable_cst.include?(icms_cst)) ||
       (icms_csosn.present? && taxable_csosn.include?(icms_csosn))

      base = total_value.to_d - discount_value.to_d + freight_value.to_d +
             insurance_value.to_d + other_expenses.to_d + ipi_amount.to_d

      # Apply reduction if applicable
      if icms_reduction.to_d > 0
        base = base * (1 - icms_reduction.to_d / 100)
      end

      self.icms_base = base.round(2)
      self.icms_amount = (icms_base * icms_rate.to_d / 100).round(2)
    else
      self.icms_base = 0
      self.icms_amount = 0
    end
  end

  def calculate_pis
    return if pis_cst.blank?

    # Taxable PIS situations
    taxable_cst = %w[01 02]

    if taxable_cst.include?(pis_cst)
      self.pis_base = total_value.to_d - discount_value.to_d
      self.pis_amount = (pis_base * pis_rate.to_d / 100).round(2)
    else
      self.pis_base = 0
      self.pis_amount = 0
    end
  end

  def calculate_cofins
    return if cofins_cst.blank?

    # Taxable COFINS situations
    taxable_cst = %w[01 02]

    if taxable_cst.include?(cofins_cst)
      self.cofins_base = total_value.to_d - discount_value.to_d
      self.cofins_amount = (cofins_base * cofins_rate.to_d / 100).round(2)
    else
      self.cofins_base = 0
      self.cofins_amount = 0
    end
  end

  def calculate_ipi
    return if ipi_cst.blank?

    # Taxable IPI situations
    taxable_cst = %w[00 50]

    if taxable_cst.include?(ipi_cst)
      self.ipi_base = total_value.to_d - discount_value.to_d
      self.ipi_amount = (ipi_base * ipi_rate.to_d / 100).round(2)
    else
      self.ipi_base = 0
      self.ipi_amount = 0
    end
  end

  def format_currency(value, precision = 2)
    ActionController::Base.helpers.number_to_currency(
      value || 0,
      unit: "R$ ",
      separator: ",",
      delimiter: ".",
      precision: precision
    )
  end
end
