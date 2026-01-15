# frozen_string_literal: true

class CreateAccounts < ActiveRecord::Migration[8.1]
  def change
    create_table :accounts do |t|
      t.references :company, null: false, foreign_key: true
      t.references :parent, foreign_key: { to_table: :accounts }

      # Account identification
      t.string :code, null: false           # e.g., "1.01.01.001"
      t.string :name, null: false           # e.g., "Caixa Geral"

      # Account classification (Brazilian CPC/IFRS structure)
      # Types: asset, liability, equity, revenue, cost, expense
      t.integer :account_type, null: false, default: 0

      # Account nature (debit or credit)
      t.integer :nature, null: false, default: 0

      # Classification level (1=group, 2=subgroup, 3=analytical)
      t.integer :classification_level, null: false, default: 3

      # SPED (Sistema Público de Escrituração Digital) reference
      t.string :sped_code                   # SPED ECD/ECF reference code
      t.string :sped_description            # SPED standard description

      # CPC (Comitê de Pronunciamentos Contábeis) reference
      t.string :cpc_reference               # CPC classification reference

      # Control flags
      t.boolean :allows_entries, null: false, default: true    # Can receive journal entries
      t.boolean :active, null: false, default: true            # Is account active
      t.boolean :system_account, null: false, default: false   # System-generated account

      # Current balance (denormalized for performance)
      t.decimal :current_balance, precision: 15, scale: 2, default: 0

      t.timestamps
    end

    # Indexes for performance
    add_index :accounts, [:company_id, :code], unique: true
    add_index :accounts, [:company_id, :account_type]
    add_index :accounts, [:company_id, :active]
    add_index :accounts, [:company_id, :allows_entries]
    add_index :accounts, :sped_code
    # Note: parent_id index is automatically created by t.references
  end
end
