# frozen_string_literal: true

# PaperTrail versions table for audit trail
# Custom migration to include company_id for multi-tenant support
class CreateVersions < ActiveRecord::Migration[8.0]
  def change
    create_table :versions do |t|
      # Required by PaperTrail
      t.string   :item_type, null: false
      t.bigint   :item_id,   null: false
      t.string   :event,     null: false
      t.string   :whodunnit

      # Custom metadata for Brazilian accounting system
      t.references :company, null: true, foreign_key: true, index: true
      t.string   :user_name
      t.string   :user_email
      t.string   :ip_address
      t.string   :user_agent
      t.string   :controller_name
      t.string   :action_name
      t.string   :request_uuid

      # Object changes - using jsonb for PostgreSQL, json for SQLite
      t.text     :object          # Serialized previous state
      t.text     :object_changes  # Serialized diff

      # Additional context
      t.string   :reason          # User-provided reason for change
      t.string   :locale          # User's locale at time of change

      t.datetime :created_at
    end

    # Composite index for item lookup (most common query)
    add_index :versions, [:item_type, :item_id]

    # Index for finding versions by user
    add_index :versions, :whodunnit

    # Index for finding versions by event type
    add_index :versions, :event

    # Index for finding versions by date
    add_index :versions, :created_at

    # Index for request correlation
    add_index :versions, :request_uuid
  end
end
