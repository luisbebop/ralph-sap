# frozen_string_literal: true

class CreateBankAccounts < ActiveRecord::Migration[8.0]
  def change
    create_table :bank_accounts do |t|
      t.references :company, null: false, foreign_key: true

      # Bank identification (Dados Bancarios)
      t.string :bank_code, null: false         # Codigo do Banco (e.g., 001 = Banco do Brasil)
      t.string :bank_name, null: false         # Nome do Banco
      t.string :agency, null: false            # Agencia
      t.string :agency_digit                   # Digito da Agencia
      t.string :account_number, null: false    # Numero da Conta
      t.string :account_digit                  # Digito da Conta

      # Account details
      t.string :name, null: false              # Nome/Apelido da Conta
      t.string :description                    # Descricao
      t.integer :account_type, default: 0      # Tipo: 0=Corrente, 1=Poupanca, 2=Investimento
      t.string :holder_name                    # Nome do Titular
      t.string :holder_document               # CPF/CNPJ do Titular

      # Accounting integration
      t.references :accounting_account, foreign_key: { to_table: :accounts }, null: true

      # Balances
      t.decimal :opening_balance, precision: 15, scale: 2, default: 0  # Saldo Inicial
      t.decimal :current_balance, precision: 15, scale: 2, default: 0  # Saldo Atual
      t.date :opening_balance_date             # Data do Saldo Inicial

      # PIX keys
      t.string :pix_key                        # Chave PIX principal
      t.string :pix_key_type                   # Tipo da chave PIX (cpf, cnpj, email, telefone, aleatoria)

      # Status and control
      t.boolean :active, default: true
      t.boolean :allow_negative_balance, default: false
      t.boolean :main_account, default: false  # Conta Principal

      # Audit
      t.timestamps
    end

    add_index :bank_accounts, [:company_id, :bank_code, :agency, :account_number], unique: true, name: 'idx_bank_accounts_unique'
    add_index :bank_accounts, [:company_id, :active]
    add_index :bank_accounts, [:company_id, :main_account]
  end
end
