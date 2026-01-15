# frozen_string_literal: true

class CreateCompanies < ActiveRecord::Migration[8.1]
  def change
    create_table :companies do |t|
      # Basic info
      t.string :name, null: false
      t.string :trade_name # Nome Fantasia
      t.string :cnpj, null: false

      # Tax regime (Regime Tributário)
      t.integer :tax_regime, null: false, default: 0
      # 0 = simples_nacional
      # 1 = lucro_presumido
      # 2 = lucro_real

      # Address
      t.string :street
      t.string :number
      t.string :complement
      t.string :neighborhood
      t.string :city
      t.string :state, limit: 2
      t.string :zip_code, limit: 9

      # Contact
      t.string :phone
      t.string :email

      # Fiscal info
      t.string :state_registration # Inscrição Estadual
      t.string :municipal_registration # Inscrição Municipal
      t.string :cnae # Código Nacional de Atividade Econômica

      # Digital certificate for NFe
      t.binary :certificate_data # A1 certificate (.pfx)
      t.string :certificate_password
      t.datetime :certificate_expires_at

      # Status
      t.boolean :active, null: false, default: true

      t.timestamps
    end

    add_index :companies, :cnpj, unique: true
    add_index :companies, :active
  end
end
