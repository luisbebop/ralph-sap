# frozen_string_literal: true

module Reports
  # Service for generating Balance Sheet (Balanço Patrimonial) in CPC 26 format
  #
  # The Balance Sheet is a fundamental financial statement that shows the
  # company's financial position at a specific date. It follows the Brazilian
  # CPC 26 (IAS 1) structure with:
  # - ATIVO (Assets): Current and Non-Current
  # - PASSIVO (Liabilities): Current and Non-Current
  # - PATRIMÔNIO LÍQUIDO (Equity)
  #
  # The fundamental equation: Assets = Liabilities + Equity
  #
  # Example usage:
  #   service = Reports::BalanceSheetService.new(company: company)
  #   result = service.generate(reference_date: Date.current)
  #
  #   result.total_assets          # => BigDecimal
  #   result.total_liabilities     # => BigDecimal
  #   result.total_equity          # => BigDecimal
  #   result.balanced?             # => true if Assets = Liabilities + Equity
  #
  class BalanceSheetService
    # Result struct for balance sheet
    Result = Struct.new(
      :company,
      :reference_date,
      :assets,
      :liabilities,
      :equity,
      :total_current_assets,
      :total_non_current_assets,
      :total_assets,
      :total_current_liabilities,
      :total_non_current_liabilities,
      :total_liabilities,
      :total_equity,
      keyword_init: true
    ) do
      def balanced?
        # Verify fundamental equation: Assets = Liabilities + Equity
        (total_assets - (total_liabilities + total_equity)).abs < 0.01
      end

      def liabilities_and_equity
        total_liabilities + total_equity
      end
    end

    # Account balance data for balance sheet report
    AccountBalance = Struct.new(
      :account,
      :balance,
      :balance_type,
      :children,
      keyword_init: true
    ) do
      def debit?
        balance_type == :debit
      end

      def credit?
        balance_type == :credit
      end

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

    def generate(reference_date:, comparison_date: nil)
      @reference_date = reference_date
      @comparison_date = comparison_date

      # Calculate balances for each account type
      @asset_balances = calculate_group_balances(:asset)
      @liability_balances = calculate_group_balances(:liability)
      @equity_balances = calculate_group_balances(:equity)

      # Calculate totals
      calculate_totals

      Result.new(
        company: @company,
        reference_date: @reference_date,
        assets: @asset_balances,
        liabilities: @liability_balances,
        equity: @equity_balances,
        total_current_assets: @total_current_assets,
        total_non_current_assets: @total_non_current_assets,
        total_assets: @total_assets,
        total_current_liabilities: @total_current_liabilities,
        total_non_current_liabilities: @total_non_current_liabilities,
        total_liabilities: @total_liabilities,
        total_equity: @total_equity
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
        balance_data = calculate_account_balance(account)
        if balance_data[:balance] != 0
          analytical_balances[account.id] = AccountBalance.new(
            account: account,
            balance: balance_data[:balance],
            balance_type: balance_data[:type],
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
          # Aggregate based on account type
          total_balance += signed_balance(child_balance, account_type)
        end
      end

      return nil if total_balance == 0 && children_balances.empty?

      # Determine balance type based on account type natural position
      balance_type = determine_balance_type(total_balance, account_type)

      AccountBalance.new(
        account: account,
        balance: total_balance.abs,
        balance_type: balance_type,
        children: children_balances
      )
    end

    def calculate_account_balance(account)
      # Get all ledger entries up to reference date
      entries = @company.ledger_entries
                        .by_account(account.id)
                        .where("entry_date <= ?", @reference_date)

      total_debits = entries.sum(:debit_amount)
      total_credits = entries.sum(:credit_amount)

      # Calculate net balance based on account nature
      if account.debit?
        # Debit-nature accounts (Assets): debits increase, credits decrease
        net = total_debits - total_credits
        if net >= 0
          { balance: net, type: :debit }
        else
          { balance: net.abs, type: :credit }
        end
      else
        # Credit-nature accounts (Liabilities, Equity): credits increase, debits decrease
        net = total_credits - total_debits
        if net >= 0
          { balance: net, type: :credit }
        else
          { balance: net.abs, type: :debit }
        end
      end
    end

    def signed_balance(account_balance, account_type)
      # Return signed balance for aggregation
      case account_type
      when :asset
        # Assets are normally debit
        account_balance.debit? ? account_balance.balance : -account_balance.balance
      when :liability, :equity
        # Liabilities and Equity are normally credit
        account_balance.credit? ? account_balance.balance : -account_balance.balance
      end
    end

    def determine_balance_type(net_balance, account_type)
      case account_type
      when :asset
        net_balance >= 0 ? :debit : :credit
      when :liability, :equity
        net_balance >= 0 ? :credit : :debit
      end
    end

    def calculate_totals
      # Calculate current and non-current totals for assets
      @total_current_assets = sum_subgroup_balances(@asset_balances, "1.01")
      @total_non_current_assets = sum_subgroup_balances(@asset_balances, "1.02")
      @total_assets = @total_current_assets + @total_non_current_assets

      # Calculate current and non-current totals for liabilities
      @total_current_liabilities = sum_subgroup_balances(@liability_balances, "2.01")
      @total_non_current_liabilities = sum_subgroup_balances(@liability_balances, "2.02")
      @total_liabilities = @total_current_liabilities + @total_non_current_liabilities

      # Calculate equity total (usually 2.03 in Brazilian structure)
      @total_equity = calculate_total_from_balances(@equity_balances)
    end

    def sum_subgroup_balances(balances, code_prefix)
      total = BigDecimal("0")
      balances.each do |balance|
        if balance.account.code.start_with?(code_prefix)
          total += balance.balance
        elsif balance.account.code < code_prefix
          # This is a parent group, look in children
          total += sum_subgroup_balances(balance.children, code_prefix)
        end
      end
      total
    end

    def calculate_total_from_balances(balances)
      total = BigDecimal("0")
      balances.each do |balance|
        total += balance.balance
      end
      total
    end
  end
end
