# SAP-Test - Brazilian Enterprise Accounting System

A comprehensive Brazilian accounting ERP system built with Ruby on Rails 8, Hotwire, and Tailwind CSS. Implements full double-entry bookkeeping, multi-tenant support, financial reporting, bank reconciliation, and budget management compliant with Brazilian GAAP (CPC/IFRS).

## Features

### Core Accounting
- **Chart of Accounts** - Hierarchical CPC/IFRS structure with 6 account types
- **Journal Entries** - Full double-entry validation with debit/credit matching
- **General Ledger** - Account-by-account transaction tracking with running balances
- **Trial Balance** - Accounting equation verification
- **Cost Centers** - Hierarchical departmental allocation

### Financial Operations
- **Accounts Receivable** - Customer invoices with installments and aging reports
- **Accounts Payable** - Vendor bills with tax withholding support
- **Bank Accounts** - Multi-account support with reconciliation
- **Bank Transactions** - Deposits, withdrawals, and statement matching
- **Bank Reconciliation** - Auto-matching algorithm with divergence tracking

### Budget Management
- **Annual/Monthly Budgets** - Hierarchical budget creation with distribution
- **Variance Analysis** - Budget vs actual comparison reports

### Financial Reports
- **Balance Sheet** - Assets, liabilities, equity in CPC 26 format
- **Income Statement (DRE)** - Revenue, costs, expenses, net result
- **Budget Variance Reports** - Detailed variance analysis by account/cost center

### Brazilian Specifics
- CPF/CNPJ validation with mod-11 algorithm
- Brazilian date format (dd/mm/yyyy)
- Currency formatting (R$ 1.234,56)
- Tax rate support (ICMS, PIS, COFINS, ISS, IPI, IRRF)

## Tech Stack

- **Backend**: Ruby 3.4.5, Rails 8.1.2
- **Frontend**: Hotwire (Turbo + Stimulus), Tailwind CSS 4.0
- **Database**: SQLite (development), PostgreSQL (production)
- **Authentication**: Devise
- **Deployment**: Docker, Kamal
- **Background Jobs**: Solid Queue
- **Caching**: Solid Cache

## Requirements

- Ruby 3.4.5
- Node.js 22.18.0
- SQLite 3 (development) or PostgreSQL (production)

## Installation

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd sap-test
   ```

2. **Install Ruby dependencies**
   ```bash
   bundle install
   ```

3. **Install JavaScript dependencies**
   ```bash
   npm install
   # or
   bun install
   ```

4. **Setup database**
   ```bash
   rails db:create db:migrate db:seed
   ```

5. **Build assets**
   ```bash
   npm run build
   npm run build:css
   ```

## Running the Application

### Development (Recommended)

Uses Procfile.dev to run all processes concurrently:

```bash
bin/dev
```

This starts:
- Rails server on port 3000
- esbuild for JavaScript bundling
- Tailwind CSS compiler

### Manual Start

```bash
# Terminal 1: Rails server
rails s

# Terminal 2: JavaScript bundler
npm run build -- --watch

# Terminal 3: CSS compiler
npm run build:css -- --watch
```

Access the application at `http://localhost:3000`

## Testing

```bash
# Run all tests
rails test

# Run specific test file
rails test test/models/account_test.rb

# Run model tests
rails test test/models/

# Run service tests
rails test test/services/
```

## Project Structure

```
app/
├── controllers/
│   ├── accounting/      # Accounts, journal entries, ledger, trial balance
│   ├── financial/       # AR, AP, bank operations, reconciliation
│   ├── budgets/         # Budget management
│   └── reports/         # Financial reports
├── models/              # 21 domain models
├── services/
│   ├── accounting/      # Journal posting, ledger calculations
│   ├── financial/       # Payment processing, reconciliation
│   └── reports/         # Report generation
├── views/               # ERB templates with Turbo Frames
└── javascript/
    └── controllers/     # Stimulus controllers
```

## Key Services

| Service | Purpose |
|---------|---------|
| `JournalEntryCreator` | Double-entry validation and posting |
| `LedgerPostingService` | Running balance calculations |
| `TrialBalanceService` | Trial balance generation |
| `PaymentProcessingService` | Automatic journal entries on payment |
| `BankReconciliationService` | Statement matching algorithm |
| `BalanceSheetService` | CPC 26 format balance sheet |
| `IncomeStatementService` | DRE generation |
| `BudgetVarianceService` | Budget vs actual analysis |

## Database Schema

Main entities:
- `companies` - Multi-tenant core with CNPJ and tax regime
- `accounts` - Hierarchical chart of accounts
- `journal_entries` / `journal_entry_lines` - Double-entry transactions
- `ledger_entries` - Running balances per account
- `entities` - Customers and suppliers
- `receivables` / `payables` - AR/AP with installments
- `bank_accounts` / `bank_transactions` - Banking operations
- `budgets` / `budget_items` - Budget management

## Code Quality

```bash
# Ruby linting
rubocop

# Security scan
brakeman

# Gem vulnerability check
bundler-audit check
```

## Deployment

The application uses Kamal for containerized deployment:

```bash
# Build Docker image
docker build -t sap_test .

# Deploy with Kamal
kamal deploy
```

## Configuration

Key configuration files:
- `config/database.yml` - Database connections
- `config/deploy.yml` - Kamal deployment settings
- `config/queue.yml` - Background job configuration
- `config/cache.yml` - Caching strategy

## License

Proprietary - All rights reserved.
