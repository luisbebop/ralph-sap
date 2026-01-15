# SAP-like Accounting System for Brazil

## Overview
A comprehensive Ruby on Rails 7 accounting system following Brazilian GAAP (CPC/IFRS) with full fiscal compliance, traditional ERP-style UI with modern Hotwire/Turbo technology.

## Tech Stack
- **Backend**: Ruby on Rails 7.2, PostgreSQL
- **Frontend**: Hotwire (Turbo + Stimulus), Tailwind CSS
- **Background Jobs**: Sidekiq
- **Authentication**: Devise
- **Authorization**: Pundit
- **PDF/Excel**: Prawn, caxlsx

---

## Modules

### 1. Core Accounting
- Chart of Accounts (Plano de Contas - CPC/IFRS structure)
- Journal Entries (Lançamentos Contábeis) with double-entry validation
- General Ledger (Razão)
- Trial Balance (Balancete)
- Cost Centers (Centros de Custo)
- Fiscal Periods & Year-End Closing

### 2. Financial Operations
- Accounts Receivable (Contas a Receber)
- Accounts Payable (Contas a Pagar)
- Bank Accounts & Transactions
- Bank Reconciliation
- Payment Processing

### 3. Brazilian Fiscal Compliance
- NFe (Nota Fiscal Eletrônica) - XML generation, signing, SEFAZ integration
- Tax Calculations: ICMS, PIS, COFINS, ISS, IPI, IRRF, CSLL, INSS
- SPED ECD/ECF generation
- CFOP/NCM management
- CPF/CNPJ validation

### 4. Reports
- Balance Sheet (Balanço Patrimonial)
- Income Statement (DRE)
- Cash Flow Statement (DFC)
- Budget Analysis (Orçado x Realizado)
- Aging Reports (Receivables/Payables)

### 5. Budget Management
- Annual/Monthly budgets
- Budget items by account and cost center
- Variance analysis

---

## Database Schema (Key Tables)

```
companies          - Multi-tenant support, CNPJ, tax regime, digital certificate
users              - Devise authentication, CPF
roles              - Role-based permissions
accounts           - Chart of accounts (code, type, CPC classification, SPED reference)
journal_entries    - Entry header (date, description, totals)
journal_entry_lines - Debit/credit lines with account, cost center
ledger_entries     - Running balance per account
cost_centers       - Hierarchical cost centers
entities           - Customers/suppliers with CPF/CNPJ
receivables        - AR with installments, taxes, status
payables           - AP with tax withholdings
bank_accounts      - Bank code, agency, account number
bank_transactions  - Deposits, withdrawals, reconciliation status
bank_reconciliations - Statement vs system reconciliation
budgets            - Annual budgets
budget_items       - Monthly distribution by account
fiscal_documents   - NFe/NFSe with XML, taxes, SEFAZ status
fiscal_document_items - Line items with NCM, CFOP, tax calculations
tax_rules          - Tax configuration by operation/state
fiscal_periods     - Open/closed periods
audit_logs         - Full audit trail
```

---

## Folder Structure

```
app/
├── controllers/
│   ├── accounting/     (accounts, journal_entries, ledger, trial_balance)
│   ├── financial/      (receivables, payables, bank_*)
│   ├── fiscal/         (nfe, nfse, tax_rules, sped)
│   ├── reports/        (balance_sheet, income_statement, cash_flow)
│   └── budgets/
├── models/
│   ├── concerns/       (auditable, brazilian_document, company_scoped)
│   └── [all models]
├── services/
│   ├── accounting/     (journal_entry_creator, ledger_calculator)
│   ├── financial/      (payment_processor, bank_reconciliation)
│   ├── fiscal/nfe/     (xml_builder, xml_signer, sefaz_client)
│   ├── reports/        (balance_sheet_generator, income_statement_generator)
│   └── sped/           (ecd_generator, ecf_generator)
├── views/
│   ├── layouts/        (_sidebar, _header - ERP style navigation)
│   ├── shared/         (_data_table, _pagination, _money_field)
│   └── [module views]
└── javascript/
    └── controllers/    (Stimulus: money_input, journal_entry, chart, data_table)
```

---

## UI Design (Traditional ERP + Modern Tech)

### Layout
- **Fixed sidebar** (dark gray) with collapsible menu sections
- **Top header** with company selector, user menu, notifications
- **Content area** with breadcrumbs and dense data tables

### Key Components
- Data tables with sorting, filtering, pagination, export (Excel/PDF/CSV)
- Money inputs with Brazilian formatting (R$ 1.234,56)
- CPF/CNPJ auto-formatting and validation
- Date pickers with Brazilian format (dd/mm/yyyy)
- Charts (Chart.js via Chartkick) for dashboard
- Turbo Frames for partial page updates
- Turbo Streams for real-time updates

