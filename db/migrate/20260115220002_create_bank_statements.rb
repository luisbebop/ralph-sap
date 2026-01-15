class CreateBankStatements < ActiveRecord::Migration[8.1]
  def change
    create_table :bank_statements do |t|
      # Company (multi-tenant)
      t.references :company, null: false, foreign_key: true

      # Bank account reference
      t.references :bank_account, null: false, foreign_key: true

      # User who imported the statement
      t.references :user, null: false, foreign_key: true

      # Statement identification
      t.string :statement_number, null: false
      t.string :file_name, null: false
      t.string :file_type, null: false # ofx, csv

      # Statement period
      t.date :start_date, null: false
      t.date :end_date, null: false

      # Import status
      t.string :status, null: false, default: "pending" # pending, processing, completed, failed

      # Import statistics
      t.integer :total_transactions, default: 0
      t.integer :imported_transactions, default: 0
      t.integer :duplicate_transactions, default: 0
      t.integer :error_transactions, default: 0

      # Opening and closing balance from statement
      t.decimal :opening_balance, precision: 15, scale: 2
      t.decimal :closing_balance, precision: 15, scale: 2

      # Processing info
      t.datetime :processed_at
      t.text :error_messages
      t.text :notes

      t.timestamps
    end

    # Unique statement per account and period
    add_index :bank_statements, [:company_id, :bank_account_id, :statement_number], unique: true, name: "idx_bank_statements_unique"
    add_index :bank_statements, [:company_id, :status]
    add_index :bank_statements, [:bank_account_id, :start_date, :end_date]
  end
end
