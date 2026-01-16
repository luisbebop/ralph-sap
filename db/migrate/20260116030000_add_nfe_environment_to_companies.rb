# frozen_string_literal: true

class AddNfeEnvironmentToCompanies < ActiveRecord::Migration[8.1]
  def change
    # NFe environment: 0 = homologacao (testing), 1 = producao (production)
    add_column :companies, :nfe_environment, :integer, default: 0, null: false
  end
end
