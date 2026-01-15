# frozen_string_literal: true

class AddCompanyToUsers < ActiveRecord::Migration[8.1]
  def change
    # Main company association (can be null for users not yet assigned)
    add_reference :users, :company, null: true, foreign_key: true

    # Current active company (for company switching feature)
    add_reference :users, :current_company, null: true, foreign_key: { to_table: :companies }

    # Role within company
    add_column :users, :role, :integer, null: false, default: 0
    # 0 = user
    # 1 = admin
    # 2 = owner
  end
end
