# frozen_string_literal: true

class CreateFiscalDocuments < ActiveRecord::Migration[8.1]
  def change
    create_table :fiscal_documents do |t|
      # References
      t.references :company, null: false, foreign_key: true
      t.references :entity, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true

      # Document identification
      t.string :document_number         # NFe number from SEFAZ
      t.string :series, default: "1"    # Serie da nota (default 1)
      t.string :nfe_key                 # Chave de acesso (44 digits)
      t.integer :document_type, default: 0, null: false  # NFe, NFSe, NFCe, etc.
      t.integer :operation_type, default: 0, null: false # Entrada/Saida
      t.integer :purpose, default: 0, null: false        # Normal, Complementar, Ajuste, Devolucao

      # Status workflow
      t.integer :status, default: 0, null: false # draft, validated, sent_to_sefaz, authorized, cancelled, rejected

      # Dates
      t.datetime :issue_date            # Data de emissao
      t.datetime :departure_date        # Data de saida/entrada
      t.date :competence_date           # Data de competencia (mes/ano fiscal)

      # Nature of operation
      t.string :nature_of_operation     # Natureza da operacao (venda, devolucao, etc.)
      t.string :cfop_code               # CFOP principal da nota

      # Values
      t.decimal :total_products, precision: 15, scale: 2, default: 0
      t.decimal :total_services, precision: 15, scale: 2, default: 0
      t.decimal :total_discount, precision: 15, scale: 2, default: 0
      t.decimal :freight_amount, precision: 15, scale: 2, default: 0
      t.decimal :insurance_amount, precision: 15, scale: 2, default: 0
      t.decimal :other_expenses, precision: 15, scale: 2, default: 0
      t.decimal :total_nfe, precision: 15, scale: 2, default: 0

      # Tax totals (ICMS)
      t.decimal :icms_base, precision: 15, scale: 2, default: 0
      t.decimal :icms_amount, precision: 15, scale: 2, default: 0
      t.decimal :icms_st_base, precision: 15, scale: 2, default: 0
      t.decimal :icms_st_amount, precision: 15, scale: 2, default: 0

      # Tax totals (IPI)
      t.decimal :ipi_base, precision: 15, scale: 2, default: 0
      t.decimal :ipi_amount, precision: 15, scale: 2, default: 0

      # Tax totals (PIS/COFINS)
      t.decimal :pis_base, precision: 15, scale: 2, default: 0
      t.decimal :pis_amount, precision: 15, scale: 2, default: 0
      t.decimal :cofins_base, precision: 15, scale: 2, default: 0
      t.decimal :cofins_amount, precision: 15, scale: 2, default: 0

      # Tax totals (others)
      t.decimal :iss_base, precision: 15, scale: 2, default: 0
      t.decimal :iss_amount, precision: 15, scale: 2, default: 0
      t.decimal :ii_amount, precision: 15, scale: 2, default: 0  # Imposto de Importacao

      # Withholdings (Retencoes)
      t.decimal :irrf_amount, precision: 15, scale: 2, default: 0
      t.decimal :csll_amount, precision: 15, scale: 2, default: 0
      t.decimal :inss_amount, precision: 15, scale: 2, default: 0
      t.decimal :pis_withholding, precision: 15, scale: 2, default: 0
      t.decimal :cofins_withholding, precision: 15, scale: 2, default: 0

      # Transport
      t.integer :freight_mode, default: 9      # 0=Emitente, 1=Destinatario, 2=Terceiros, 9=Sem frete
      t.string :transporter_name
      t.string :transporter_document           # CNPJ/CPF
      t.string :transporter_state_registration # IE
      t.string :vehicle_plate
      t.string :vehicle_state
      t.decimal :gross_weight, precision: 15, scale: 3, default: 0
      t.decimal :net_weight, precision: 15, scale: 3, default: 0
      t.integer :volume_quantity, default: 0
      t.string :volume_species               # Caixa, Unidade, etc.
      t.string :volume_brand
      t.string :volume_numbering

      # Payment info
      t.integer :payment_indicator, default: 0  # 0=Vista, 1=Prazo, 2=Outros
      t.integer :payment_method, default: 1     # 01=Dinheiro, 02=Cheque, 03=Cartao, etc.

      # SEFAZ response data
      t.string :protocol_number              # Protocolo de autorizacao
      t.datetime :authorization_date         # Data/hora autorizacao
      t.string :digest_value                 # Digest do XML assinado
      t.string :sefaz_status_code            # cStat do retorno
      t.string :sefaz_status_message         # xMotivo do retorno

      # Cancellation data
      t.datetime :cancelled_at
      t.integer :cancelled_by_id
      t.string :cancellation_protocol
      t.text :cancellation_reason

      # XML storage
      t.text :xml_content                    # XML gerado (sem assinatura)
      t.text :xml_signed                     # XML assinado
      t.text :xml_authorized                 # XML autorizado (com protocolo)
      t.text :xml_cancellation               # XML de cancelamento

      # Additional info
      t.text :additional_info                # Informacoes complementares
      t.text :fiscal_info                    # Informacoes de interesse do fisco
      t.text :notes                          # Observacoes internas

      # Receivable/Payable link
      t.references :receivable, foreign_key: true, null: true
      t.references :payable, foreign_key: true, null: true

      t.timestamps
    end

    # Indexes (entity_id, receivable_id, payable_id indexes are auto-created by references)
    add_index :fiscal_documents, [:company_id, :nfe_key], unique: true, where: "nfe_key IS NOT NULL"
    add_index :fiscal_documents, [:company_id, :document_number, :series], name: "idx_fiscal_docs_number_series"
    add_index :fiscal_documents, [:company_id, :status]
    add_index :fiscal_documents, [:company_id, :document_type]
    add_index :fiscal_documents, [:company_id, :issue_date]
    add_index :fiscal_documents, :protocol_number
    add_foreign_key :fiscal_documents, :users, column: :cancelled_by_id
  end
end
