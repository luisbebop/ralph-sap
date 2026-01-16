# frozen_string_literal: true

class CreateFiscalDocumentItems < ActiveRecord::Migration[8.1]
  def change
    create_table :fiscal_document_items do |t|
      # References
      t.references :fiscal_document, null: false, foreign_key: true
      t.references :company, null: false, foreign_key: true

      # Item identification
      t.integer :item_number, null: false       # Numero do item na nota
      t.string :product_code                     # Codigo do produto/servico
      t.string :product_description, null: false # Descricao do produto/servico
      t.string :ean_code                         # Codigo de barras (GTIN)
      t.string :ean_tax_code                     # GTIN tributavel

      # Classification codes
      t.string :ncm_code                         # NCM - 8 digitos
      t.string :cest_code                        # CEST - 7 digitos (substituicao tributaria)
      t.string :cfop_code, null: false           # CFOP - 4 digitos
      t.string :unit_of_measure                  # Unidade comercial (UN, KG, L, etc.)
      t.string :tax_unit_of_measure              # Unidade tributavel

      # Quantities and values
      t.decimal :quantity, precision: 15, scale: 4, null: false
      t.decimal :unit_price, precision: 15, scale: 10, null: false
      t.decimal :total_value, precision: 15, scale: 2, null: false
      t.decimal :tax_quantity, precision: 15, scale: 4              # Quantidade tributavel
      t.decimal :tax_unit_price, precision: 15, scale: 10           # Valor unitario tributavel

      # Discounts and additions
      t.decimal :discount_value, precision: 15, scale: 2, default: 0
      t.decimal :freight_value, precision: 15, scale: 2, default: 0
      t.decimal :insurance_value, precision: 15, scale: 2, default: 0
      t.decimal :other_expenses, precision: 15, scale: 2, default: 0

      # ICMS - Imposto sobre Circulacao de Mercadorias e Servicos
      t.string :icms_origin                      # Origem da mercadoria (0=Nacional, 1=Estrangeira-direta, etc.)
      t.string :icms_cst                         # CST ICMS (00, 10, 20, 30, 40, 41, 50, 51, 60, 70, 90)
      t.string :icms_csosn                       # CSOSN (Simples Nacional)
      t.integer :icms_modality                   # Modalidade BC (0=MVA, 1=Pauta, 2=Preco Tabelado, 3=Valor Operacao)
      t.decimal :icms_reduction, precision: 5, scale: 2, default: 0       # % Reducao BC
      t.decimal :icms_base, precision: 15, scale: 2, default: 0           # Base de calculo
      t.decimal :icms_rate, precision: 5, scale: 2, default: 0            # Aliquota
      t.decimal :icms_amount, precision: 15, scale: 2, default: 0         # Valor do ICMS
      t.decimal :icms_fcp_base, precision: 15, scale: 2, default: 0       # Base FCP
      t.decimal :icms_fcp_rate, precision: 5, scale: 2, default: 0        # Aliquota FCP
      t.decimal :icms_fcp_amount, precision: 15, scale: 2, default: 0     # Valor FCP

      # ICMS-ST (Substituicao Tributaria)
      t.integer :icms_st_modality                # Modalidade BC ST
      t.decimal :icms_st_mva, precision: 5, scale: 2, default: 0          # % MVA
      t.decimal :icms_st_reduction, precision: 5, scale: 2, default: 0    # % Reducao BC ST
      t.decimal :icms_st_base, precision: 15, scale: 2, default: 0        # Base ST
      t.decimal :icms_st_rate, precision: 5, scale: 2, default: 0         # Aliquota ST
      t.decimal :icms_st_amount, precision: 15, scale: 2, default: 0      # Valor ICMS ST
      t.decimal :icms_st_fcp_base, precision: 15, scale: 2, default: 0    # Base FCP ST
      t.decimal :icms_st_fcp_rate, precision: 5, scale: 2, default: 0     # Aliquota FCP ST
      t.decimal :icms_st_fcp_amount, precision: 15, scale: 2, default: 0  # Valor FCP ST

      # IPI - Imposto sobre Produtos Industrializados
      t.string :ipi_cst                          # CST IPI
      t.string :ipi_cnpj_producer                # CNPJ do produtor
      t.string :ipi_seal_code                    # Codigo do selo
      t.integer :ipi_seal_quantity               # Quantidade de selo
      t.string :ipi_legal_framework              # Enquadramento legal
      t.decimal :ipi_base, precision: 15, scale: 2, default: 0
      t.decimal :ipi_rate, precision: 5, scale: 2, default: 0
      t.decimal :ipi_amount, precision: 15, scale: 2, default: 0
      t.decimal :ipi_quantity, precision: 15, scale: 4                    # Quantidade (pauta)
      t.decimal :ipi_unit_value, precision: 15, scale: 4                  # Valor por unidade (pauta)

      # PIS - Programa de Integracao Social
      t.string :pis_cst                          # CST PIS (01, 02, 03, 04, 05, 06, 07, 08, 09, 49, 50-75, 99)
      t.decimal :pis_base, precision: 15, scale: 2, default: 0
      t.decimal :pis_rate, precision: 5, scale: 4, default: 0
      t.decimal :pis_amount, precision: 15, scale: 2, default: 0
      t.decimal :pis_quantity, precision: 15, scale: 4                    # Quantidade (aliquota especifica)
      t.decimal :pis_unit_value, precision: 15, scale: 4                  # Valor por unidade

      # COFINS - Contribuicao para o Financiamento da Seguridade Social
      t.string :cofins_cst                       # CST COFINS
      t.decimal :cofins_base, precision: 15, scale: 2, default: 0
      t.decimal :cofins_rate, precision: 5, scale: 4, default: 0
      t.decimal :cofins_amount, precision: 15, scale: 2, default: 0
      t.decimal :cofins_quantity, precision: 15, scale: 4
      t.decimal :cofins_unit_value, precision: 15, scale: 4

      # II - Imposto de Importacao
      t.decimal :ii_base, precision: 15, scale: 2, default: 0
      t.decimal :ii_customs_expenses, precision: 15, scale: 2, default: 0
      t.decimal :ii_iof, precision: 15, scale: 2, default: 0
      t.decimal :ii_amount, precision: 15, scale: 2, default: 0

      # ISS - Imposto Sobre Servicos (NFSe)
      t.string :service_list_code                # Codigo do servico (LC 116)
      t.string :municipality_code                # Codigo IBGE do municipio
      t.string :municipality_incidence           # Municipio de incidencia
      t.decimal :iss_base, precision: 15, scale: 2, default: 0
      t.decimal :iss_rate, precision: 5, scale: 2, default: 0
      t.decimal :iss_amount, precision: 15, scale: 2, default: 0
      t.boolean :iss_withheld, default: false

      # Additional item info
      t.string :additional_info                  # Informacoes adicionais do item
      t.string :order_number                     # Numero do pedido de compra
      t.integer :order_item_number               # Item do pedido

      t.timestamps
    end

    # Indexes
    add_index :fiscal_document_items, [:fiscal_document_id, :item_number], unique: true, name: "idx_fiscal_items_doc_number"
    add_index :fiscal_document_items, [:company_id, :product_code], name: "idx_fiscal_items_product"
    add_index :fiscal_document_items, :ncm_code
    add_index :fiscal_document_items, :cfop_code
  end
end
