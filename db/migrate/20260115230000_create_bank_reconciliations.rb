class CreateBankReconciliations < ActiveRecord::Migration[8.0]
  def change
    create_table :bank_reconciliations do |t|
      t.references :company, null: false, foreign_key: true
      t.references :bank_account, null: false, foreign_key: true
      t.references :bank_statement, foreign_key: true, null: true
      t.references :user, null: false, foreign_key: true

      # Reconciliation identification
      t.string :reconciliation_number, null: false
      t.date :reconciliation_date, null: false
      t.date :start_date, null: false
      t.date :end_date, null: false

      # Status
      t.integer :status, default: 0, null: false # 0=draft, 1=in_progress, 2=completed, 3=cancelled

      # Balances from statement
      t.decimal :statement_opening_balance, precision: 15, scale: 2, default: 0
      t.decimal :statement_closing_balance, precision: 15, scale: 2, default: 0

      # Balances from system
      t.decimal :system_opening_balance, precision: 15, scale: 2, default: 0
      t.decimal :system_closing_balance, precision: 15, scale: 2, default: 0

      # Reconciliation totals
      t.decimal :total_reconciled, precision: 15, scale: 2, default: 0
      t.decimal :total_pending, precision: 15, scale: 2, default: 0
      t.decimal :difference, precision: 15, scale: 2, default: 0

      # Statistics
      t.integer :total_statement_transactions, default: 0
      t.integer :total_system_transactions, default: 0
      t.integer :reconciled_transactions, default: 0
      t.integer :pending_transactions, default: 0
      t.integer :divergent_transactions, default: 0

      # Audit
      t.datetime :completed_at
      t.references :completed_by, foreign_key: { to_table: :users }, null: true
      t.text :notes

      t.timestamps
    end

    add_index :bank_reconciliations, [:company_id, :reconciliation_number], unique: true, name: 'idx_bank_reconciliations_company_number'
    add_index :bank_reconciliations, :status
    add_index :bank_reconciliations, :reconciliation_date

    # Add reconciliation reference to bank_transactions
    add_reference :bank_transactions, :bank_reconciliation, foreign_key: true, null: true
  end
end
