# Ralph SAP - Brazilian Accounting System

A complete accounting system for Brazilian companies. Built with Ruby on Rails 8.

## Main Features

**Accounting**
- Chart of accounts (CPC/IFRS structure)
- Double-entry journal entries with automatic validation
- General ledger with running balances
- Trial balance reports

**Financial Operations**
- Accounts receivable with installments
- Accounts payable with tax withholding
- Bank accounts and transactions
- Bank reconciliation with auto-matching

**Budget Management**
- Annual and monthly budgets
- Budget vs actual variance reports
- Approval workflow

**Financial Reports**
- Balance sheet (CPC 26 format)
- Income statement (DRE)
- Cash flow statement
- Budget variance analysis

**Brazilian Tax Compliance**
- SPED ECD and ECF generation
- NFe electronic invoices (NFe, NFCe, NFSe, CTe)
- SEFAZ integration
- CPF/CNPJ validation
- Support for ICMS, PIS, COFINS, ISS, IPI, IRRF

**Multi-Company**
- Multi-tenant support
- Company-scoped data
- Tax regime configuration (Simples Nacional, Lucro Presumido, Lucro Real)

## Tech Stack

- Ruby 3.4.5 / Rails 8.1.2
- Hotwire (Turbo + Stimulus)
- Tailwind CSS 4.0
- SQLite (dev) / PostgreSQL (prod)
- Devise for authentication

## Getting Started

```bash
# Install dependencies
bundle install
npm install

# Setup database
rails db:create db:migrate db:seed

# Run the app
bin/dev
```

Open `http://localhost:3000`

## Testing

```bash
rails test
```

## License

MIT License - see [LICENSE](LICENSE) file.
