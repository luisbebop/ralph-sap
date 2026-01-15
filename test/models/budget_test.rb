# frozen_string_literal: true

require "test_helper"

class BudgetTest < ActiveSupport::TestCase
  def setup
    @company = companies(:default)
    @user = users(:default)
    Current.company = @company
  end

  def teardown
    Current.company = nil
  end

  # ============================================
  # Validations
  # ============================================

  test "should be valid with all required attributes" do
    budget = Budget.new(
      company: @company,
      name: "Test Budget",
      year: 2030,  # Use a year not in fixtures
      version: "1.0"
    )
    assert budget.valid?, "Budget should be valid. Errors: #{budget.errors.full_messages.inspect}"
  end

  test "should require name" do
    budget = Budget.new(company: @company, year: 2026, version: "1.0")
    assert_not budget.valid?
    assert_includes budget.errors[:name], "can't be blank"
  end

  test "should require year" do
    budget = Budget.new(company: @company, name: "Test", version: "1.0")
    assert_not budget.valid?
    assert_includes budget.errors[:year], "can't be blank"
  end

  test "should require year greater than 2000" do
    budget = Budget.new(company: @company, name: "Test", year: 1999, version: "1.0")
    assert_not budget.valid?
    assert_includes budget.errors[:year], "must be greater than 2000"
  end

  test "should require year less than 2100" do
    budget = Budget.new(company: @company, name: "Test", year: 2101, version: "1.0")
    assert_not budget.valid?
    assert_includes budget.errors[:year], "must be less than 2100"
  end

  test "should require unique year and version per company" do
    existing = budgets(:budget_2026_draft)
    budget = Budget.new(
      company: @company,
      name: "Duplicate",
      year: existing.year,
      version: existing.version
    )
    assert_not budget.valid?
    assert_includes budget.errors[:year], "ja existe um orcamento para este ano e versao"
  end

  test "should allow same year with different version" do
    existing = budgets(:budget_2026_draft)
    budget = Budget.new(
      company: @company,
      name: "New Version",
      year: existing.year,
      version: "2.0"
    )
    assert budget.valid?
  end

  test "should require rejection_reason when status is rejected" do
    budget = budgets(:budget_2025_submitted)
    budget.status = :rejected
    budget.rejection_reason = nil
    assert_not budget.valid?
    assert_includes budget.errors[:rejection_reason], "e obrigatorio quando o orcamento e rejeitado"
  end

  # ============================================
  # Status Workflow
  # ============================================

  test "should default to draft status" do
    budget = Budget.new(company: @company, name: "Test", year: 2027, version: "1.0")
    assert budget.draft?
  end

  test "should be editable when draft" do
    budget = budgets(:budget_2026_draft)
    assert budget.editable?
  end

  test "should not be editable when approved" do
    budget = budgets(:budget_2025_approved)
    assert_not budget.editable?
  end

  test "should not be editable when locked" do
    budget = budgets(:budget_2024_locked)
    assert_not budget.editable?
  end

  test "can_submit? should be true for draft budgets" do
    budget = budgets(:budget_2026_draft)
    assert budget.can_submit?
  end

  test "can_submit? should be false for approved budgets" do
    budget = budgets(:budget_2025_approved)
    assert_not budget.can_submit?
  end

  test "can_approve? should be true for submitted budgets" do
    budget = budgets(:budget_2025_submitted)
    assert budget.can_approve?
  end

  test "can_approve? should be false for draft budgets" do
    budget = budgets(:budget_2026_draft)
    assert_not budget.can_approve?
  end

  test "can_lock? should be true for approved budgets" do
    budget = budgets(:budget_2025_approved)
    assert budget.can_lock?
  end

  test "can_unlock? should be true for locked budgets" do
    budget = budgets(:budget_2024_locked)
    assert budget.can_unlock?
  end

  # ============================================
  # Status Transitions
  # ============================================

  test "submit! should change status from draft to submitted" do
    budget = budgets(:budget_2026_draft)
    assert budget.submit!
    assert budget.submitted?
    assert_not_nil budget.submitted_at
  end

  test "approve! should change status from submitted to approved" do
    budget = budgets(:budget_2025_submitted)
    assert budget.approve!(@user)
    assert budget.approved?
    assert_equal @user, budget.approved_by
    assert_not_nil budget.approved_at
  end

  test "reject! should change status from submitted to rejected" do
    budget = budgets(:budget_2025_submitted)
    assert budget.reject!("Valores incorretos")
    assert budget.rejected?
    assert_equal "Valores incorretos", budget.rejection_reason
    assert_not_nil budget.rejected_at
  end

  test "lock! should change status from approved to locked" do
    budget = budgets(:budget_2025_approved)
    assert budget.lock!
    assert budget.locked?
    assert_not_nil budget.locked_at
  end

  test "unlock! should change status from locked to approved" do
    budget = budgets(:budget_2024_locked)
    assert budget.unlock!
    assert budget.approved?
    assert_nil budget.locked_at
  end

  # ============================================
  # Status Labels and Colors
  # ============================================

  test "status_label should return Portuguese label" do
    assert_equal "Rascunho", budgets(:budget_2026_draft).status_label
    assert_equal "Enviado", budgets(:budget_2025_submitted).status_label
    assert_equal "Aprovado", budgets(:budget_2025_approved).status_label
    assert_equal "Bloqueado", budgets(:budget_2024_locked).status_label
  end

  test "status_color should return appropriate color" do
    assert_equal "gray", budgets(:budget_2026_draft).status_color
    assert_equal "yellow", budgets(:budget_2025_submitted).status_color
    assert_equal "green", budgets(:budget_2025_approved).status_color
    assert_equal "blue", budgets(:budget_2024_locked).status_color
  end

  # ============================================
  # Display and Formatting
  # ============================================

  test "display_name should include name, year and version" do
    budget = budgets(:budget_2026_draft)
    assert_equal "Orcamento 2026 - 2026 (v1.0)", budget.display_name
  end

  test "formatted_total_revenue should return Brazilian currency format" do
    budget = budgets(:budget_2025_approved)
    assert_equal "R$ 120.000,00", budget.formatted_total_revenue
  end

  test "formatted_net_result should return Brazilian currency format" do
    budget = budgets(:budget_2025_approved)
    assert_equal "R$ 20.000,00", budget.formatted_net_result
  end

  # ============================================
  # Profit/Loss Detection
  # ============================================

  test "profit? should be true when net_result is positive" do
    budget = budgets(:budget_2025_approved)
    assert budget.profit?
    assert_not budget.loss?
  end

  test "loss? should be true when net_result is negative" do
    budget = Budget.new(
      company: @company,
      name: "Loss Budget",
      year: 2027,
      version: "1.0",
      net_result: -5000
    )
    assert budget.loss?
    assert_not budget.profit?
  end

  # ============================================
  # Scopes
  # ============================================

  test "ordered scope should order by year desc, version desc" do
    budgets = @company.budgets.ordered
    years = budgets.map(&:year)
    assert_equal years, years.sort.reverse
  end

  test "for_year scope should filter by year" do
    budgets = @company.budgets.for_year(2025)
    assert budgets.all? { |b| b.year == 2025 }
  end

  test "active_budgets scope should include approved and locked" do
    active = @company.budgets.active_budgets
    assert active.all? { |b| b.approved? || b.locked? }
  end

  test "editable scope should include draft and rejected" do
    editable = @company.budgets.editable
    assert editable.all? { |b| b.draft? || b.rejected? }
  end

  test "pending_approval scope should include submitted" do
    pending = @company.budgets.pending_approval
    assert pending.all?(&:submitted?)
  end

  # ============================================
  # Monthly Calculations
  # ============================================

  test "month_total should sum all items for a month" do
    budget = budgets(:budget_2025_approved)
    # With fixtures, january has: revenue 10000, expense 5000, cost 1500
    total = budget.month_total(1)
    assert_equal 16500.to_d, total
  end

  test "revenue_for_month should sum only revenue items" do
    budget = budgets(:budget_2025_approved)
    revenue = budget.revenue_for_month(1)
    assert_equal 10000.to_d, revenue
  end

  test "expense_for_month should sum only expense items" do
    budget = budgets(:budget_2025_approved)
    expense = budget.expense_for_month(1)
    assert_equal 5000.to_d, expense
  end

  test "cost_for_month should sum only cost items" do
    budget = budgets(:budget_2025_approved)
    cost = budget.cost_for_month(1)
    assert_equal 1500.to_d, cost
  end

  test "net_result_for_month should calculate correctly" do
    budget = budgets(:budget_2025_approved)
    # January: revenue 10000 - expense 5000 - cost 1500 = 3500
    net = budget.net_result_for_month(1)
    assert_equal 3500.to_d, net
  end
end
