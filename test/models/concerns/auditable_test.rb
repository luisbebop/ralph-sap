# frozen_string_literal: true

require "test_helper"

class AuditableTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
    @user = users(:admin)
    Current.company = @company
    Current.user = @user

    # Ensure PaperTrail is enabled for tests
    PaperTrail.enabled = true
  end

  teardown do
    Current.reset
  end

  # Test that Auditable concern adds PaperTrail functionality
  test "model with Auditable has versions association" do
    account = Account.new(
      company: @company,
      code: "9.99.99.999",
      name: "Test Account",
      account_type: :asset,
      nature: :debit,
      classification_level: :analytical
    )

    assert account.respond_to?(:versions)
    assert account.respond_to?(:paper_trail)
  end

  test "creates version on model create" do
    assert_difference -> { PaperTrail::Version.count } do
      Account.create!(
        company: @company,
        code: "9.99.99.001",
        name: "New Audit Test Account",
        account_type: :asset,
        nature: :debit,
        classification_level: :analytical
      )
    end
  end

  test "creates version on model update" do
    account = Account.create!(
      company: @company,
      code: "9.99.99.002",
      name: "Account for Update Test",
      account_type: :asset,
      nature: :debit,
      classification_level: :analytical
    )

    assert_difference -> { PaperTrail::Version.count } do
      account.update!(name: "Updated Account Name")
    end
  end

  test "creates version on model destroy" do
    # Create an analytical account that can be destroyed
    account = Account.create!(
      company: @company,
      code: "9.99.99.003",
      name: "Account to Delete",
      account_type: :asset,
      nature: :debit,
      classification_level: :analytical
    )

    # Need to ensure no dependencies before destroying
    assert_difference -> { PaperTrail::Version.count } do
      account.destroy!
    end
  end

  test "version records event type correctly" do
    account = Account.create!(
      company: @company,
      code: "9.99.99.004",
      name: "Event Test Account",
      account_type: :asset,
      nature: :debit,
      classification_level: :analytical
    )

    create_version = account.versions.last
    assert_equal "create", create_version.event

    account.update!(name: "Changed Name")
    update_version = account.versions.last
    assert_equal "update", update_version.event
  end

  test "version stores company_id metadata" do
    account = Account.create!(
      company: @company,
      code: "9.99.99.005",
      name: "Company Metadata Test Account",
      account_type: :asset,
      nature: :debit,
      classification_level: :analytical
    )

    version = account.versions.last
    assert_equal @company.id, version.company_id
  end

  test "version stores user_name and user_email metadata" do
    account = Account.create!(
      company: @company,
      code: "9.99.99.006",
      name: "User Metadata Test Account",
      account_type: :asset,
      nature: :debit,
      classification_level: :analytical
    )

    version = account.versions.last
    assert_equal @user.name, version.user_name
    assert_equal @user.email, version.user_email
  end

  test "audit_history returns versions in descending order" do
    account = Account.create!(
      company: @company,
      code: "9.99.99.007",
      name: "History Test Account",
      account_type: :asset,
      nature: :debit,
      classification_level: :analytical
    )

    3.times do |i|
      sleep(0.01) # Small delay to ensure different timestamps
      account.update!(name: "Updated #{i + 1}")
    end

    history = account.audit_history
    assert_equal 4, history.count # 1 create + 3 updates

    # Check descending order by ID (more reliable than timestamp for quick operations)
    ids = history.map(&:id)
    assert_equal ids.sort.reverse, ids
  end

  test "recent_audit_entries limits results" do
    account = Account.create!(
      company: @company,
      code: "9.99.99.008",
      name: "Limit Test Account",
      account_type: :asset,
      nature: :debit,
      classification_level: :analytical
    )

    5.times do |i|
      account.update!(name: "Updated #{i + 1}")
    end

    recent = account.recent_audit_entries(3)
    assert_equal 3, recent.count
  end

  test "audit_entries_by_event filters by event type" do
    account = Account.create!(
      company: @company,
      code: "9.99.99.009",
      name: "Event Filter Test Account",
      account_type: :asset,
      nature: :debit,
      classification_level: :analytical
    )

    account.update!(name: "Changed")
    account.update!(name: "Changed Again")

    creates = account.audit_entries_by_event("create")
    updates = account.audit_entries_by_event("update")

    assert_equal 1, creates.count
    assert_equal 2, updates.count
  end

  test "skip updated_at changes only" do
    account = Account.create!(
      company: @company,
      code: "9.99.99.010",
      name: "Skip Test Account",
      account_type: :asset,
      nature: :debit,
      classification_level: :analytical
    )

    initial_count = account.versions.count

    # Only updating updated_at should not create a version
    # This is controlled by the skip: [:updated_at] in the concern
    account.touch

    # Note: touch also updates updated_at, but since we skip it,
    # we should not see a new version unless other attributes changed
    # The exact behavior depends on PaperTrail configuration
    assert_equal initial_count, account.versions.count
  end

  # Class method tests
  test "audit_log_for_company returns versions for specific company" do
    # Create account in current company
    account = Account.create!(
      company: @company,
      code: "9.99.99.011",
      name: "Company Log Test",
      account_type: :asset,
      nature: :debit,
      classification_level: :analytical
    )

    versions = Account.audit_log_for_company(@company.id)
    assert versions.any?
    assert versions.all? { |v| v.company_id == @company.id || v.company_id.nil? }
  end

  test "full_audit_log returns all versions for model type" do
    Account.create!(
      company: @company,
      code: "9.99.99.012",
      name: "Full Log Test",
      account_type: :asset,
      nature: :debit,
      classification_level: :analytical
    )

    versions = Account.full_audit_log
    assert versions.any?
    assert versions.all? { |v| v.item_type == "Account" }
  end
end
