# frozen_string_literal: true

module Reports
  # Service for generating Cash Flow Statement (DFC - Demonstração do Fluxo de Caixa)
  # following Brazilian CPC 03 (IAS 7) format
  #
  # The Cash Flow Statement shows the company's cash inflows and outflows
  # organized by activity type. Brazilian structure (indirect method):
  #
  # ATIVIDADES OPERACIONAIS (Operating Activities):
  # - Net Income (from DRE)
  # - Adjustments: depreciation, provisions, etc.
  # - Changes in working capital (receivables, payables, inventory)
  #
  # ATIVIDADES DE INVESTIMENTO (Investing Activities):
  # - Purchase/sale of fixed assets
  # - Purchase/sale of investments
  # - Loans granted
  #
  # ATIVIDADES DE FINANCIAMENTO (Financing Activities):
  # - Capital contributions
  # - Loans received/paid
  # - Dividends paid
  #
  # Example usage:
  #   service = Reports::CashFlowService.new(company: company)
  #   result = service.generate(start_date: Date.new(2024,1,1), end_date: Date.new(2024,12,31))
  #
  #   result.total_operating      # => BigDecimal
  #   result.total_investing      # => BigDecimal
  #   result.total_financing      # => BigDecimal
  #   result.net_change_in_cash   # => BigDecimal
  #
  class CashFlowService
    # Result struct for cash flow statement
    Result = Struct.new(
      :company,
      :start_date,
      :end_date,
      :method,
      # Operating activities
      :net_income,
      :depreciation_adjustments,
      :provision_adjustments,
      :working_capital_changes,
      :operating_items,
      :total_operating,
      # Investing activities
      :investing_items,
      :total_investing,
      # Financing activities
      :financing_items,
      :total_financing,
      # Summary
      :net_change_in_cash,
      :opening_cash_balance,
      :closing_cash_balance,
      keyword_init: true
    ) do
      def positive_cash_flow?
        net_change_in_cash >= 0
      end

      def operating_percentage
        return BigDecimal("0") if net_change_in_cash.zero?
        (total_operating / net_change_in_cash.abs * 100).round(2)
      end

      def investing_percentage
        return BigDecimal("0") if net_change_in_cash.zero?
        (total_investing / net_change_in_cash.abs * 100).round(2)
      end

      def financing_percentage
        return BigDecimal("0") if net_change_in_cash.zero?
        (total_financing / net_change_in_cash.abs * 100).round(2)
      end
    end

    # Cash flow line item
    CashFlowItem = Struct.new(
      :description,
      :amount,
      :category,
      :account,
      keyword_init: true
    ) do
      def inflow?
        amount > 0
      end

      def outflow?
        amount < 0
      end

      def formatted_amount
        amount.abs
      end
    end

    # Account categories for cash flow classification
    OPERATING_CODES = {
      # Current assets (changes affect operating cash flow)
      receivables: %w[1.01.02 1.01.03], # Contas a Receber, Estoques
      prepaid: %w[1.01.04 1.01.05],     # Despesas Antecipadas
      # Current liabilities
      payables: %w[2.01.01 2.01.02 2.01.03 2.01.04], # Fornecedores, Obrigacoes
      # Income statement adjustments
      depreciation: %w[5.01.05], # Despesas com Depreciacao
      provisions: %w[5.01.06 5.02.03] # Provisoes
    }.freeze

    INVESTING_CODES = {
      fixed_assets: %w[1.02.01 1.02.03], # Imobilizado, Intangivel
      investments: %w[1.02.02]           # Investimentos
    }.freeze

    FINANCING_CODES = {
      loans: %w[2.01.04 2.02.01],       # Emprestimos e Financiamentos
      capital: %w[2.03.01 2.03.02],     # Capital Social, Reservas
      dividends: %w[2.03.03]            # Lucros/Prejuizos Acumulados
    }.freeze

    CASH_CODES = %w[1.01.01].freeze # Caixa e Equivalentes de Caixa

    def initialize(company:)
      @company = company
    end

    def generate(start_date:, end_date:, method: :indirect)
      @start_date = start_date
      @end_date = end_date
      @method = method

      # Calculate opening and closing cash balances
      @opening_cash_balance = calculate_cash_balance(@start_date - 1.day)
      @closing_cash_balance = calculate_cash_balance(@end_date)

      # Generate cash flow statement based on method
      if @method == :indirect
        generate_indirect_method
      else
        generate_direct_method
      end
    end

    private

    def generate_indirect_method
      # Start with net income from DRE
      income_service = IncomeStatementService.new(company: @company)
      income_result = income_service.generate(start_date: @start_date, end_date: @end_date)
      @net_income = income_result.net_income

      # Calculate adjustments
      @depreciation_adjustments = calculate_depreciation_adjustments
      @provision_adjustments = calculate_provision_adjustments
      @working_capital_changes = calculate_working_capital_changes
      @operating_items = build_operating_items

      # Calculate operating cash flow
      @total_operating = @net_income + @depreciation_adjustments + @provision_adjustments
      @working_capital_changes.each { |item| @total_operating += item.amount }

      # Calculate investing activities
      @investing_items = calculate_investing_activities
      @total_investing = @investing_items.sum(&:amount)

      # Calculate financing activities
      @financing_items = calculate_financing_activities
      @total_financing = @financing_items.sum(&:amount)

      # Net change in cash
      @net_change_in_cash = @total_operating + @total_investing + @total_financing

      build_result
    end

    def generate_direct_method
      # Direct method shows actual cash receipts and payments
      @net_income = BigDecimal("0")
      @depreciation_adjustments = BigDecimal("0")
      @provision_adjustments = BigDecimal("0")
      @working_capital_changes = []

      # Operating activities from actual cash transactions
      @operating_items = calculate_direct_operating_activities
      @total_operating = @operating_items.sum(&:amount)

      # Investing activities
      @investing_items = calculate_investing_activities
      @total_investing = @investing_items.sum(&:amount)

      # Financing activities
      @financing_items = calculate_financing_activities
      @total_financing = @financing_items.sum(&:amount)

      @net_change_in_cash = @total_operating + @total_investing + @total_financing

      build_result
    end

    def calculate_cash_balance(date)
      total = BigDecimal("0")

      cash_accounts = find_accounts_by_codes(CASH_CODES)

      cash_accounts.each do |account|
        entries = @company.ledger_entries
                          .by_account(account.id)
                          .where("entry_date <= ?", date)

        debits = entries.sum(:debit_amount)
        credits = entries.sum(:credit_amount)
        total += (debits - credits) # Cash is debit-nature
      end

      total
    end

    def calculate_depreciation_adjustments
      # Depreciation is a non-cash expense, add back to net income
      total = BigDecimal("0")

      depreciation_accounts = find_accounts_by_codes(OPERATING_CODES[:depreciation])
      depreciation_accounts.each do |account|
        entries = period_ledger_entries(account)
        total += entries.sum(:debit_amount) - entries.sum(:credit_amount)
      end

      total
    end

    def calculate_provision_adjustments
      # Provisions are non-cash expenses, add back to net income
      total = BigDecimal("0")

      provision_accounts = find_accounts_by_codes(OPERATING_CODES[:provisions])
      provision_accounts.each do |account|
        entries = period_ledger_entries(account)
        total += entries.sum(:debit_amount) - entries.sum(:credit_amount)
      end

      total
    end

    def calculate_working_capital_changes
      items = []

      # Decrease in receivables = cash inflow
      receivables_change = calculate_balance_change(OPERATING_CODES[:receivables])
      if receivables_change != 0
        items << CashFlowItem.new(
          description: receivables_change < 0 ? "Reducao em Contas a Receber" : "Aumento em Contas a Receber",
          amount: -receivables_change, # Inverse: increase in asset = cash outflow
          category: :working_capital
        )
      end

      # Increase in payables = cash inflow (positive)
      payables_change = calculate_balance_change(OPERATING_CODES[:payables])
      if payables_change != 0
        items << CashFlowItem.new(
          description: payables_change > 0 ? "Aumento em Fornecedores/Obrigacoes" : "Reducao em Fornecedores/Obrigacoes",
          amount: payables_change, # Increase in liability = cash inflow
          category: :working_capital
        )
      end

      # Prepaid expenses
      prepaid_change = calculate_balance_change(OPERATING_CODES[:prepaid])
      if prepaid_change != 0
        items << CashFlowItem.new(
          description: prepaid_change < 0 ? "Reducao em Despesas Antecipadas" : "Aumento em Despesas Antecipadas",
          amount: -prepaid_change,
          category: :working_capital
        )
      end

      items
    end

    def build_operating_items
      items = []

      if @depreciation_adjustments != 0
        items << CashFlowItem.new(
          description: "(+) Depreciacao e Amortizacao",
          amount: @depreciation_adjustments,
          category: :adjustment
        )
      end

      if @provision_adjustments != 0
        items << CashFlowItem.new(
          description: "(+) Provisoes",
          amount: @provision_adjustments,
          category: :adjustment
        )
      end

      items
    end

    def calculate_direct_operating_activities
      items = []

      # Cash received from customers (from bank transactions)
      customer_receipts = calculate_customer_receipts
      if customer_receipts != 0
        items << CashFlowItem.new(
          description: "Recebimentos de Clientes",
          amount: customer_receipts,
          category: :operating
        )
      end

      # Cash paid to suppliers
      supplier_payments = calculate_supplier_payments
      if supplier_payments != 0
        items << CashFlowItem.new(
          description: "Pagamentos a Fornecedores",
          amount: -supplier_payments.abs,
          category: :operating
        )
      end

      # Cash paid for salaries
      salary_payments = calculate_salary_payments
      if salary_payments != 0
        items << CashFlowItem.new(
          description: "Pagamentos de Salarios",
          amount: -salary_payments.abs,
          category: :operating
        )
      end

      # Cash paid for taxes
      tax_payments = calculate_tax_payments
      if tax_payments != 0
        items << CashFlowItem.new(
          description: "Pagamentos de Impostos",
          amount: -tax_payments.abs,
          category: :operating
        )
      end

      items
    end

    def calculate_investing_activities
      items = []

      # Fixed assets changes
      fixed_assets_change = calculate_balance_change(INVESTING_CODES[:fixed_assets])
      if fixed_assets_change != 0
        items << CashFlowItem.new(
          description: fixed_assets_change > 0 ? "Aquisicao de Imobilizado" : "Venda de Imobilizado",
          amount: -fixed_assets_change, # Increase in assets = cash outflow
          category: :investing
        )
      end

      # Investment changes
      investments_change = calculate_balance_change(INVESTING_CODES[:investments])
      if investments_change != 0
        items << CashFlowItem.new(
          description: investments_change > 0 ? "Aquisicao de Investimentos" : "Venda de Investimentos",
          amount: -investments_change,
          category: :investing
        )
      end

      items
    end

    def calculate_financing_activities
      items = []

      # Loan changes
      loans_change = calculate_balance_change(FINANCING_CODES[:loans])
      if loans_change != 0
        items << CashFlowItem.new(
          description: loans_change > 0 ? "Captacao de Emprestimos" : "Pagamento de Emprestimos",
          amount: loans_change, # Increase in liability = cash inflow
          category: :financing
        )
      end

      # Capital changes
      capital_change = calculate_balance_change(FINANCING_CODES[:capital])
      if capital_change != 0
        items << CashFlowItem.new(
          description: capital_change > 0 ? "Aumento de Capital" : "Reducao de Capital",
          amount: capital_change,
          category: :financing
        )
      end

      # Dividend payments (usually shown as negative)
      dividends_change = calculate_dividends_paid
      if dividends_change != 0
        items << CashFlowItem.new(
          description: "Dividendos Pagos",
          amount: -dividends_change.abs,
          category: :financing
        )
      end

      items
    end

    def calculate_balance_change(code_prefixes)
      accounts = find_accounts_by_codes(code_prefixes)
      return BigDecimal("0") if accounts.empty?

      opening = BigDecimal("0")
      closing = BigDecimal("0")

      accounts.each do |account|
        # Opening balance
        opening_entries = @company.ledger_entries
                                  .by_account(account.id)
                                  .where("entry_date < ?", @start_date)
        opening += calculate_account_balance(opening_entries, account)

        # Closing balance
        closing_entries = @company.ledger_entries
                                  .by_account(account.id)
                                  .where("entry_date <= ?", @end_date)
        closing += calculate_account_balance(closing_entries, account)
      end

      closing - opening
    end

    def calculate_account_balance(entries, account)
      debits = entries.sum(:debit_amount)
      credits = entries.sum(:credit_amount)

      if account.debit?
        debits - credits
      else
        credits - debits
      end
    end

    def find_accounts_by_codes(code_prefixes)
      return [] if code_prefixes.blank?

      # Build database-agnostic OR conditions for LIKE queries
      conditions = code_prefixes.map { "code LIKE ?" }.join(" OR ")
      values = code_prefixes.map { |c| "#{c}%" }

      @company.accounts.analytical.active.where(conditions, *values)
    end

    def period_ledger_entries(account)
      @company.ledger_entries
              .by_account(account.id)
              .where(entry_date: @start_date..@end_date)
    end

    # Direct method helpers
    def calculate_customer_receipts
      # Sum of deposits from sales category in bank transactions
      return BigDecimal("0") unless @company.respond_to?(:bank_transactions)

      @company.bank_transactions
              .where(transaction_date: @start_date..@end_date)
              .where(transaction_type: :deposito)
              .where(category: :vendas)
              .where(status: :confirmed)
              .sum(:amount)
    end

    def calculate_supplier_payments
      return BigDecimal("0") unless @company.respond_to?(:bank_transactions)

      @company.bank_transactions
              .where(transaction_date: @start_date..@end_date)
              .where(transaction_type: :saque)
              .where(category: :fornecedores)
              .where(status: :confirmed)
              .sum(:amount)
    end

    def calculate_salary_payments
      return BigDecimal("0") unless @company.respond_to?(:bank_transactions)

      @company.bank_transactions
              .where(transaction_date: @start_date..@end_date)
              .where(transaction_type: :saque)
              .where(category: :folha_pagamento)
              .where(status: :confirmed)
              .sum(:amount)
    end

    def calculate_tax_payments
      return BigDecimal("0") unless @company.respond_to?(:bank_transactions)

      @company.bank_transactions
              .where(transaction_date: @start_date..@end_date)
              .where(transaction_type: :saque)
              .where(category: :impostos)
              .where(status: :confirmed)
              .sum(:amount)
    end

    def calculate_dividends_paid
      return BigDecimal("0") unless @company.respond_to?(:bank_transactions)

      @company.bank_transactions
              .where(transaction_date: @start_date..@end_date)
              .where(transaction_type: :saque)
              .where(category: :distribuicao_lucros)
              .where(status: :confirmed)
              .sum(:amount)
    end

    def build_result
      Result.new(
        company: @company,
        start_date: @start_date,
        end_date: @end_date,
        method: @method,
        net_income: @net_income,
        depreciation_adjustments: @depreciation_adjustments,
        provision_adjustments: @provision_adjustments,
        working_capital_changes: @working_capital_changes,
        operating_items: @operating_items,
        total_operating: @total_operating,
        investing_items: @investing_items,
        total_investing: @total_investing,
        financing_items: @financing_items,
        total_financing: @total_financing,
        net_change_in_cash: @net_change_in_cash,
        opening_cash_balance: @opening_cash_balance,
        closing_cash_balance: @closing_cash_balance
      )
    end
  end
end
