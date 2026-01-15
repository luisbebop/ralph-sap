# frozen_string_literal: true

module Reports
  # Service for generating Income Statement (DRE - Demonstração do Resultado do Exercício)
  # following Brazilian CPC 26 (IAS 1) format
  #
  # The Income Statement shows the company's financial performance over a period.
  # Brazilian structure:
  # - RECEITA OPERACIONAL BRUTA (Gross Operating Revenue)
  # - (-) DEDUÇÕES DA RECEITA (Revenue Deductions: taxes, returns, discounts)
  # - (=) RECEITA OPERACIONAL LÍQUIDA (Net Operating Revenue)
  # - (-) CUSTOS (Costs: CPV, CMV, CSP)
  # - (=) LUCRO BRUTO (Gross Profit)
  # - (-) DESPESAS OPERACIONAIS (Operating Expenses)
  # - (+) OUTRAS RECEITAS (Other Income)
  # - (=) RESULTADO ANTES DO IR/CSLL (Result Before Taxes)
  # - (-) IR/CSLL (Income Tax)
  # - (=) LUCRO/PREJUÍZO LÍQUIDO (Net Income/Loss)
  #
  # Example usage:
  #   service = Reports::IncomeStatementService.new(company: company)
  #   result = service.generate(start_date: Date.new(2024,1,1), end_date: Date.new(2024,12,31))
  #
  #   result.gross_revenue           # => BigDecimal
  #   result.net_revenue             # => BigDecimal
  #   result.gross_profit            # => BigDecimal
  #   result.net_income              # => BigDecimal
  #
  class IncomeStatementService
    # Result struct for income statement
    Result = Struct.new(
      :company,
      :start_date,
      :end_date,
      :revenues,
      :revenue_deductions,
      :costs,
      :expenses,
      :gross_revenue,
      :total_deductions,
      :net_revenue,
      :total_costs,
      :gross_profit,
      :total_expenses,
      :operating_income,
      :net_income,
      keyword_init: true
    ) do
      def profitable?
        net_income >= 0
      end

      def gross_margin
        return BigDecimal("0") if net_revenue.zero?
        (gross_profit / net_revenue * 100).round(2)
      end

      def operating_margin
        return BigDecimal("0") if net_revenue.zero?
        (operating_income / net_revenue * 100).round(2)
      end

      def net_margin
        return BigDecimal("0") if net_revenue.zero?
        (net_income / net_revenue * 100).round(2)
      end
    end

    # Account balance data for income statement
    AccountBalance = Struct.new(
      :account,
      :balance,
      :children,
      keyword_init: true
    ) do
      def has_children?
        children.present? && children.any?
      end

      def indentation_level
        account.code.count(".")
      end
    end

    def initialize(company:)
      @company = company
    end

    def generate(start_date:, end_date:)
      @start_date = start_date
      @end_date = end_date

      # Calculate balances for income statement accounts
      @revenue_balances = calculate_group_balances(:revenue)
      @cost_balances = calculate_group_balances(:cost)
      @expense_balances = calculate_group_balances(:expense)

      # Separate revenue deductions from gross revenue
      separate_revenue_components

      # Calculate totals
      calculate_totals

      Result.new(
        company: @company,
        start_date: @start_date,
        end_date: @end_date,
        revenues: @gross_revenue_balances,
        revenue_deductions: @deduction_balances,
        costs: @cost_balances,
        expenses: @expense_balances,
        gross_revenue: @gross_revenue_total,
        total_deductions: @total_deductions,
        net_revenue: @net_revenue,
        total_costs: @total_costs,
        gross_profit: @gross_profit,
        total_expenses: @total_expenses,
        operating_income: @operating_income,
        net_income: @net_income
      )
    end

    private

    def calculate_group_balances(account_type)
      accounts = @company.accounts
                         .where(account_type: account_type)
                         .active
                         .ordered

      build_hierarchical_balances(accounts, account_type)
    end

    def build_hierarchical_balances(accounts, account_type)
      # Get analytical accounts with their balances first
      analytical_balances = {}
      accounts.analytical.each do |account|
        balance = calculate_account_balance(account, account_type)
        if balance != 0
          analytical_balances[account.id] = AccountBalance.new(
            account: account,
            balance: balance,
            children: []
          )
        end
      end

      # Build tree structure with synthetic accounts
      root_accounts = accounts.roots.to_a
      result = []

      root_accounts.each do |root|
        balance = build_account_tree(root, analytical_balances, account_type)
        result << balance if balance && balance.balance != 0
      end

      result
    end

    def build_account_tree(account, analytical_balances, account_type)
      if account.analytical?
        return analytical_balances[account.id]
      end

      # Synthetic account - aggregate children
      children_balances = []
      total_balance = BigDecimal("0")

      account.children.active.ordered.each do |child|
        child_balance = build_account_tree(child, analytical_balances, account_type)
        if child_balance && child_balance.balance != 0
          children_balances << child_balance
          total_balance += child_balance.balance
        end
      end

      return nil if total_balance == 0 && children_balances.empty?

      AccountBalance.new(
        account: account,
        balance: total_balance,
        children: children_balances
      )
    end

    def calculate_account_balance(account, account_type)
      # Get ledger entries within the period
      entries = @company.ledger_entries
                        .by_account(account.id)
                        .where(entry_date: @start_date..@end_date)

      total_debits = entries.sum(:debit_amount)
      total_credits = entries.sum(:credit_amount)

      # Calculate balance based on account type nature
      # Revenue: credit-nature (credits increase, debits decrease)
      # Costs/Expenses: debit-nature (debits increase, credits decrease)
      case account_type
      when :revenue
        # Revenue is credit-nature: credits - debits
        # Deductions (like taxes on revenue) are also in revenue group but reduce revenue
        total_credits - total_debits
      when :cost, :expense
        # Costs and expenses are debit-nature: debits - credits
        total_debits - total_credits
      end
    end

    def separate_revenue_components
      # In Brazilian chart of accounts:
      # 3.01 = Receita Operacional Bruta (Gross Revenue)
      # 3.02 = Deduções da Receita Bruta (Revenue Deductions - shown as negative)
      # We need to separate them for proper DRE presentation

      @gross_revenue_balances = []
      @deduction_balances = []

      @revenue_balances.each do |balance|
        if is_revenue_deduction?(balance.account)
          @deduction_balances << balance
        else
          @gross_revenue_balances << balance
        end
      end
    end

    def is_revenue_deduction?(account)
      # Deductions are typically under code "3.02" (Deduções da Receita Bruta)
      # This includes: devolutions, discounts, taxes on revenue (PIS, COFINS, ICMS, ISS)
      account.code.start_with?("3.02")
    end

    def calculate_totals
      # Calculate gross revenue (Receita Bruta)
      @gross_revenue_total = sum_balances(@gross_revenue_balances)

      # Calculate deductions (Deduções) - these reduce revenue
      # In the chart of accounts, deductions are stored as positive values
      # but represent reductions to revenue
      @total_deductions = sum_balances(@deduction_balances).abs

      # Net Revenue (Receita Líquida) = Gross Revenue - Deductions
      @net_revenue = @gross_revenue_total - @total_deductions

      # Total Costs (Custos)
      @total_costs = sum_balances(@cost_balances)

      # Gross Profit (Lucro Bruto) = Net Revenue - Costs
      @gross_profit = @net_revenue - @total_costs

      # Total Operating Expenses (Despesas Operacionais)
      @total_expenses = sum_balances(@expense_balances)

      # Operating Income (Resultado Operacional) = Gross Profit - Expenses
      @operating_income = @gross_profit - @total_expenses

      # Net Income (Lucro/Prejuízo Líquido)
      # In a full implementation, this would subtract income tax provisions
      # For now, operating income = net income
      @net_income = @operating_income
    end

    def sum_balances(balances)
      total = BigDecimal("0")
      balances.each do |balance|
        total += balance.balance
      end
      total
    end
  end
end
