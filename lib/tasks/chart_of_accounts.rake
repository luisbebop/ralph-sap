# frozen_string_literal: true

namespace :accounts do
  desc "Seed CPC/IFRS chart of accounts for all companies"
  task seed: :environment do
    require Rails.root.join("db/seeds/chart_of_accounts")

    if Company.any?
      puts "Seeding Chart of Accounts (CPC/IFRS structure)..."
      Seeds::ChartOfAccounts.seed_all
      puts "Done!"
    else
      puts "No companies found. Create a company first."
    end
  end

  desc "Seed CPC/IFRS chart of accounts for a specific company"
  task :seed_for_company, [:company_id] => :environment do |_t, args|
    require Rails.root.join("db/seeds/chart_of_accounts")

    company = Company.find_by(id: args[:company_id])
    if company
      puts "Seeding Chart of Accounts for #{company.name}..."
      Seeds::ChartOfAccounts.seed_for_company(company)
      puts "Done!"
    else
      puts "Company not found with ID: #{args[:company_id]}"
      puts "Available companies:"
      Company.pluck(:id, :name).each { |id, name| puts "  #{id}: #{name}" }
    end
  end

  desc "List all accounts for a company"
  task :list, [:company_id] => :environment do |_t, args|
    company = Company.find_by(id: args[:company_id])
    if company
      puts "Chart of Accounts for #{company.name}:\n\n"
      company.accounts.order(:code).each do |account|
        indent = "  " * account.depth
        type_label = account.analytical? ? "[A]" : "[S]"
        puts "#{indent}#{account.code} - #{account.name} #{type_label}"
      end
      puts "\n[S] = Synthetic, [A] = Analytical"
      puts "Total accounts: #{company.accounts.count}"
    else
      puts "Company not found. Available companies:"
      Company.pluck(:id, :name).each { |id, name| puts "  #{id}: #{name}" }
    end
  end
end
