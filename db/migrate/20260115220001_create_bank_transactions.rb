# frozen_string_literal: true

class CreateBankTransactions < ActiveRecord::Migration[8.0]
  def change
    create_table :bank_transactions do |t|
      t.references :company, null: false, foreign_key: true
      t.references :bank_account, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true

      # Transaction identification
      t.integer :transaction_number            # Numero sequencial
      t.date :transaction_date, null: false    # Data da Transacao
      t.date :competence_date                  # Data de Competencia

      # Transaction type and category
      t.integer :transaction_type, null: false, default: 0  # 0=Deposito, 1=Saque/Pagamento, 2=Transferencia
      t.integer :category, default: 0                       # Categoria da transacao

      # Amount
      t.decimal :amount, precision: 15, scale: 2, null: false

      # Description
      t.string :description, null: false
      t.text :notes

      # Document reference
      t.string :document_type                  # Tipo de documento (Boleto, PIX, TED, DOC, etc.)
      t.string :document_number                # Numero do documento

      # Counterparty (Favorecido/Pagador)
      t.references :entity, foreign_key: true, null: true
      t.string :counterparty_name              # Nome do favorecido/pagador
      t.string :counterparty_document          # CPF/CNPJ

      # Bank statement data (for reconciliation)
      t.string :statement_id                   # ID do extrato bancario
      t.string :statement_description          # Descricao do extrato

      # Reconciliation status
      t.integer :reconciliation_status, default: 0  # 0=Pendente, 1=Conciliado, 2=Divergente
      t.datetime :reconciled_at
      t.references :reconciled_by, foreign_key: { to_table: :users }, null: true

      # Accounting integration
      t.references :journal_entry, foreign_key: true, null: true

      # Balance tracking
      t.decimal :balance_before, precision: 15, scale: 2
      t.decimal :balance_after, precision: 15, scale: 2

      # Status
      t.integer :status, default: 0            # 0=Pendente, 1=Confirmado, 2=Cancelado

      # Audit
      t.timestamps
    end

    add_index :bank_transactions, [:company_id, :transaction_number], unique: true
    add_index :bank_transactions, [:bank_account_id, :transaction_date]
    add_index :bank_transactions, [:company_id, :transaction_date]
    add_index :bank_transactions, [:company_id, :reconciliation_status]
    add_index :bank_transactions, [:company_id, :status]
  end
end
