# frozen_string_literal: true

module Dashboard
  # Calculates dashboard statistics for the current company
  # including revenue, expenses, receivables, payables, and bank balances.
  class StatsService
    attr_reader :company, :start_date, :end_date

    def initialize(company, start_date: nil, end_date: nil)
      @company = company
      @start_date = start_date || Date.current.beginning_of_month
      @end_date = end_date || Date.current.end_of_month
    end

    def call
      Result.new(
        # Financial totals
        monthly_revenue: calculate_monthly_revenue,
        monthly_expenses: calculate_monthly_expenses,
        net_result: calculate_net_result,
        bank_balance: calculate_bank_balance,

        # Receivables summary
        receivables_pending: receivables_pending_amount,
        receivables_overdue: receivables_overdue_amount,
        receivables_count: receivables_pending_count,
        receivables_overdue_count: receivables_overdue_count,

        # Payables summary
        payables_pending: payables_pending_amount,
        payables_overdue: payables_overdue_amount,
        payables_count: payables_pending_count,
        payables_overdue_count: payables_overdue_count,

        # Budget summary
        budget_info: budget_summary,

        # Cash flow data for charts (last 6 months)
        cash_flow_data: cash_flow_chart_data,

        # Revenue vs expenses data for charts (last 6 months)
        revenue_vs_expenses_data: revenue_vs_expenses_chart_data,

        # Receivables aging data
        receivables_aging: receivables_aging_data,

        # Payables aging data
        payables_aging: payables_aging_data,

        # Budget vs actual data (current year by quarter)
        budget_vs_actual_data: budget_vs_actual_chart_data,

        # Recent activities
        recent_activities: recent_activities_data
      )
    end

    private

    # Revenue calculations - from paid receivables and bank deposits categorized as sales
    def calculate_monthly_revenue
      receivables_revenue + bank_deposits_revenue
    end

    def receivables_revenue
      company.receivables
             .joins(:installments)
             .where(receivable_installments: { status: :paid })
             .where(receivable_installments: { payment_date: start_date..end_date })
             .sum("receivable_installments.paid_amount")
    end

    def bank_deposits_revenue
      company.bank_transactions
             .where(transaction_type: :deposito, status: :confirmed)
             .where(transaction_date: start_date..end_date)
             .where(category: %w[vendas receita_financeira outras_receitas])
             .sum(:amount)
    end

    # Expense calculations - from paid payables and bank withdrawals
    def calculate_monthly_expenses
      payables_expenses + bank_withdrawals_expenses
    end

    def payables_expenses
      company.payables
             .joins(:installments)
             .where(payable_installments: { status: :paid })
             .where(payable_installments: { payment_date: start_date..end_date })
             .sum("payable_installments.paid_amount")
    end

    def bank_withdrawals_expenses
      company.bank_transactions
             .where(transaction_type: :saque, status: :confirmed)
             .where(transaction_date: start_date..end_date)
             .where(category: %w[fornecedores folha_pagamento impostos despesas_administrativas despesas_financeiras outras_despesas])
             .sum(:amount)
    end

    def calculate_net_result
      calculate_monthly_revenue - calculate_monthly_expenses
    end

    def calculate_bank_balance
      company.bank_accounts.active.sum(:current_balance)
    end

    # Receivables summaries
    def receivables_pending_amount
      company.receivables.where(status: [:pending, :partial]).sum(:net_amount) -
        company.receivables.where(status: [:pending, :partial]).joins(:installments).sum("receivable_installments.paid_amount")
    end

    def receivables_overdue_amount
      company.receivables
             .joins(:installments)
             .where(receivable_installments: { status: [:pending, :partial] })
             .where("receivable_installments.due_date < ?", Date.current)
             .sum("receivable_installments.net_amount - receivable_installments.paid_amount")
    end

    def receivables_pending_count
      company.receivables.where(status: [:pending, :partial]).count
    end

    def receivables_overdue_count
      company.receivables
             .joins(:installments)
             .where(receivable_installments: { status: [:pending, :partial] })
             .where("receivable_installments.due_date < ?", Date.current)
             .distinct.count
    end

    # Payables summaries
    def payables_pending_amount
      company.payables.where(status: [:pending, :partial]).sum(:net_amount) -
        company.payables.where(status: [:pending, :partial]).joins(:installments).sum("payable_installments.paid_amount")
    end

    def payables_overdue_amount
      company.payables
             .joins(:installments)
             .where(payable_installments: { status: [:pending, :partial] })
             .where("payable_installments.due_date < ?", Date.current)
             .sum("payable_installments.net_amount - payable_installments.paid_amount")
    end

    def payables_pending_count
      company.payables.where(status: [:pending, :partial]).count
    end

    def payables_overdue_count
      company.payables
             .joins(:installments)
             .where(payable_installments: { status: [:pending, :partial] })
             .where("payable_installments.due_date < ?", Date.current)
             .distinct.count
    end

    # Budget summary
    def budget_summary
      budget = company.budgets.active_budgets.for_year(Date.current.year).first
      return nil unless budget

      current_month = Date.current.month
      budgeted_ytd = (1..current_month).sum { |m| budget.revenue_for_month(m) - budget.expense_for_month(m) - budget.cost_for_month(m) }

      {
        name: budget.display_name,
        budgeted_revenue: budget.total_revenue,
        budgeted_expense: budget.total_expense + budget.total_cost,
        budgeted_result: budget.net_result,
        budgeted_ytd: budgeted_ytd
      }
    end

    # Chart data: Cash flow (last 6 months)
    def cash_flow_chart_data
      start_period = 5.months.ago.beginning_of_month
      end_period = Date.current.end_of_month

      deposits = company.bank_transactions
                        .where(transaction_type: :deposito, status: :confirmed)
                        .where(transaction_date: start_period..end_period)
                        .group_by_month(:transaction_date, format: "%b/%Y")
                        .sum(:amount)

      withdrawals = company.bank_transactions
                           .where(transaction_type: :saque, status: :confirmed)
                           .where(transaction_date: start_period..end_period)
                           .group_by_month(:transaction_date, format: "%b/%Y")
                           .sum(:amount)

      # Ensure all months are present
      months = (0..5).map { |i| i.months.ago.beginning_of_month.strftime("%b/%Y") }.reverse

      {
        deposits: months.map { |m| [m, deposits[m] || 0] }.to_h,
        withdrawals: months.map { |m| [m, withdrawals[m] || 0] }.to_h
      }
    end

    # Chart data: Revenue vs Expenses (last 6 months)
    def revenue_vs_expenses_chart_data
      months = (0..5).map { |i| i.months.ago.beginning_of_month }.reverse

      revenue_data = {}
      expense_data = {}

      months.each do |month_start|
        month_end = month_start.end_of_month
        month_label = month_start.strftime("%b/%Y")

        # Revenue from paid receivables
        revenue = company.receivables
                         .joins(:installments)
                         .where(receivable_installments: { status: :paid })
                         .where(receivable_installments: { payment_date: month_start..month_end })
                         .sum("receivable_installments.paid_amount")

        # Expenses from paid payables
        expense = company.payables
                         .joins(:installments)
                         .where(payable_installments: { status: :paid })
                         .where(payable_installments: { payment_date: month_start..month_end })
                         .sum("payable_installments.paid_amount")

        revenue_data[month_label] = revenue
        expense_data[month_label] = expense
      end

      { revenue: revenue_data, expenses: expense_data }
    end

    # Receivables aging data
    def receivables_aging_data
      aging_ranges = {
        "A Vencer" => 0,
        "1-30 dias" => 0,
        "31-60 dias" => 0,
        "61-90 dias" => 0,
        "90+ dias" => 0
      }

      company.receivables
             .where(status: [:pending, :partial])
             .joins(:installments)
             .where(receivable_installments: { status: [:pending, :partial] })
             .select("receivable_installments.due_date, (receivable_installments.net_amount - receivable_installments.paid_amount) as remaining")
             .each do |installment|
               days_overdue = (Date.current - installment.due_date).to_i
               remaining = installment.remaining.to_d

               if days_overdue <= 0
                 aging_ranges["A Vencer"] += remaining
               elsif days_overdue <= 30
                 aging_ranges["1-30 dias"] += remaining
               elsif days_overdue <= 60
                 aging_ranges["31-60 dias"] += remaining
               elsif days_overdue <= 90
                 aging_ranges["61-90 dias"] += remaining
               else
                 aging_ranges["90+ dias"] += remaining
               end
             end

      aging_ranges
    end

    # Payables aging data
    def payables_aging_data
      aging_ranges = {
        "A Vencer" => 0,
        "1-30 dias" => 0,
        "31-60 dias" => 0,
        "61-90 dias" => 0,
        "90+ dias" => 0
      }

      company.payables
             .where(status: [:pending, :partial])
             .joins(:installments)
             .where(payable_installments: { status: [:pending, :partial] })
             .select("payable_installments.due_date, (payable_installments.net_amount - payable_installments.paid_amount) as remaining")
             .each do |installment|
               days_overdue = (Date.current - installment.due_date).to_i
               remaining = installment.remaining.to_d

               if days_overdue <= 0
                 aging_ranges["A Vencer"] += remaining
               elsif days_overdue <= 30
                 aging_ranges["1-30 dias"] += remaining
               elsif days_overdue <= 60
                 aging_ranges["31-60 dias"] += remaining
               elsif days_overdue <= 90
                 aging_ranges["61-90 dias"] += remaining
               else
                 aging_ranges["90+ dias"] += remaining
               end
             end

      aging_ranges
    end

    # Budget vs actual chart data (quarterly)
    def budget_vs_actual_chart_data
      budget = company.budgets.active_budgets.for_year(Date.current.year).first
      return nil unless budget

      quarters = {
        "Q1" => { months: 1..3, budgeted: 0, actual: 0 },
        "Q2" => { months: 4..6, budgeted: 0, actual: 0 },
        "Q3" => { months: 7..9, budgeted: 0, actual: 0 },
        "Q4" => { months: 10..12, budgeted: 0, actual: 0 }
      }

      quarters.each do |quarter_name, data|
        # Budgeted net result for quarter
        data[:months].each do |month|
          data[:budgeted] += budget.net_result_for_month(month)
        end

        # Actual result for quarter (from ledger entries)
        quarter_start = Date.new(Date.current.year, data[:months].first, 1)
        quarter_end = Date.new(Date.current.year, data[:months].last, 1).end_of_month

        # Only calculate for quarters that have passed or are current
        next if quarter_start > Date.current

        revenue_accounts = company.accounts.where(account_type: :revenue).pluck(:id)
        expense_accounts = company.accounts.where(account_type: :expense).pluck(:id)
        cost_accounts = company.accounts.where(account_type: :cost).pluck(:id)

        actual_revenue = company.ledger_entries
                                .where(account_id: revenue_accounts)
                                .where(entry_date: quarter_start..quarter_end)
                                .sum(:credit_amount)

        actual_expenses = company.ledger_entries
                                 .where(account_id: expense_accounts)
                                 .where(entry_date: quarter_start..quarter_end)
                                 .sum(:debit_amount)

        actual_costs = company.ledger_entries
                              .where(account_id: cost_accounts)
                              .where(entry_date: quarter_start..quarter_end)
                              .sum(:debit_amount)

        data[:actual] = actual_revenue - actual_expenses - actual_costs
      end

      {
        budgeted: quarters.transform_values { |v| v[:budgeted] },
        actual: quarters.transform_values { |v| v[:actual] }
      }
    end

    # Recent activities from PaperTrail
    def recent_activities_data
      return [] unless defined?(PaperTrail::Version)

      PaperTrail::Version
        .where(company_id: company.id)
        .where(item_type: %w[JournalEntry Receivable Payable BankTransaction FiscalDocument Entity Budget])
        .order(created_at: :desc)
        .limit(10)
        .map do |version|
          {
            event: version.event,
            item_type: version.item_type,
            item_id: version.item_id,
            user_name: version.user_name || "Sistema",
            created_at: version.created_at,
            description: activity_description(version)
          }
        end
    end

    def activity_description(version)
      item_type_pt = {
        "JournalEntry" => "Lancamento",
        "Receivable" => "Conta a Receber",
        "Payable" => "Conta a Pagar",
        "BankTransaction" => "Transacao Bancaria",
        "FiscalDocument" => "Documento Fiscal",
        "Entity" => "Cliente/Fornecedor",
        "Budget" => "Orcamento"
      }

      event_pt = {
        "create" => "criou",
        "update" => "atualizou",
        "destroy" => "excluiu"
      }

      type_name = item_type_pt[version.item_type] || version.item_type
      event_name = event_pt[version.event] || version.event

      "#{version.user_name || 'Sistema'} #{event_name} #{type_name} ##{version.item_id}"
    end

    # Result struct
    Result = Struct.new(
      :monthly_revenue,
      :monthly_expenses,
      :net_result,
      :bank_balance,
      :receivables_pending,
      :receivables_overdue,
      :receivables_count,
      :receivables_overdue_count,
      :payables_pending,
      :payables_overdue,
      :payables_count,
      :payables_overdue_count,
      :budget_info,
      :cash_flow_data,
      :revenue_vs_expenses_data,
      :receivables_aging,
      :payables_aging,
      :budget_vs_actual_data,
      :recent_activities,
      keyword_init: true
    ) do
      def formatted_monthly_revenue
        format_currency(monthly_revenue)
      end

      def formatted_monthly_expenses
        format_currency(monthly_expenses)
      end

      def formatted_net_result
        format_currency(net_result)
      end

      def formatted_bank_balance
        format_currency(bank_balance)
      end

      def formatted_receivables_pending
        format_currency(receivables_pending)
      end

      def formatted_receivables_overdue
        format_currency(receivables_overdue)
      end

      def formatted_payables_pending
        format_currency(payables_pending)
      end

      def formatted_payables_overdue
        format_currency(payables_overdue)
      end

      def profit?
        net_result > 0
      end

      def loss?
        net_result < 0
      end

      private

      def format_currency(value)
        ActionController::Base.helpers.number_to_currency(
          value || 0,
          unit: "R$ ",
          separator: ",",
          delimiter: ".",
          precision: 2
        )
      end
    end
  end
end
