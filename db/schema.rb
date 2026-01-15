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

ActiveRecord::Schema[8.1].define(version: 2026_01_15_180828) do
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

  add_foreign_key "users", "companies"
  add_foreign_key "users", "companies", column: "current_company_id"
end
