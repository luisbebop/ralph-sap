# frozen_string_literal: true

class CreateLedgerEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :ledger_entries do |t|
      # References
      t.references :company, null: false, foreign_key: true
      t.references :account, null: false, foreign_key: true
      t.references :journal_entry, null: false, foreign_key: true
      t.references :journal_entry_line, null: false, foreign_key: true

      # Entry identification
      t.date :entry_date, null: false
      t.date :competence_date
      t.integer :entry_number, null: false

      # Amounts (Razão Contábil)
      t.decimal :debit_amount, precision: 15, scale: 2, default: 0
      t.decimal :credit_amount, precision: 15, scale: 2, default: 0

      # Running balance (Saldo Acumulado)
      t.decimal :balance_before, precision: 15, scale: 2, default: 0
      t.decimal :balance_after, precision: 15, scale: 2, default: 0

      # Movement signal based on account nature
      # For debit-nature accounts: D increases, C decreases
      # For credit-nature accounts: C increases, D decreases
      t.string :balance_type, limit: 1  # 'D' for debit balance, 'C' for credit balance

      # Description/historico
      t.string :description

      t.timestamps
    end

    # Index for ledger queries (Razão por conta e período)
    add_index :ledger_entries, [:company_id, :account_id, :entry_date], name: 'idx_ledger_account_date'
    add_index :ledger_entries, [:company_id, :account_id, :entry_number], name: 'idx_ledger_account_entry_num'

    # Index for SPED ECD generation (ordered by entry number)
    add_index :ledger_entries, [:company_id, :entry_date, :entry_number], name: 'idx_ledger_date_entry_num'

    # Ensure unique entry per journal entry line
    add_index :ledger_entries, [:journal_entry_line_id], unique: true, name: 'idx_ledger_unique_line'
  end
end
