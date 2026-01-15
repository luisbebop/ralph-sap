# frozen_string_literal: true

# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).

# Load seed modules
Dir[Rails.root.join("db/seeds/**/*.rb")].sort.each { |f| require f }

puts "Starting database seeding..."

# Seed chart of accounts for all existing companies
if Company.any?
  puts "\nSeeding Chart of Accounts (CPC/IFRS structure)..."
  Seeds::ChartOfAccounts.seed_all
else
  puts "\nNo companies found. Create a company first, then run seeds again."
  puts "  You can also run: Seeds::ChartOfAccounts.seed_for_company(company)"
end

puts "\nSeeding complete!"
