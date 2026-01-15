# frozen_string_literal: true

class CreateJournalEntries < ActiveRecord::Migration[8.1]
  def change
    # Journal Entries header (Lancamentos Contabeis)
    create_table :journal_entries do |t|
      t.references :company, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true

      # Entry identification
      t.integer :entry_number                     # Auto-generated sequential number
      t.date :entry_date, null: false             # Data do lancamento
      t.date :competence_date                     # Data de competencia (for accruals)

      # Description
      t.string :description, null: false          # Historico resumido
      t.text :notes                               # Observacoes adicionais

      # Source document reference
      t.string :document_type                     # NF, Recibo, Contrato, etc.
      t.string :document_number                   # Numero do documento
      t.date :document_date                       # Data do documento

      # Status
      t.integer :status, null: false, default: 0  # draft, posted, reversed

      # Totals (denormalized for performance)
      t.decimal :total_debit, precision: 15, scale: 2, default: 0
      t.decimal :total_credit, precision: 15, scale: 2, default: 0

      # Audit fields
      t.datetime :posted_at
      t.references :posted_by, foreign_key: { to_table: :users }
      t.datetime :reversed_at
      t.references :reversed_by, foreign_key: { to_table: :users }
      t.references :reversal_entry, foreign_key: { to_table: :journal_entries }

      t.timestamps
    end

    # Journal Entry Lines (Partidas do Lancamento)
    create_table :journal_entry_lines do |t|
      t.references :journal_entry, null: false, foreign_key: true
      t.references :account, null: false, foreign_key: true

      # Line details
      t.integer :line_number, null: false         # Order within entry
      t.string :description                       # Historico da partida

      # Amounts (one will be zero)
      t.decimal :debit_amount, precision: 15, scale: 2, default: 0
      t.decimal :credit_amount, precision: 15, scale: 2, default: 0

      t.timestamps
    end

    # Indexes
    add_index :journal_entries, [:company_id, :entry_number], unique: true
    add_index :journal_entries, [:company_id, :entry_date]
    add_index :journal_entries, [:company_id, :status]
    add_index :journal_entries, [:company_id, :document_type, :document_number]
    add_index :journal_entry_lines, [:journal_entry_id, :line_number], unique: true
    add_index :journal_entry_lines, [:account_id, :journal_entry_id]
  end
end
