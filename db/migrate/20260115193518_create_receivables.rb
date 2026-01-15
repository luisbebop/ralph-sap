# frozen_string_literal: true

class CreateReceivables < ActiveRecord::Migration[8.1]
  def change
    # Receivables (Contas a Receber)
    create_table :receivables do |t|
      t.references :company, null: false, foreign_key: true, index: true
      t.references :entity, null: false, foreign_key: true, index: true
      t.references :user, null: false, foreign_key: true, index: true

      # Document info (Documento de Origem)
      t.string :document_type                    # NFe, NFSe, Contrato, Boleto, Outros
      t.string :document_number
      t.date :document_date

      # Receivable identification
      t.string :receivable_number                # Auto-generated sequence
      t.text :description                        # Descricao/Historico

      # Values
      t.decimal :gross_amount, precision: 15, scale: 2, default: 0      # Valor Bruto
      t.decimal :discount_amount, precision: 15, scale: 2, default: 0   # Desconto
      t.decimal :addition_amount, precision: 15, scale: 2, default: 0   # Acrescimo (juros, multa)
      t.decimal :net_amount, precision: 15, scale: 2, default: 0        # Valor Liquido

      # Tax withholdings (Retencoes - para servicos)
      t.decimal :irrf_amount, precision: 15, scale: 2, default: 0       # IRRF Retido
      t.decimal :pis_amount, precision: 15, scale: 2, default: 0        # PIS Retido
      t.decimal :cofins_amount, precision: 15, scale: 2, default: 0     # COFINS Retido
      t.decimal :csll_amount, precision: 15, scale: 2, default: 0       # CSLL Retido
      t.decimal :iss_amount, precision: 15, scale: 2, default: 0        # ISS Retido
      t.decimal :inss_amount, precision: 15, scale: 2, default: 0       # INSS Retido

      # Dates
      t.date :issue_date                          # Data de Emissao
      t.date :due_date                            # Vencimento (primeiro ou unico)

      # Installment info
      t.integer :installment_count, default: 1    # Numero de parcelas
      t.integer :installment_interval, default: 30 # Intervalo em dias entre parcelas

      # Status
      t.integer :status, default: 0               # pending, partial, paid, cancelled, overdue

      # Accounting integration
      t.references :revenue_account, foreign_key: { to_table: :accounts }  # Conta de Receita
      t.references :receivable_account, foreign_key: { to_table: :accounts } # Conta de Clientes

      # Category/classification
      t.string :category                          # Categoria para agrupamento

      # Notes
      t.text :notes

      t.timestamps
    end

    add_index :receivables, [:company_id, :receivable_number], unique: true
    add_index :receivables, [:company_id, :status]
    add_index :receivables, [:company_id, :due_date]
    add_index :receivables, [:company_id, :entity_id, :status]

    # Receivable Installments (Parcelas)
    create_table :receivable_installments do |t|
      t.references :receivable, null: false, foreign_key: true, index: true
      t.references :company, null: false, foreign_key: true, index: true

      # Installment identification
      t.integer :installment_number, null: false   # Numero da parcela (1, 2, 3...)
      t.string :our_number                         # Nosso Numero (para boleto)

      # Values
      t.decimal :gross_amount, precision: 15, scale: 2, default: 0    # Valor da parcela
      t.decimal :discount_amount, precision: 15, scale: 2, default: 0 # Desconto aplicado
      t.decimal :addition_amount, precision: 15, scale: 2, default: 0 # Acrescimo (juros/multa)
      t.decimal :net_amount, precision: 15, scale: 2, default: 0      # Valor liquido da parcela
      t.decimal :paid_amount, precision: 15, scale: 2, default: 0     # Valor pago

      # Dates
      t.date :due_date, null: false                # Data de vencimento
      t.date :payment_date                         # Data de pagamento (se pago)

      # Status
      t.integer :status, default: 0                # pending, paid, cancelled, overdue

      # Payment info
      t.string :payment_method                     # Forma de pagamento
      t.integer :bank_account_id                   # Conta bancaria do recebimento (FK added later)
      t.references :journal_entry, foreign_key: true # Lancamento contabil do recebimento

      # Notes
      t.text :notes

      t.timestamps
    end

    add_index :receivable_installments, [:receivable_id, :installment_number], unique: true, name: 'idx_receivable_installments_on_receivable_and_number'
    add_index :receivable_installments, [:company_id, :due_date]
    add_index :receivable_installments, [:company_id, :status]
    add_index :receivable_installments, [:company_id, :due_date, :status], name: 'idx_installments_company_due_status'
  end
end
