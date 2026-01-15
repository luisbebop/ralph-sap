# frozen_string_literal: true

require "test_helper"

class CostCenterTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
    Current.company = @company
  end

  teardown do
    Current.company = nil
  end

  test "valid cost center" do
    cost_center = CostCenter.new(
      company: @company,
      code: "300",
      name: "Producao",
      classification_level: :analytical,
      active: true
    )
    assert cost_center.valid?
  end

  test "requires code" do
    cost_center = CostCenter.new(
      company: @company,
      name: "Test",
      classification_level: :analytical
    )
    assert_not cost_center.valid?
    assert_includes cost_center.errors[:code], "can't be blank"
  end

  test "requires name" do
    cost_center = CostCenter.new(
      company: @company,
      code: "300",
      classification_level: :analytical
    )
    assert_not cost_center.valid?
    assert_includes cost_center.errors[:name], "can't be blank"
  end

  test "code must be unique within company" do
    existing = cost_centers(:administrativo)
    cost_center = CostCenter.new(
      company: @company,
      code: existing.code,
      name: "Duplicate Code",
      classification_level: :analytical
    )
    assert_not cost_center.valid?
    assert_includes cost_center.errors[:code], "ja existe nesta empresa"
  end

  test "parent must be synthetic" do
    analytical = cost_centers(:rh)
    cost_center = CostCenter.new(
      company: @company,
      code: "100.01.01",
      name: "Sub RH",
      parent: analytical,
      classification_level: :analytical
    )
    assert_not cost_center.valid?
    assert_includes cost_center.errors[:parent], "deve ser um centro de custo sintetico (grupo)"
  end

  test "full_name returns code and name" do
    cc = cost_centers(:rh)
    assert_equal "100.01 - Recursos Humanos", cc.full_name
  end

  test "synthetic? returns true for synthetic cost centers" do
    cc = cost_centers(:administrativo)
    assert cc.synthetic?
    assert_not cc.analytical?
  end

  test "analytical? returns true for analytical cost centers" do
    cc = cost_centers(:rh)
    assert cc.analytical?
    assert_not cc.synthetic?
  end

  test "ancestors returns parent hierarchy" do
    rh = cost_centers(:rh)
    administrativo = cost_centers(:administrativo)
    assert_equal [administrativo], rh.ancestors
  end

  test "descendants returns all children recursively" do
    administrativo = cost_centers(:administrativo)
    descendants = administrativo.descendants
    assert_includes descendants, cost_centers(:rh)
    assert_includes descendants, cost_centers(:ti)
  end

  test "depth returns hierarchy level" do
    administrativo = cost_centers(:administrativo)
    rh = cost_centers(:rh)
    assert_equal 0, administrativo.depth
    assert_equal 1, rh.depth
  end

  test "can_be_parent? returns true for active synthetic" do
    cc = cost_centers(:administrativo)
    assert cc.can_be_parent?
  end

  test "can_be_parent? returns false for analytical" do
    cc = cost_centers(:rh)
    assert_not cc.can_be_parent?
  end

  test "budget_utilization calculates percentage" do
    cc = cost_centers(:rh)
    cc.update!(current_balance: 25000)
    assert_equal 50.0, cc.budget_utilization
  end

  test "over_budget? returns true when balance exceeds budget" do
    cc = cost_centers(:rh)
    cc.update!(current_balance: 60000) # budget is 50000
    assert cc.over_budget?
  end

  test "over_budget? returns false when within budget" do
    cc = cost_centers(:rh)
    cc.update!(current_balance: 25000)
    assert_not cc.over_budget?
  end

  test "total_balance sums children for synthetic" do
    administrativo = cost_centers(:administrativo)
    rh = cost_centers(:rh)
    ti = cost_centers(:ti)
    rh.update!(current_balance: 10000)
    ti.update!(current_balance: 5000)

    assert_equal 15000, administrativo.total_balance
  end

  test "active scope returns only active cost centers" do
    active_count = @company.cost_centers.active.count
    all_count = @company.cost_centers.count
    assert active_count < all_count
  end

  test "roots scope returns only root cost centers" do
    roots = @company.cost_centers.roots
    roots.each do |cc|
      assert_nil cc.parent_id
    end
  end

  test "analytical_only scope returns analytical cost centers" do
    analytical = @company.cost_centers.analytical_only
    analytical.each do |cc|
      assert cc.analytical?
    end
  end

  test "synthetic_only scope returns synthetic cost centers" do
    synthetic = @company.cost_centers.synthetic_only
    synthetic.each do |cc|
      assert cc.synthetic?
    end
  end
end
