# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_01_16_040000) do
  create_table "accounts", force: :cascade do |t|
    t.integer "account_type", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.boolean "allows_entries", default: true, null: false
    t.integer "classification_level", default: 3, null: false
    t.string "code", null: false
    t.integer "company_id", null: false
    t.string "cpc_reference"
    t.datetime "created_at", null: false
    t.decimal "current_balance", precision: 15, scale: 2, default: "0.0"
    t.string "name", null: false
    t.integer "nature", default: 0, null: false
    t.integer "parent_id"
    t.string "sped_code"
    t.string "sped_description"
    t.boolean "system_account", default: false, null: false
    t.datetime "updated_at", null: false
    t.index ["company_id", "account_type"], name: "index_accounts_on_company_id_and_account_type"
    t.index ["company_id", "active"], name: "index_accounts_on_company_id_and_active"
    t.index ["company_id", "allows_entries"], name: "index_accounts_on_company_id_and_allows_entries"
    t.index ["company_id", "code"], name: "index_accounts_on_company_id_and_code", unique: true
    t.index ["company_id"], name: "index_accounts_on_company_id"
    t.index ["parent_id"], name: "index_accounts_on_parent_id"
    t.index ["sped_code"], name: "index_accounts_on_sped_code"
  end

  create_table "bank_accounts", force: :cascade do |t|
    t.string "account_digit"
    t.string "account_number", null: false
    t.integer "account_type", default: 0
    t.integer "accounting_account_id"
    t.boolean "active", default: true
    t.string "agency", null: false
    t.string "agency_digit"
    t.boolean "allow_negative_balance", default: false
    t.string "bank_code", null: false
    t.string "bank_name", null: false
    t.integer "company_id", null: false
    t.datetime "created_at", null: false
    t.decimal "current_balance", precision: 15, scale: 2, default: "0.0"
    t.string "description"
    t.string "holder_document"
    t.string "holder_name"
    t.boolean "main_account", default: false
    t.string "name", null: false
    t.decimal "opening_balance", precision: 15, scale: 2, default: "0.0"
    t.date "opening_balance_date"
    t.string "pix_key"
    t.string "pix_key_type"
    t.datetime "updated_at", null: false
    t.index ["accounting_account_id"], name: "index_bank_accounts_on_accounting_account_id"
    t.index ["company_id", "active"], name: "index_bank_accounts_on_company_id_and_active"
    t.index ["company_id", "bank_code", "agency", "account_number"], name: "idx_bank_accounts_unique", unique: true
    t.index ["company_id", "main_account"], name: "index_bank_accounts_on_company_id_and_main_account"
    t.index ["company_id"], name: "index_bank_accounts_on_company_id"
  end

  create_table "bank_reconciliations", force: :cascade do |t|
    t.integer "bank_account_id", null: false
    t.integer "bank_statement_id"
    t.integer "company_id", null: false
    t.datetime "completed_at"
    t.integer "completed_by_id"
    t.datetime "created_at", null: false
    t.decimal "difference", precision: 15, scale: 2, default: "0.0"
    t.integer "divergent_transactions", default: 0
    t.date "end_date", null: false
    t.text "notes"
    t.integer "pending_transactions", default: 0
    t.integer "reconciled_transactions", default: 0
    t.date "reconciliation_date", null: false
    t.string "reconciliation_number", null: false
    t.date "start_date", null: false
    t.decimal "statement_closing_balance", precision: 15, scale: 2, default: "0.0"
    t.decimal "statement_opening_balance", precision: 15, scale: 2, default: "0.0"
    t.integer "status", default: 0, null: false
    t.decimal "system_closing_balance", precision: 15, scale: 2, default: "0.0"
    t.decimal "system_opening_balance", precision: 15, scale: 2, default: "0.0"
    t.decimal "total_pending", precision: 15, scale: 2, default: "0.0"
    t.decimal "total_reconciled", precision: 15, scale: 2, default: "0.0"
    t.integer "total_statement_transactions", default: 0
    t.integer "total_system_transactions", default: 0
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["bank_account_id"], name: "index_bank_reconciliations_on_bank_account_id"
    t.index ["bank_statement_id"], name: "index_bank_reconciliations_on_bank_statement_id"
    t.index ["company_id", "reconciliation_number"], name: "idx_bank_reconciliations_company_number", unique: true
    t.index ["company_id"], name: "index_bank_reconciliations_on_company_id"
    t.index ["completed_by_id"], name: "index_bank_reconciliations_on_completed_by_id"
    t.index ["reconciliation_date"], name: "index_bank_reconciliations_on_reconciliation_date"
    t.index ["status"], name: "index_bank_reconciliations_on_status"
    t.index ["user_id"], name: "index_bank_reconciliations_on_user_id"
  end

  create_table "bank_statements", force: :cascade do |t|
    t.integer "bank_account_id", null: false
    t.decimal "closing_balance", precision: 15, scale: 2
    t.integer "company_id", null: false
    t.datetime "created_at", null: false
    t.integer "duplicate_transactions", default: 0
    t.date "end_date", null: false
    t.text "error_messages"
    t.integer "error_transactions", default: 0
    t.string "file_name", null: false
    t.string "file_type", null: false
    t.integer "imported_transactions", default: 0
    t.text "notes"
    t.decimal "opening_balance", precision: 15, scale: 2
    t.datetime "processed_at"
    t.date "start_date", null: false
    t.string "statement_number", null: false
    t.string "status", default: "pending", null: false
    t.integer "total_transactions", default: 0
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["bank_account_id", "start_date", "end_date"], name: "idx_on_bank_account_id_start_date_end_date_04d095793a"
    t.index ["bank_account_id"], name: "index_bank_statements_on_bank_account_id"
    t.index ["company_id", "bank_account_id", "statement_number"], name: "idx_bank_statements_unique", unique: true
    t.index ["company_id", "status"], name: "index_bank_statements_on_company_id_and_status"
    t.index ["company_id"], name: "index_bank_statements_on_company_id"
    t.index ["user_id"], name: "index_bank_statements_on_user_id"
  end

  create_table "bank_transactions", force: :cascade do |t|
    t.decimal "amount", precision: 15, scale: 2, null: false
    t.decimal "balance_after", precision: 15, scale: 2
    t.decimal "balance_before", precision: 15, scale: 2
    t.integer "bank_account_id", null: false
    t.integer "bank_reconciliation_id"
    t.integer "category", default: 0
    t.integer "company_id", null: false
    t.date "competence_date"
    t.string "counterparty_document"
    t.string "counterparty_name"
    t.datetime "created_at", null: false
    t.string "description", null: false
    t.string "document_number"
    t.string "document_type"
    t.integer "entity_id"
    t.integer "journal_entry_id"
    t.text "notes"
    t.datetime "reconciled_at"
    t.integer "reconciled_by_id"
    t.integer "reconciliation_status", default: 0
    t.string "statement_description"
    t.string "statement_id"
    t.integer "status", default: 0
    t.date "transaction_date", null: false
    t.integer "transaction_number"
    t.integer "transaction_type", default: 0, null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["bank_account_id", "transaction_date"], name: "idx_on_bank_account_id_transaction_date_4b5f834392"
    t.index ["bank_account_id"], name: "index_bank_transactions_on_bank_account_id"
    t.index ["bank_reconciliation_id"], name: "index_bank_transactions_on_bank_reconciliation_id"
    t.index ["company_id", "reconciliation_status"], name: "idx_on_company_id_reconciliation_status_72a7e49f72"
    t.index ["company_id", "status"], name: "index_bank_transactions_on_company_id_and_status"
    t.index ["company_id", "transaction_date"], name: "index_bank_transactions_on_company_id_and_transaction_date"
    t.index ["company_id", "transaction_number"], name: "index_bank_transactions_on_company_id_and_transaction_number", unique: true
    t.index ["company_id"], name: "index_bank_transactions_on_company_id"
    t.index ["entity_id"], name: "index_bank_transactions_on_entity_id"
    t.index ["journal_entry_id"], name: "index_bank_transactions_on_journal_entry_id"
    t.index ["reconciled_by_id"], name: "index_bank_transactions_on_reconciled_by_id"
    t.index ["user_id"], name: "index_bank_transactions_on_user_id"
  end

  create_table "budget_items", force: :cascade do |t|
    t.integer "account_id", null: false
    t.boolean "active", default: true
    t.decimal "annual_total", precision: 15, scale: 2, default: "0.0"
    t.decimal "april", precision: 15, scale: 2, default: "0.0"
    t.decimal "august", precision: 15, scale: 2, default: "0.0"
    t.integer "budget_id", null: false
    t.integer "company_id", null: false
    t.integer "cost_center_id"
    t.datetime "created_at", null: false
    t.decimal "december", precision: 15, scale: 2, default: "0.0"
    t.text "description"
    t.decimal "february", precision: 15, scale: 2, default: "0.0"
    t.decimal "january", precision: 15, scale: 2, default: "0.0"
    t.decimal "july", precision: 15, scale: 2, default: "0.0"
    t.decimal "june", precision: 15, scale: 2, default: "0.0"
    t.decimal "march", precision: 15, scale: 2, default: "0.0"
    t.decimal "may", precision: 15, scale: 2, default: "0.0"
    t.decimal "november", precision: 15, scale: 2, default: "0.0"
    t.decimal "october", precision: 15, scale: 2, default: "0.0"
    t.decimal "september", precision: 15, scale: 2, default: "0.0"
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_budget_items_on_account_id"
    t.index ["budget_id", "account_id", "cost_center_id"], name: "idx_budget_items_unique", unique: true
    t.index ["budget_id", "account_id"], name: "index_budget_items_on_budget_id_and_account_id"
    t.index ["budget_id"], name: "index_budget_items_on_budget_id"
    t.index ["company_id"], name: "index_budget_items_on_company_id"
    t.index ["cost_center_id"], name: "index_budget_items_on_cost_center_id"
  end

  create_table "budgets", force: :cascade do |t|
    t.datetime "approved_at"
    t.integer "approved_by_id"
    t.integer "company_id", null: false
    t.datetime "created_at", null: false
    t.integer "created_by_id"
    t.text "description"
    t.datetime "locked_at"
    t.string "name", null: false
    t.decimal "net_result", precision: 15, scale: 2, default: "0.0"
    t.text "notes"
    t.datetime "rejected_at"
    t.text "rejection_reason"
    t.integer "status", default: 0, null: false
    t.datetime "submitted_at"
    t.decimal "total_cost", precision: 15, scale: 2, default: "0.0"
    t.decimal "total_expense", precision: 15, scale: 2, default: "0.0"
    t.decimal "total_revenue", precision: 15, scale: 2, default: "0.0"
    t.datetime "updated_at", null: false
    t.string "version", default: "1.0"
    t.integer "year", null: false
    t.index ["approved_by_id"], name: "index_budgets_on_approved_by_id"
    t.index ["company_id", "year", "version"], name: "index_budgets_on_company_id_and_year_and_version", unique: true
    t.index ["company_id", "year"], name: "index_budgets_on_company_id_and_year"
    t.index ["company_id"], name: "index_budgets_on_company_id"
    t.index ["created_by_id"], name: "index_budgets_on_created_by_id"
    t.index ["status"], name: "index_budgets_on_status"
  end

  create_table "companies", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.binary "certificate_data"
    t.datetime "certificate_expires_at"
    t.string "certificate_password"
    t.string "city"
    t.string "cnae"
    t.string "cnpj", null: false
    t.string "complement"
    t.datetime "created_at", null: false
    t.string "email"
    t.string "municipal_registration"
    t.string "name", null: false
    t.string "neighborhood"
    t.integer "nfe_environment", default: 0, null: false
    t.string "number"
    t.string "phone"
    t.string "state", limit: 2
    t.string "state_registration"
    t.string "street"
    t.integer "tax_regime", default: 0, null: false
    t.string "trade_name"
    t.datetime "updated_at", null: false
    t.string "zip_code", limit: 9
    t.index ["active"], name: "index_companies_on_active"
    t.index ["cnpj"], name: "index_companies_on_cnpj", unique: true
  end

  create_table "cost_centers", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.boolean "allows_allocation", default: true, null: false
    t.decimal "budget_amount", precision: 15, scale: 2, default: "0.0"
    t.integer "classification_level", default: 1, null: false
    t.string "code", null: false
    t.integer "company_id", null: false
    t.datetime "created_at", null: false
    t.decimal "current_balance", precision: 15, scale: 2, default: "0.0"
    t.text "description"
    t.string "manager_email"
    t.string "manager_name"
    t.string "name", null: false
    t.integer "parent_id"
    t.datetime "updated_at", null: false
    t.index ["company_id", "active"], name: "index_cost_centers_on_company_id_and_active"
    t.index ["company_id", "code"], name: "index_cost_centers_on_company_id_and_code", unique: true
    t.index ["company_id"], name: "index_cost_centers_on_company_id"
    t.index ["parent_id"], name: "index_cost_centers_on_parent_id"
  end

  create_table "entities", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "bank_account"
    t.integer "bank_account_type", default: 0
    t.string "bank_agency"
    t.string "bank_code"
    t.string "bank_name"
    t.string "city"
    t.integer "company_id", null: false
    t.string "complement"
    t.string "contact_name"
    t.string "country", default: "BR"
    t.datetime "created_at", null: false
    t.decimal "credit_limit", precision: 15, scale: 2, default: "0.0"
    t.string "document_number", null: false
    t.integer "document_type", default: 0, null: false
    t.string "email"
    t.integer "entity_type", default: 0, null: false
    t.integer "icms_contributor", default: 1
    t.string "mobile_phone"
    t.string "municipal_registration"
    t.string "name", null: false
    t.string "neighborhood"
    t.text "notes"
    t.string "number"
    t.integer "payment_term_days", default: 30
    t.string "phone"
    t.string "state", limit: 2
    t.string "state_registration"
    t.string "street"
    t.string "suframa"
    t.string "trade_name"
    t.datetime "updated_at", null: false
    t.string "website"
    t.string "zip_code", limit: 9
    t.index ["company_id", "active"], name: "index_entities_on_company_id_and_active"
    t.index ["company_id", "document_number"], name: "index_entities_on_company_id_and_document_number", unique: true
    t.index ["company_id", "entity_type"], name: "index_entities_on_company_id_and_entity_type"
    t.index ["company_id", "name"], name: "index_entities_on_company_id_and_name"
    t.index ["company_id"], name: "index_entities_on_company_id"
  end

  create_table "fiscal_document_items", force: :cascade do |t|
    t.string "additional_info"
    t.string "cest_code"
    t.string "cfop_code", null: false
    t.decimal "cofins_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "cofins_base", precision: 15, scale: 2, default: "0.0"
    t.string "cofins_cst"
    t.decimal "cofins_quantity", precision: 15, scale: 4
    t.decimal "cofins_rate", precision: 5, scale: 4, default: "0.0"
    t.decimal "cofins_unit_value", precision: 15, scale: 4
    t.integer "company_id", null: false
    t.datetime "created_at", null: false
    t.decimal "discount_value", precision: 15, scale: 2, default: "0.0"
    t.string "ean_code"
    t.string "ean_tax_code"
    t.integer "fiscal_document_id", null: false
    t.decimal "freight_value", precision: 15, scale: 2, default: "0.0"
    t.decimal "icms_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "icms_base", precision: 15, scale: 2, default: "0.0"
    t.string "icms_csosn"
    t.string "icms_cst"
    t.decimal "icms_fcp_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "icms_fcp_base", precision: 15, scale: 2, default: "0.0"
    t.decimal "icms_fcp_rate", precision: 5, scale: 2, default: "0.0"
    t.integer "icms_modality"
    t.string "icms_origin"
    t.decimal "icms_rate", precision: 5, scale: 2, default: "0.0"
    t.decimal "icms_reduction", precision: 5, scale: 2, default: "0.0"
    t.decimal "icms_st_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "icms_st_base", precision: 15, scale: 2, default: "0.0"
    t.decimal "icms_st_fcp_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "icms_st_fcp_base", precision: 15, scale: 2, default: "0.0"
    t.decimal "icms_st_fcp_rate", precision: 5, scale: 2, default: "0.0"
    t.integer "icms_st_modality"
    t.decimal "icms_st_mva", precision: 5, scale: 2, default: "0.0"
    t.decimal "icms_st_rate", precision: 5, scale: 2, default: "0.0"
    t.decimal "icms_st_reduction", precision: 5, scale: 2, default: "0.0"
    t.decimal "ii_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "ii_base", precision: 15, scale: 2, default: "0.0"
    t.decimal "ii_customs_expenses", precision: 15, scale: 2, default: "0.0"
    t.decimal "ii_iof", precision: 15, scale: 2, default: "0.0"
    t.decimal "insurance_value", precision: 15, scale: 2, default: "0.0"
    t.decimal "ipi_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "ipi_base", precision: 15, scale: 2, default: "0.0"
    t.string "ipi_cnpj_producer"
    t.string "ipi_cst"
    t.string "ipi_legal_framework"
    t.decimal "ipi_quantity", precision: 15, scale: 4
    t.decimal "ipi_rate", precision: 5, scale: 2, default: "0.0"
    t.string "ipi_seal_code"
    t.integer "ipi_seal_quantity"
    t.decimal "ipi_unit_value", precision: 15, scale: 4
    t.decimal "iss_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "iss_base", precision: 15, scale: 2, default: "0.0"
    t.decimal "iss_rate", precision: 5, scale: 2, default: "0.0"
    t.boolean "iss_withheld", default: false
    t.integer "item_number", null: false
    t.string "municipality_code"
    t.string "municipality_incidence"
    t.string "ncm_code"
    t.integer "order_item_number"
    t.string "order_number"
    t.decimal "other_expenses", precision: 15, scale: 2, default: "0.0"
    t.decimal "pis_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "pis_base", precision: 15, scale: 2, default: "0.0"
    t.string "pis_cst"
    t.decimal "pis_quantity", precision: 15, scale: 4
    t.decimal "pis_rate", precision: 5, scale: 4, default: "0.0"
    t.decimal "pis_unit_value", precision: 15, scale: 4
    t.string "product_code"
    t.string "product_description", null: false
    t.decimal "quantity", precision: 15, scale: 4, null: false
    t.string "service_list_code"
    t.decimal "tax_quantity", precision: 15, scale: 4
    t.string "tax_unit_of_measure"
    t.decimal "tax_unit_price", precision: 15, scale: 10
    t.decimal "total_value", precision: 15, scale: 2, null: false
    t.string "unit_of_measure"
    t.decimal "unit_price", precision: 15, scale: 10, null: false
    t.datetime "updated_at", null: false
    t.index ["cfop_code"], name: "index_fiscal_document_items_on_cfop_code"
    t.index ["company_id", "product_code"], name: "idx_fiscal_items_product"
    t.index ["company_id"], name: "index_fiscal_document_items_on_company_id"
    t.index ["fiscal_document_id", "item_number"], name: "idx_fiscal_items_doc_number", unique: true
    t.index ["fiscal_document_id"], name: "index_fiscal_document_items_on_fiscal_document_id"
    t.index ["ncm_code"], name: "index_fiscal_document_items_on_ncm_code"
  end

  create_table "fiscal_documents", force: :cascade do |t|
    t.text "additional_info"
    t.datetime "authorization_date"
    t.string "cancellation_protocol"
    t.text "cancellation_reason"
    t.datetime "cancelled_at"
    t.integer "cancelled_by_id"
    t.string "cfop_code"
    t.decimal "cofins_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "cofins_base", precision: 15, scale: 2, default: "0.0"
    t.decimal "cofins_withholding", precision: 15, scale: 2, default: "0.0"
    t.integer "company_id", null: false
    t.date "competence_date"
    t.datetime "created_at", null: false
    t.decimal "csll_amount", precision: 15, scale: 2, default: "0.0"
    t.datetime "departure_date"
    t.string "digest_value"
    t.string "document_number"
    t.integer "document_type", default: 0, null: false
    t.integer "entity_id", null: false
    t.text "fiscal_info"
    t.decimal "freight_amount", precision: 15, scale: 2, default: "0.0"
    t.integer "freight_mode", default: 9
    t.decimal "gross_weight", precision: 15, scale: 3, default: "0.0"
    t.decimal "icms_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "icms_base", precision: 15, scale: 2, default: "0.0"
    t.decimal "icms_st_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "icms_st_base", precision: 15, scale: 2, default: "0.0"
    t.decimal "ii_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "inss_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "insurance_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "ipi_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "ipi_base", precision: 15, scale: 2, default: "0.0"
    t.decimal "irrf_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "iss_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "iss_base", precision: 15, scale: 2, default: "0.0"
    t.datetime "issue_date"
    t.string "nature_of_operation"
    t.decimal "net_weight", precision: 15, scale: 3, default: "0.0"
    t.string "nfe_key"
    t.text "notes"
    t.integer "operation_type", default: 0, null: false
    t.decimal "other_expenses", precision: 15, scale: 2, default: "0.0"
    t.integer "payable_id"
    t.integer "payment_indicator", default: 0
    t.integer "payment_method", default: 1
    t.decimal "pis_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "pis_base", precision: 15, scale: 2, default: "0.0"
    t.decimal "pis_withholding", precision: 15, scale: 2, default: "0.0"
    t.string "protocol_number"
    t.integer "purpose", default: 0, null: false
    t.integer "receivable_id"
    t.string "sefaz_status_code"
    t.string "sefaz_status_message"
    t.string "series", default: "1"
    t.integer "status", default: 0, null: false
    t.decimal "total_discount", precision: 15, scale: 2, default: "0.0"
    t.decimal "total_nfe", precision: 15, scale: 2, default: "0.0"
    t.decimal "total_products", precision: 15, scale: 2, default: "0.0"
    t.decimal "total_services", precision: 15, scale: 2, default: "0.0"
    t.string "transporter_document"
    t.string "transporter_name"
    t.string "transporter_state_registration"
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.string "vehicle_plate"
    t.string "vehicle_state"
    t.string "volume_brand"
    t.string "volume_numbering"
    t.integer "volume_quantity", default: 0
    t.string "volume_species"
    t.text "xml_authorized"
    t.text "xml_cancellation"
    t.text "xml_content"
    t.text "xml_signed"
    t.index ["company_id", "document_number", "series"], name: "idx_fiscal_docs_number_series"
    t.index ["company_id", "document_type"], name: "index_fiscal_documents_on_company_id_and_document_type"
    t.index ["company_id", "issue_date"], name: "index_fiscal_documents_on_company_id_and_issue_date"
    t.index ["company_id", "nfe_key"], name: "index_fiscal_documents_on_company_id_and_nfe_key", unique: true, where: "nfe_key IS NOT NULL"
    t.index ["company_id", "status"], name: "index_fiscal_documents_on_company_id_and_status"
    t.index ["company_id"], name: "index_fiscal_documents_on_company_id"
    t.index ["entity_id"], name: "index_fiscal_documents_on_entity_id"
    t.index ["payable_id"], name: "index_fiscal_documents_on_payable_id"
    t.index ["protocol_number"], name: "index_fiscal_documents_on_protocol_number"
    t.index ["receivable_id"], name: "index_fiscal_documents_on_receivable_id"
    t.index ["user_id"], name: "index_fiscal_documents_on_user_id"
  end

  create_table "journal_entries", force: :cascade do |t|
    t.integer "company_id", null: false
    t.date "competence_date"
    t.datetime "created_at", null: false
    t.string "description", null: false
    t.date "document_date"
    t.string "document_number"
    t.string "document_type"
    t.date "entry_date", null: false
    t.integer "entry_number"
    t.text "notes"
    t.datetime "posted_at"
    t.integer "posted_by_id"
    t.integer "reversal_entry_id"
    t.datetime "reversed_at"
    t.integer "reversed_by_id"
    t.integer "status", default: 0, null: false
    t.decimal "total_credit", precision: 15, scale: 2, default: "0.0"
    t.decimal "total_debit", precision: 15, scale: 2, default: "0.0"
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["company_id", "document_type", "document_number"], name: "idx_on_company_id_document_type_document_number_59c88b3fca"
    t.index ["company_id", "entry_date"], name: "index_journal_entries_on_company_id_and_entry_date"
    t.index ["company_id", "entry_number"], name: "index_journal_entries_on_company_id_and_entry_number", unique: true
    t.index ["company_id", "status"], name: "index_journal_entries_on_company_id_and_status"
    t.index ["company_id"], name: "index_journal_entries_on_company_id"
    t.index ["posted_by_id"], name: "index_journal_entries_on_posted_by_id"
    t.index ["reversal_entry_id"], name: "index_journal_entries_on_reversal_entry_id"
    t.index ["reversed_by_id"], name: "index_journal_entries_on_reversed_by_id"
    t.index ["user_id"], name: "index_journal_entries_on_user_id"
  end

  create_table "journal_entry_lines", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "cost_center_id"
    t.datetime "created_at", null: false
    t.decimal "credit_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "debit_amount", precision: 15, scale: 2, default: "0.0"
    t.string "description"
    t.integer "journal_entry_id", null: false
    t.integer "line_number", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "journal_entry_id"], name: "index_journal_entry_lines_on_account_id_and_journal_entry_id"
    t.index ["account_id"], name: "index_journal_entry_lines_on_account_id"
    t.index ["cost_center_id"], name: "index_journal_entry_lines_on_cost_center_id"
    t.index ["journal_entry_id", "line_number"], name: "index_journal_entry_lines_on_journal_entry_id_and_line_number", unique: true
    t.index ["journal_entry_id"], name: "index_journal_entry_lines_on_journal_entry_id"
  end

  create_table "ledger_entries", force: :cascade do |t|
    t.integer "account_id", null: false
    t.decimal "balance_after", precision: 15, scale: 2, default: "0.0"
    t.decimal "balance_before", precision: 15, scale: 2, default: "0.0"
    t.string "balance_type", limit: 1
    t.integer "company_id", null: false
    t.date "competence_date"
    t.integer "cost_center_id"
    t.datetime "created_at", null: false
    t.decimal "credit_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "debit_amount", precision: 15, scale: 2, default: "0.0"
    t.string "description"
    t.date "entry_date", null: false
    t.integer "entry_number", null: false
    t.integer "journal_entry_id", null: false
    t.integer "journal_entry_line_id", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_ledger_entries_on_account_id"
    t.index ["company_id", "account_id", "entry_date"], name: "idx_ledger_account_date"
    t.index ["company_id", "account_id", "entry_number"], name: "idx_ledger_account_entry_num"
    t.index ["company_id", "entry_date", "entry_number"], name: "idx_ledger_date_entry_num"
    t.index ["company_id"], name: "index_ledger_entries_on_company_id"
    t.index ["cost_center_id"], name: "index_ledger_entries_on_cost_center_id"
    t.index ["journal_entry_id"], name: "index_ledger_entries_on_journal_entry_id"
    t.index ["journal_entry_line_id"], name: "idx_ledger_unique_line", unique: true
    t.index ["journal_entry_line_id"], name: "index_ledger_entries_on_journal_entry_line_id"
  end

  create_table "payable_installments", force: :cascade do |t|
    t.decimal "addition_amount", precision: 15, scale: 2, default: "0.0"
    t.integer "bank_account_id"
    t.string "barcode"
    t.integer "company_id", null: false
    t.datetime "created_at", null: false
    t.decimal "discount_amount", precision: 15, scale: 2, default: "0.0"
    t.date "due_date", null: false
    t.decimal "gross_amount", precision: 15, scale: 2, default: "0.0"
    t.integer "installment_number", null: false
    t.integer "journal_entry_id"
    t.decimal "net_amount", precision: 15, scale: 2, default: "0.0"
    t.text "notes"
    t.string "our_number"
    t.decimal "paid_amount", precision: 15, scale: 2, default: "0.0"
    t.integer "payable_id", null: false
    t.date "payment_date"
    t.string "payment_method"
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["company_id", "due_date", "status"], name: "idx_payable_installments_company_due_status"
    t.index ["company_id", "due_date"], name: "index_payable_installments_on_company_id_and_due_date"
    t.index ["company_id", "status"], name: "index_payable_installments_on_company_id_and_status"
    t.index ["company_id"], name: "index_payable_installments_on_company_id"
    t.index ["journal_entry_id"], name: "index_payable_installments_on_journal_entry_id"
    t.index ["payable_id", "installment_number"], name: "idx_payable_installments_on_payable_and_number", unique: true
    t.index ["payable_id"], name: "index_payable_installments_on_payable_id"
  end

  create_table "payables", force: :cascade do |t|
    t.decimal "addition_amount", precision: 15, scale: 2, default: "0.0"
    t.string "barcode"
    t.string "category"
    t.decimal "cofins_amount", precision: 15, scale: 2, default: "0.0"
    t.integer "company_id", null: false
    t.datetime "created_at", null: false
    t.decimal "csll_amount", precision: 15, scale: 2, default: "0.0"
    t.text "description"
    t.decimal "discount_amount", precision: 15, scale: 2, default: "0.0"
    t.date "document_date"
    t.string "document_number"
    t.string "document_type"
    t.date "due_date"
    t.integer "entity_id", null: false
    t.integer "expense_account_id"
    t.decimal "gross_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "icms_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "inss_amount", precision: 15, scale: 2, default: "0.0"
    t.integer "installment_count", default: 1
    t.integer "installment_interval", default: 30
    t.decimal "ipi_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "irrf_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "iss_amount", precision: 15, scale: 2, default: "0.0"
    t.date "issue_date"
    t.decimal "net_amount", precision: 15, scale: 2, default: "0.0"
    t.text "notes"
    t.integer "payable_account_id"
    t.string "payable_number"
    t.decimal "pis_amount", precision: 15, scale: 2, default: "0.0"
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["company_id", "due_date"], name: "index_payables_on_company_id_and_due_date"
    t.index ["company_id", "entity_id", "status"], name: "index_payables_on_company_id_and_entity_id_and_status"
    t.index ["company_id", "payable_number"], name: "index_payables_on_company_id_and_payable_number", unique: true
    t.index ["company_id", "status"], name: "index_payables_on_company_id_and_status"
    t.index ["company_id"], name: "index_payables_on_company_id"
    t.index ["entity_id"], name: "index_payables_on_entity_id"
    t.index ["expense_account_id"], name: "index_payables_on_expense_account_id"
    t.index ["payable_account_id"], name: "index_payables_on_payable_account_id"
    t.index ["user_id"], name: "index_payables_on_user_id"
  end

  create_table "receivable_installments", force: :cascade do |t|
    t.decimal "addition_amount", precision: 15, scale: 2, default: "0.0"
    t.integer "bank_account_id"
    t.integer "company_id", null: false
    t.datetime "created_at", null: false
    t.decimal "discount_amount", precision: 15, scale: 2, default: "0.0"
    t.date "due_date", null: false
    t.decimal "gross_amount", precision: 15, scale: 2, default: "0.0"
    t.integer "installment_number", null: false
    t.integer "journal_entry_id"
    t.decimal "net_amount", precision: 15, scale: 2, default: "0.0"
    t.text "notes"
    t.string "our_number"
    t.decimal "paid_amount", precision: 15, scale: 2, default: "0.0"
    t.date "payment_date"
    t.string "payment_method"
    t.integer "receivable_id", null: false
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["company_id", "due_date", "status"], name: "idx_installments_company_due_status"
    t.index ["company_id", "due_date"], name: "index_receivable_installments_on_company_id_and_due_date"
    t.index ["company_id", "status"], name: "index_receivable_installments_on_company_id_and_status"
    t.index ["company_id"], name: "index_receivable_installments_on_company_id"
    t.index ["journal_entry_id"], name: "index_receivable_installments_on_journal_entry_id"
    t.index ["receivable_id", "installment_number"], name: "idx_receivable_installments_on_receivable_and_number", unique: true
    t.index ["receivable_id"], name: "index_receivable_installments_on_receivable_id"
  end

  create_table "receivables", force: :cascade do |t|
    t.decimal "addition_amount", precision: 15, scale: 2, default: "0.0"
    t.string "category"
    t.decimal "cofins_amount", precision: 15, scale: 2, default: "0.0"
    t.integer "company_id", null: false
    t.datetime "created_at", null: false
    t.decimal "csll_amount", precision: 15, scale: 2, default: "0.0"
    t.text "description"
    t.decimal "discount_amount", precision: 15, scale: 2, default: "0.0"
    t.date "document_date"
    t.string "document_number"
    t.string "document_type"
    t.date "due_date"
    t.integer "entity_id", null: false
    t.decimal "gross_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "inss_amount", precision: 15, scale: 2, default: "0.0"
    t.integer "installment_count", default: 1
    t.integer "installment_interval", default: 30
    t.decimal "irrf_amount", precision: 15, scale: 2, default: "0.0"
    t.decimal "iss_amount", precision: 15, scale: 2, default: "0.0"
    t.date "issue_date"
    t.decimal "net_amount", precision: 15, scale: 2, default: "0.0"
    t.text "notes"
    t.decimal "pis_amount", precision: 15, scale: 2, default: "0.0"
    t.integer "receivable_account_id"
    t.string "receivable_number"
    t.integer "revenue_account_id"
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["company_id", "due_date"], name: "index_receivables_on_company_id_and_due_date"
    t.index ["company_id", "entity_id", "status"], name: "index_receivables_on_company_id_and_entity_id_and_status"
    t.index ["company_id", "receivable_number"], name: "index_receivables_on_company_id_and_receivable_number", unique: true
    t.index ["company_id", "status"], name: "index_receivables_on_company_id_and_status"
    t.index ["company_id"], name: "index_receivables_on_company_id"
    t.index ["entity_id"], name: "index_receivables_on_entity_id"
    t.index ["receivable_account_id"], name: "index_receivables_on_receivable_account_id"
    t.index ["revenue_account_id"], name: "index_receivables_on_revenue_account_id"
    t.index ["user_id"], name: "index_receivables_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.integer "company_id"
    t.string "cpf"
    t.datetime "created_at", null: false
    t.integer "current_company_id"
    t.datetime "current_sign_in_at"
    t.string "current_sign_in_ip"
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.datetime "last_sign_in_at"
    t.string "last_sign_in_ip"
    t.string "name", default: "", null: false
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.integer "role", default: 0, null: false
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["company_id"], name: "index_users_on_company_id"
    t.index ["cpf"], name: "index_users_on_cpf", unique: true
    t.index ["current_company_id"], name: "index_users_on_current_company_id"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "versions", force: :cascade do |t|
    t.string "action_name"
    t.integer "company_id"
    t.string "controller_name"
    t.datetime "created_at"
    t.string "event", null: false
    t.string "ip_address"
    t.bigint "item_id", null: false
    t.string "item_type", null: false
    t.string "locale"
    t.text "object"
    t.text "object_changes"
    t.string "reason"
    t.string "request_uuid"
    t.string "user_agent"
    t.string "user_email"
    t.string "user_name"
    t.string "whodunnit"
    t.index ["company_id"], name: "index_versions_on_company_id"
    t.index ["created_at"], name: "index_versions_on_created_at"
    t.index ["event"], name: "index_versions_on_event"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
    t.index ["request_uuid"], name: "index_versions_on_request_uuid"
    t.index ["whodunnit"], name: "index_versions_on_whodunnit"
  end

  add_foreign_key "accounts", "accounts", column: "parent_id"
  add_foreign_key "accounts", "companies"
  add_foreign_key "bank_accounts", "accounts", column: "accounting_account_id"
  add_foreign_key "bank_accounts", "companies"
  add_foreign_key "bank_reconciliations", "bank_accounts"
  add_foreign_key "bank_reconciliations", "bank_statements"
  add_foreign_key "bank_reconciliations", "companies"
  add_foreign_key "bank_reconciliations", "users"
  add_foreign_key "bank_reconciliations", "users", column: "completed_by_id"
  add_foreign_key "bank_statements", "bank_accounts"
  add_foreign_key "bank_statements", "companies"
  add_foreign_key "bank_statements", "users"
  add_foreign_key "bank_transactions", "bank_accounts"
  add_foreign_key "bank_transactions", "bank_reconciliations"
  add_foreign_key "bank_transactions", "companies"
  add_foreign_key "bank_transactions", "entities"
  add_foreign_key "bank_transactions", "journal_entries"
  add_foreign_key "bank_transactions", "users"
  add_foreign_key "bank_transactions", "users", column: "reconciled_by_id"
  add_foreign_key "budget_items", "accounts"
  add_foreign_key "budget_items", "budgets"
  add_foreign_key "budget_items", "companies"
  add_foreign_key "budget_items", "cost_centers"
  add_foreign_key "budgets", "companies"
  add_foreign_key "budgets", "users", column: "approved_by_id"
  add_foreign_key "budgets", "users", column: "created_by_id"
  add_foreign_key "cost_centers", "companies"
  add_foreign_key "cost_centers", "cost_centers", column: "parent_id"
  add_foreign_key "entities", "companies"
  add_foreign_key "fiscal_document_items", "companies"
  add_foreign_key "fiscal_document_items", "fiscal_documents"
  add_foreign_key "fiscal_documents", "companies"
  add_foreign_key "fiscal_documents", "entities"
  add_foreign_key "fiscal_documents", "payables"
  add_foreign_key "fiscal_documents", "receivables"
  add_foreign_key "fiscal_documents", "users"
  add_foreign_key "fiscal_documents", "users", column: "cancelled_by_id"
  add_foreign_key "journal_entries", "companies"
  add_foreign_key "journal_entries", "journal_entries", column: "reversal_entry_id"
  add_foreign_key "journal_entries", "users"
  add_foreign_key "journal_entries", "users", column: "posted_by_id"
  add_foreign_key "journal_entries", "users", column: "reversed_by_id"
  add_foreign_key "journal_entry_lines", "accounts"
  add_foreign_key "journal_entry_lines", "cost_centers"
  add_foreign_key "journal_entry_lines", "journal_entries"
  add_foreign_key "ledger_entries", "accounts"
  add_foreign_key "ledger_entries", "companies"
  add_foreign_key "ledger_entries", "cost_centers"
  add_foreign_key "ledger_entries", "journal_entries"
  add_foreign_key "ledger_entries", "journal_entry_lines"
  add_foreign_key "payable_installments", "companies"
  add_foreign_key "payable_installments", "journal_entries"
  add_foreign_key "payable_installments", "payables"
  add_foreign_key "payables", "accounts", column: "expense_account_id"
  add_foreign_key "payables", "accounts", column: "payable_account_id"
  add_foreign_key "payables", "companies"
  add_foreign_key "payables", "entities"
  add_foreign_key "payables", "users"
  add_foreign_key "receivable_installments", "companies"
  add_foreign_key "receivable_installments", "journal_entries"
  add_foreign_key "receivable_installments", "receivables"
  add_foreign_key "receivables", "accounts", column: "receivable_account_id"
  add_foreign_key "receivables", "accounts", column: "revenue_account_id"
  add_foreign_key "receivables", "companies"
  add_foreign_key "receivables", "entities"
  add_foreign_key "receivables", "users"
  add_foreign_key "users", "companies"
  add_foreign_key "users", "companies", column: "current_company_id"
  add_foreign_key "versions", "companies"
end
