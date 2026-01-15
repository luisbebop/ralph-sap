# frozen_string_literal: true

class CreateCostCenters < ActiveRecord::Migration[8.1]
  def change
    create_table :cost_centers do |t|
      t.references :company, null: false, foreign_key: true
      t.references :parent, foreign_key: { to_table: :cost_centers }

      # Cost center identification
      t.string :code, null: false           # e.g., "100", "100.01", "ADM"
      t.string :name, null: false           # e.g., "Administrativo", "Vendas"
      t.text :description                   # Optional detailed description

      # Classification
      t.integer :classification_level, null: false, default: 1
      # 1 = Group (synthetic, aggregates children)
      # 2 = Analytical (can receive allocations)

      # Budget control
      t.decimal :budget_amount, precision: 15, scale: 2, default: 0
      t.decimal :current_balance, precision: 15, scale: 2, default: 0

      # Responsible
      t.string :manager_name               # Responsible person
      t.string :manager_email              # Contact email

      # Control flags
      t.boolean :active, null: false, default: true
      t.boolean :allows_allocation, null: false, default: true

      t.timestamps
    end

    # Indexes for performance
    add_index :cost_centers, [:company_id, :code], unique: true
    add_index :cost_centers, [:company_id, :active]

    # Add cost_center_id to journal_entry_lines
    add_reference :journal_entry_lines, :cost_center, foreign_key: true

    # Add cost_center_id to ledger_entries for reporting
    add_reference :ledger_entries, :cost_center, foreign_key: true
  end
end
