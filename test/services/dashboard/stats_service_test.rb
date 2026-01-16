# frozen_string_literal: true

require "test_helper"

class Dashboard::StatsServiceTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
  end

  test "initializes with company and default date range" do
    service = Dashboard::StatsService.new(@company)
    assert_equal @company, service.company
    assert_equal Date.current.beginning_of_month, service.start_date
    assert_equal Date.current.end_of_month, service.end_date
  end

  test "initializes with custom date range" do
    start_date = 2.months.ago.to_date
    end_date = 1.month.ago.to_date

    service = Dashboard::StatsService.new(@company, start_date: start_date, end_date: end_date)
    assert_equal start_date, service.start_date
    assert_equal end_date, service.end_date
  end

  test "call returns Result struct with all expected fields" do
    result = Dashboard::StatsService.new(@company).call

    assert_respond_to result, :monthly_revenue
    assert_respond_to result, :monthly_expenses
    assert_respond_to result, :net_result
    assert_respond_to result, :bank_balance
    assert_respond_to result, :receivables_pending
    assert_respond_to result, :receivables_overdue
    assert_respond_to result, :receivables_count
    assert_respond_to result, :receivables_overdue_count
    assert_respond_to result, :payables_pending
    assert_respond_to result, :payables_overdue
    assert_respond_to result, :payables_count
    assert_respond_to result, :payables_overdue_count
    assert_respond_to result, :budget_info
    assert_respond_to result, :cash_flow_data
    assert_respond_to result, :revenue_vs_expenses_data
    assert_respond_to result, :receivables_aging
    assert_respond_to result, :payables_aging
    assert_respond_to result, :budget_vs_actual_data
    assert_respond_to result, :recent_activities
  end

  test "returns numeric values for financial metrics" do
    result = Dashboard::StatsService.new(@company).call

    assert_kind_of Numeric, result.monthly_revenue
    assert_kind_of Numeric, result.monthly_expenses
    assert_kind_of Numeric, result.net_result
    assert_kind_of Numeric, result.bank_balance
  end

  test "formatted_monthly_revenue returns Brazilian currency format" do
    result = Dashboard::StatsService.new(@company).call
    assert_match(/R\$ /, result.formatted_monthly_revenue)
  end

  test "formatted_monthly_expenses returns Brazilian currency format" do
    result = Dashboard::StatsService.new(@company).call
    assert_match(/R\$ /, result.formatted_monthly_expenses)
  end

  test "formatted_net_result returns Brazilian currency format" do
    result = Dashboard::StatsService.new(@company).call
    assert_match(/R\$ /, result.formatted_net_result)
  end

  test "formatted_bank_balance returns Brazilian currency format" do
    result = Dashboard::StatsService.new(@company).call
    assert_match(/R\$ /, result.formatted_bank_balance)
  end

  test "profit? returns true when net_result is positive" do
    result = Dashboard::StatsService.new(@company).call
    # profit? returns true if net_result > 0
    if result.net_result > 0
      assert result.profit?
    else
      assert_not result.profit?
    end
  end

  test "loss? returns true when net_result is negative" do
    result = Dashboard::StatsService.new(@company).call
    # loss? returns true if net_result < 0
    if result.net_result < 0
      assert result.loss?
    else
      assert_not result.loss?
    end
  end

  test "cash_flow_data returns hash with deposits and withdrawals" do
    result = Dashboard::StatsService.new(@company).call

    assert_kind_of Hash, result.cash_flow_data
    assert result.cash_flow_data.key?(:deposits)
    assert result.cash_flow_data.key?(:withdrawals)
  end

  test "cash_flow_data covers last 6 months" do
    result = Dashboard::StatsService.new(@company).call

    # Should have 6 months of data
    assert_equal 6, result.cash_flow_data[:deposits].keys.count
    assert_equal 6, result.cash_flow_data[:withdrawals].keys.count
  end

  test "revenue_vs_expenses_data returns hash with revenue and expenses" do
    result = Dashboard::StatsService.new(@company).call

    assert_kind_of Hash, result.revenue_vs_expenses_data
    assert result.revenue_vs_expenses_data.key?(:revenue)
    assert result.revenue_vs_expenses_data.key?(:expenses)
  end

  test "revenue_vs_expenses_data covers last 6 months" do
    result = Dashboard::StatsService.new(@company).call

    # Should have 6 months of data
    assert_equal 6, result.revenue_vs_expenses_data[:revenue].keys.count
    assert_equal 6, result.revenue_vs_expenses_data[:expenses].keys.count
  end

  test "receivables_aging returns hash with aging ranges" do
    result = Dashboard::StatsService.new(@company).call

    assert_kind_of Hash, result.receivables_aging
    assert result.receivables_aging.key?("A Vencer")
    assert result.receivables_aging.key?("1-30 dias")
    assert result.receivables_aging.key?("31-60 dias")
    assert result.receivables_aging.key?("61-90 dias")
    assert result.receivables_aging.key?("90+ dias")
  end

  test "payables_aging returns hash with aging ranges" do
    result = Dashboard::StatsService.new(@company).call

    assert_kind_of Hash, result.payables_aging
    assert result.payables_aging.key?("A Vencer")
    assert result.payables_aging.key?("1-30 dias")
    assert result.payables_aging.key?("31-60 dias")
    assert result.payables_aging.key?("61-90 dias")
    assert result.payables_aging.key?("90+ dias")
  end

  test "recent_activities returns array" do
    result = Dashboard::StatsService.new(@company).call
    assert_kind_of Array, result.recent_activities
  end

  test "budget_info returns nil when no approved budget exists" do
    result = Dashboard::StatsService.new(@company).call
    assert_nil result.budget_info
  end

  test "budget_vs_actual_data returns nil when no approved budget exists" do
    result = Dashboard::StatsService.new(@company).call
    assert_nil result.budget_vs_actual_data
  end

  test "receivables_count returns integer" do
    result = Dashboard::StatsService.new(@company).call
    assert_kind_of Integer, result.receivables_count
  end

  test "receivables_overdue_count returns integer" do
    result = Dashboard::StatsService.new(@company).call
    assert_kind_of Integer, result.receivables_overdue_count
  end

  test "payables_count returns integer" do
    result = Dashboard::StatsService.new(@company).call
    assert_kind_of Integer, result.payables_count
  end

  test "payables_overdue_count returns integer" do
    result = Dashboard::StatsService.new(@company).call
    assert_kind_of Integer, result.payables_overdue_count
  end
end
