# frozen_string_literal: true

class CreateEntities < ActiveRecord::Migration[8.1]
  def change
    create_table :entities do |t|
      # Company association (multi-tenant)
      t.references :company, null: false, foreign_key: true

      # Entity type: customer (cliente), supplier (fornecedor), both
      t.integer :entity_type, null: false, default: 0

      # Document type: CPF (individual) or CNPJ (business)
      t.integer :document_type, null: false, default: 0

      # Document number (CPF or CNPJ - stored clean, without formatting)
      t.string :document_number, null: false

      # Basic identification
      t.string :name, null: false              # Razao Social / Nome
      t.string :trade_name                     # Nome Fantasia

      # Contact information
      t.string :email
      t.string :phone
      t.string :mobile_phone
      t.string :website
      t.string :contact_name                   # Pessoa de contato

      # Address (Endereco)
      t.string :street                         # Logradouro
      t.string :number                         # Numero
      t.string :complement                     # Complemento
      t.string :neighborhood                   # Bairro
      t.string :city                           # Cidade
      t.string :state, limit: 2                # UF
      t.string :zip_code, limit: 9             # CEP (99999-999)
      t.string :country, default: "BR"         # Pais

      # Brazilian fiscal data
      t.string :state_registration             # Inscricao Estadual (IE)
      t.string :municipal_registration         # Inscricao Municipal (IM)
      t.string :suframa                        # SUFRAMA (Zona Franca de Manaus)
      t.integer :icms_contributor, default: 1  # Contribuinte ICMS: 1=Sim, 2=Nao, 9=Isento

      # Financial data
      t.decimal :credit_limit, precision: 15, scale: 2, default: 0  # Limite de credito
      t.integer :payment_term_days, default: 30                      # Prazo de pagamento em dias

      # Bank data
      t.string :bank_code                      # Codigo do banco
      t.string :bank_name                      # Nome do banco
      t.string :bank_agency                    # Agencia
      t.string :bank_account                   # Conta
      t.integer :bank_account_type, default: 0 # Tipo: conta_corrente, poupanca

      # Notes
      t.text :notes                            # Observacoes

      # Status
      t.boolean :active, null: false, default: true

      t.timestamps
    end

    # Indexes
    add_index :entities, [:company_id, :document_number], unique: true
    add_index :entities, [:company_id, :entity_type]
    add_index :entities, [:company_id, :active]
    add_index :entities, [:company_id, :name]
  end
end