### Dashboard
- Stats cards: Revenue, Expenses, Net Result, Bank Balance
- Cash flow chart (line)
- Revenue vs Expenses chart (bar)
- Receivables/Payables aging widgets
- Budget overview
- Recent activities feed

---

## Brazilian Specifics

### Chart of Accounts (Plano de Contas)
```
1     ATIVO (Assets)
1.01    ATIVO CIRCULANTE (Current)
1.02    ATIVO NÃO CIRCULANTE (Non-Current)
2     PASSIVO (Liabilities)
2.01    PASSIVO CIRCULANTE (Current)
2.02    PASSIVO NÃO CIRCULANTE (Non-Current)
2.03    PATRIMÔNIO LÍQUIDO (Equity)
3     RECEITAS (Revenue)
4     CUSTOS (Costs - CPV/CMV/CSP)
5     DESPESAS (Expenses)
```

### Tax Regimes
- Simples Nacional
- Lucro Presumido
- Lucro Real

### Tax Rates
- PIS: 0.65% (cumulative) / 1.65% (non-cumulative)
- COFINS: 3% (cumulative) / 7.6% (non-cumulative)
- ICMS: 7-18% (varies by state/operation)
- ISS: 2-5%
- IRPJ: 15% + 10% additional
- CSLL: 9%

---

## Implementation Steps

### Phase 1: Project Setup
1. Create Rails 7 app with PostgreSQL
2. Install and configure Hotwire, Tailwind, Stimulus
3. Setup Devise authentication
4. Create multi-company infrastructure
5. Build ERP-style layout with sidebar navigation

### Phase 2: Chart of Accounts & Journal Entries
1. Create accounts table with Brazilian structure
2. Seed CPC/IFRS chart of accounts
3. Build journal entry form with dynamic lines
4. Implement double-entry validation (debits = credits)
5. Create ledger entries on posting

### Phase 3: General Ledger & Reports
1. Build ledger query interface
2. Create trial balance generator
3. Implement balance sheet (CPC 26 format)
4. Implement income statement (DRE)
5. Cost center tracking

### Phase 4: Financial Operations
1. Entities (customers/suppliers) with CPF/CNPJ
2. Accounts receivable with installments
3. Accounts payable with tax withholdings
4. Payment processing with automatic journal entries
5. Bank accounts and transactions

### Phase 5: Bank Reconciliation & Budget
1. Bank statement import (OFX/CSV)
2. Reconciliation worksheet
3. Budget creation with monthly distribution
4. Budget vs actual variance reports

### Phase 6: Brazilian Fiscal (NFe)
1. NFe XML builder (layout 4.0)
2. XML signing with A1 certificate
3. SEFAZ WebService integration
4. Authorization/cancellation workflow
5. DANFE PDF generation
6. Tax calculators (ICMS, PIS, COFINS, IPI, ISS)

### Phase 7: SPED & Polish
1. SPED ECD file generator
2. SPED ECF file generator
3. Audit trail (PaperTrail)
4. Dashboard with charts
5. Cash flow statement
6. Final UI polish

---

## Verification Plan

### Testing Each Module
1. **Accounts**: Create chart, verify hierarchy and SPED codes
2. **Journal Entries**: Create entry, verify balance validation, check ledger
3. **Reports**: Generate balance sheet/DRE, verify totals match trial balance
4. **Receivables/Payables**: Create, receive payment, verify journal entries
5. **Bank**: Create transactions, run reconciliation, verify balance
6. **NFe**: Generate XML, validate structure, test SEFAZ (homologation)
7. **SPED**: Generate ECD file, validate with PVA

### End-to-End Test
1. Create company with CNPJ
2. Setup chart of accounts
3. Record journal entries
4. Create customer and sale (receivable)
5. Receive payment
6. Run month-end reports
7. Generate NFe (homologation)
8. Generate SPED ECD

---

## Key Files to Create

| File | Purpose |
|------|---------|
| `app/services/accounting/journal_entry_creator.rb` | Double-entry validation & posting |
| `app/models/account.rb` | Chart of accounts with CPC/SPED structure |
| `app/services/fiscal/nfe/xml_builder.rb` | NFe XML generation |
| `app/services/fiscal/nfe/sefaz_client.rb` | SEFAZ WebService integration |
| `app/services/reports/balance_sheet_generator.rb` | Balanço Patrimonial |
| `app/services/sped/ecd_generator.rb` | SPED ECD file |
| `db/seeds/chart_of_accounts.rb` | Brazilian CPC/IFRS accounts |
| `app/javascript/controllers/journal_entry_controller.js` | Dynamic entry lines |
| `app/javascript/controllers/money_input_controller.js` | Brazilian currency formatting |

