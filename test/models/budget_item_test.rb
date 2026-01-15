# frozen_string_literal: true

require "test_helper"

class BudgetItemTest < ActiveSupport::TestCase
  def setup
    @company = companies(:default)
    @budget = budgets(:budget_2026_draft)
    @account = accounts(:revenue)
    @expense_account = accounts(:expenses)
    Current.company = @company
  end

  def teardown
    Current.company = nil
  end

  # ============================================
  # Validations
  # ============================================

  test "should be valid with required attributes" do
    # Use a cost account to avoid conflict with revenue_item_draft fixture which uses revenue account
    item = BudgetItem.new(
      budget: @budget,
      company: @company,
      account: accounts(:cost)
    )
    assert item.valid?, "BudgetItem should be valid. Errors: #{item.errors.full_messages.inspect}"
  end

  test "should require account" do
    item = BudgetItem.new(budget: @budget, company: @company)
    assert_not item.valid?
    assert_includes item.errors[:account_id], "can't be blank"
  end

  test "should require unique account per budget and cost center" do
    existing = budget_items(:revenue_item_draft)
    item = BudgetItem.new(
      budget: existing.budget,
      company: @company,
      account: existing.account,
      cost_center: existing.cost_center
    )
    assert_not item.valid?
    assert_includes item.errors[:account_id], "ja existe um item para esta conta e centro de custo"
  end

  test "should allow same account with different cost center" do
    existing = budget_items(:revenue_item_draft)
    cost_center = cost_centers(:rh)
    item = BudgetItem.new(
      budget: existing.budget,
      company: @company,
      account: existing.account,
      cost_center: cost_center
    )
    assert item.valid?
  end

  test "should not allow negative amounts" do
    item = BudgetItem.new(
      budget: @budget,
      company: @company,
      account: @expense_account,
      january: -100
    )
    assert_not item.valid?
    assert_includes item.errors[:january], "nao pode ser negativo"
  end

  # ============================================
  # Annual Total Calculation
  # ============================================

  test "should calculate annual_total from monthly amounts" do
    # Use expense account to avoid conflict with revenue_item_draft fixture
    item = BudgetItem.new(
      budget: @budget,
      company: @company,
      account: @expense_account,
      january: 1000,
      february: 1000,
      march: 1000,
      april: 1000,
      may: 1000,
      june: 1000,
      july: 1000,
      august: 1000,
      september: 1000,
      october: 1000,
      november: 1000,
      december: 1000
    )
    item.save!
    assert_equal 12000.to_d, item.annual_total
  end

  test "should recalculate annual_total on update" do
    item = budget_items(:revenue_item_draft)
    item.january = 5000
    item.february = 5000
    item.save!
    assert_equal 10000.to_d, item.annual_total
  end

  # ============================================
  # Month Amount Access
  # ============================================

  test "month_amount with integer should return correct value" do
    item = budget_items(:revenue_item_sales)
    assert_equal 10000.to_d, item.month_amount(1)  # January
    assert_equal 10000.to_d, item.month_amount(12) # December
  end

  test "month_amount with string should return correct value" do
    item = budget_items(:revenue_item_sales)
    assert_equal 10000.to_d, item.month_amount("january")
    assert_equal 10000.to_d, item.month_amount("FEBRUARY")
  end

  test "set_month_amount should update the correct month" do
    item = budget_items(:revenue_item_draft)
    item.set_month_amount(1, 5000)
    assert_equal 5000.to_d, item.january

    item.set_month_amount("february", 3000)
    assert_equal 3000.to_d, item.february
  end

  # ============================================
  # Display Methods
  # ============================================

  test "display_name should show account name" do
    item = budget_items(:revenue_item_sales)
    assert_includes item.display_name, item.account.code
    assert_includes item.display_name, item.account.name
  end

  test "display_name with cost center should include it" do
    item = BudgetItem.new(
      budget: @budget,
      company: @company,
      account: @account,
      cost_center: cost_centers(:rh)
    )
    assert_includes item.display_name, item.cost_center.full_name
  end

  test "formatted_annual_total should return Brazilian currency format" do
    item = budget_items(:revenue_item_sales)
    assert_equal "R$ 120.000,00", item.formatted_annual_total
  end

  test "formatted_month_amount should return Brazilian currency format" do
    item = budget_items(:revenue_item_sales)
    assert_equal "R$ 10.000,00", item.formatted_month_amount(1)
  end

  # ============================================
  # Distribution Methods
  # ============================================

  test "distribute_evenly! should split amount across all months" do
    item = BudgetItem.create!(
      budget: @budget,
      company: @company,
      account: @expense_account
    )
    item.distribute_evenly!(12000)

    assert_equal 1000.to_d, item.january
    assert_equal 1000.to_d, item.june
    assert_equal 1000.to_d, item.december
    assert_equal 12000.to_d, item.annual_total
  end

  test "distribute_evenly! should handle remainder on last month" do
    item = BudgetItem.create!(
      budget: @budget,
      company: @company,
      account: @expense_account
    )
    item.distribute_evenly!(1000)

    # 1000 / 12 = 83.33 per month, remainder goes to December
    assert_equal 83.33.to_d, item.january
    assert_equal 83.33.to_d, item.november
    assert_equal (1000 - (83.33 * 11)).to_d.round(2), item.december.round(2)
  end

  test "distribute_by_weights! should apply percentages" do
    item = BudgetItem.create!(
      budget: @budget,
      company: @company,
      account: @expense_account
    )
    # Simple weights: 10% each month except January at 0% and December at 10%
    weights = [0, 10, 10, 10, 10, 10, 10, 10, 10, 10, 0, 10]
    item.distribute_by_weights!(10000, weights)

    assert_equal 0.to_d, item.january
    assert_equal 1000.to_d, item.february
    assert_equal 0.to_d, item.november
    assert_equal 1000.to_d, item.december
  end

  test "distribute_by_weights! should raise error if not 12 weights" do
    item = budget_items(:revenue_item_draft)
    assert_raises(ArgumentError) do
      item.distribute_by_weights!(10000, [10, 10, 10])
    end
  end

  test "apply_percentage! should increase all months" do
    item = BudgetItem.create!(
      budget: @budget,
      company: @company,
      account: @expense_account,
      january: 1000,
      february: 1000,
      march: 1000,
      april: 1000,
      may: 1000,
      june: 1000,
      july: 1000,
      august: 1000,
      september: 1000,
      october: 1000,
      november: 1000,
      december: 1000
    )
    item.apply_percentage!(10) # 10% increase

    assert_equal 1100.to_d, item.january
    assert_equal 1100.to_d, item.december
    assert_equal 13200.to_d, item.annual_total
  end

  # ============================================
  # Copy Methods
  # ============================================

  test "copy_from! should copy all monthly amounts" do
    source = budget_items(:revenue_item_sales)
    target = BudgetItem.create!(
      budget: @budget,
      company: @company,
      account: @expense_account
    )

    target.copy_from!(source)

    BudgetItem::MONTHS.each do |month|
      assert_equal source.month_amount(month), target.month_amount(month)
    end
  end

  # ============================================
  # Account Type Detection
  # ============================================

  test "revenue? should return true for revenue accounts" do
    item = budget_items(:revenue_item_sales)
    assert item.revenue?
    assert_not item.expense?
    assert_not item.cost?
  end

  test "expense? should return true for expense accounts" do
    item = budget_items(:expense_item_admin)
    assert item.expense?
    assert_not item.revenue?
    assert_not item.cost?
  end

  test "cost? should return true for cost accounts" do
    item = budget_items(:cost_item_products)
    assert item.cost?
    assert_not item.revenue?
    assert_not item.expense?
  end

  # ============================================
  # Helper Methods
  # ============================================

  test "has_values? should return true if annual_total > 0" do
    item = budget_items(:revenue_item_sales)
    assert item.has_values?

    item = budget_items(:revenue_item_draft)
    assert_not item.has_values?
  end

  test "has_value_for_month? should check specific month" do
    item = budget_items(:revenue_item_sales)
    assert item.has_value_for_month?(1)

    item = budget_items(:revenue_item_draft)
    assert_not item.has_value_for_month?(1)
  end

  test "monthly_amounts should return hash of all months" do
    item = budget_items(:revenue_item_sales)
    amounts = item.monthly_amounts

    assert_kind_of Hash, amounts
    assert_equal 12, amounts.keys.length
    assert_equal 10000.to_d, amounts["january"]
  end

  test "monthly_amounts_array should return array of 12 values" do
    item = budget_items(:revenue_item_sales)
    amounts = item.monthly_amounts_array

    assert_kind_of Array, amounts
    assert_equal 12, amounts.length
    assert amounts.all? { |a| a == 10000.to_d }
  end

  # ============================================
  # Scopes
  # ============================================

  test "active scope should filter active items" do
    active = BudgetItem.active
    assert active.all?(&:active?)
  end

  test "by_account_type scope should filter by type" do
    revenue_items = BudgetItem.by_account_type(:revenue)
    assert revenue_items.all?(&:revenue?)
  end

  test "revenue_items scope should return only revenue items" do
    items = BudgetItem.revenue_items
    assert items.all?(&:revenue?)
  end

  test "expense_items scope should return only expense items" do
    items = BudgetItem.expense_items
    assert items.all?(&:expense?)
  end

  test "cost_items scope should return only cost items" do
    items = BudgetItem.cost_items
    assert items.all?(&:cost?)
  end
end
