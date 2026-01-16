# frozen_string_literal: true

require "test_helper"

class CostCenterReportServiceTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
    @start_date = Date.current.beginning_of_month
    @end_date = Date.current.end_of_month
    Current.company = @company
  end

  teardown do
    Current.company = nil
  end

  test "returns empty result when no cost centers exist" do
    # Remove all cost centers - need to delete dependent records first
    # and delete in correct order (children before parents)
    JournalEntryLine.where(cost_center: @company.cost_centers).delete_all
    LedgerEntry.where(cost_center: @company.cost_centers).delete_all
    # Delete children first, then parents (by deleting analytical first, then synthetic)
    @company.cost_centers.analytical_only.delete_all
    @company.cost_centers.synthetic_only.delete_all

    result = Reports::CostCenterReportService.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert_empty result.cost_center_balances
  end

  test "returns cost center balances for all root cost centers" do
    result = Reports::CostCenterReportService.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.cost_center_balances.any?

    # Should only include root cost centers at top level
    result.cost_center_balances.each do |balance|
      assert_nil balance.cost_center.parent_id
    end
  end

  test "includes children balances for synthetic cost centers" do
    result = Reports::CostCenterReportService.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?

    # Find administrativo balance (it has children: rh, ti)
    admin_balance = result.cost_center_balances.find do |b|
      b.cost_center.code == "100"
    end

    assert admin_balance.present?
    assert admin_balance.children_balances.any?
  end

  test "calculates budget vs actual comparison" do
    rh = cost_centers(:rh)

    result = Reports::CostCenterReportService.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?

    # Find RH balance through administrativo's children
    admin_balance = result.cost_center_balances.find do |b|
      b.cost_center.code == "100"
    end

    rh_balance = admin_balance.children_balances.find do |b|
      b.cost_center.code == "100.01"
    end

    assert rh_balance.present?
    assert_equal rh.budget_amount, rh_balance.budget_amount
  end

  test "calculates totals correctly" do
    result = Reports::CostCenterReportService.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.totals.present?
    assert result.totals.key?(:total_budget)
    assert result.totals.key?(:total_closing)
    assert result.totals.key?(:total_variance)
  end

  test "can filter by specific cost center" do
    admin = cost_centers(:administrativo)

    result = Reports::CostCenterReportService.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date,
      cost_center_id: admin.id
    ).call

    assert result.success?
    assert_equal 1, result.cost_center_balances.count
    assert_equal admin.id, result.cost_center_balances.first.cost_center.id
  end

  test "total_closing_balance sums children for synthetic cost centers" do
    result = Reports::CostCenterReportService.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?

    admin_balance = result.cost_center_balances.find do |b|
      b.cost_center.code == "100"
    end

    # total_closing_balance should be sum of children
    expected_total = admin_balance.children_balances.sum(&:total_closing_balance)
    assert_equal expected_total, admin_balance.total_closing_balance
  end

  test "over_budget? returns true when actual exceeds budget" do
    # This tests the CostCenterBalance struct
    balance = Reports::CostCenterReportService::CostCenterBalance.new(
      cost_center: cost_centers(:rh),
      closing_balance: 60000,
      budget_amount: 50000,
      children_balances: []
    )

    assert balance.over_budget?
  end

  test "over_budget? returns false when within budget" do
    balance = Reports::CostCenterReportService::CostCenterBalance.new(
      cost_center: cost_centers(:rh),
      closing_balance: 30000,
      budget_amount: 50000,
      children_balances: []
    )

    assert_not balance.over_budget?
  end
end
