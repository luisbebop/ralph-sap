# frozen_string_literal: true

class CreateBudgets < ActiveRecord::Migration[8.0]
  def change
    # Budget (Orcamento) - Annual budget header
    create_table :budgets do |t|
      t.references :company, null: false, foreign_key: true
      t.references :created_by, foreign_key: { to_table: :users }
      t.references :approved_by, foreign_key: { to_table: :users }

      # Budget identification
      t.string :name, null: false
      t.text :description
      t.integer :year, null: false
      t.string :version, default: "1.0"

      # Status workflow
      t.integer :status, null: false, default: 0  # draft, submitted, approved, rejected, locked

      # Budget totals (denormalized for performance)
      t.decimal :total_revenue, precision: 15, scale: 2, default: 0
      t.decimal :total_expense, precision: 15, scale: 2, default: 0
      t.decimal :total_cost, precision: 15, scale: 2, default: 0
      t.decimal :net_result, precision: 15, scale: 2, default: 0

      # Audit fields
      t.datetime :submitted_at
      t.datetime :approved_at
      t.datetime :rejected_at
      t.text :rejection_reason
      t.datetime :locked_at

      # Notes
      t.text :notes

      t.timestamps
    end

    # Budget Items (Itens de Orcamento) - Monthly distribution per account/cost center
    create_table :budget_items do |t|
      t.references :budget, null: false, foreign_key: true
      t.references :company, null: false, foreign_key: true
      t.references :account, null: false, foreign_key: true
      t.references :cost_center, foreign_key: true  # Optional cost center

      # Item identification
      t.text :description

      # Monthly amounts (12 months)
      t.decimal :january, precision: 15, scale: 2, default: 0
      t.decimal :february, precision: 15, scale: 2, default: 0
      t.decimal :march, precision: 15, scale: 2, default: 0
      t.decimal :april, precision: 15, scale: 2, default: 0
      t.decimal :may, precision: 15, scale: 2, default: 0
      t.decimal :june, precision: 15, scale: 2, default: 0
      t.decimal :july, precision: 15, scale: 2, default: 0
      t.decimal :august, precision: 15, scale: 2, default: 0
      t.decimal :september, precision: 15, scale: 2, default: 0
      t.decimal :october, precision: 15, scale: 2, default: 0
      t.decimal :november, precision: 15, scale: 2, default: 0
      t.decimal :december, precision: 15, scale: 2, default: 0

      # Annual total (denormalized)
      t.decimal :annual_total, precision: 15, scale: 2, default: 0

      # Flags
      t.boolean :active, default: true

      t.timestamps
    end

    # Indexes for performance
    add_index :budgets, [:company_id, :year]
    add_index :budgets, [:company_id, :year, :version], unique: true
    add_index :budgets, :status
    add_index :budget_items, [:budget_id, :account_id]
    add_index :budget_items, [:budget_id, :account_id, :cost_center_id], unique: true, name: 'idx_budget_items_unique'
  end
end
