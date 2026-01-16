# frozen_string_literal: true

# Provides audit trail functionality using PaperTrail
# Models including this concern will automatically track all changes
# with metadata including user, company, IP address, and request info.
#
# Usage:
#   class JournalEntry < ApplicationRecord
#     include Auditable
#   end
#
# To skip versioning for a specific operation:
#   record.paper_trail.without_versioning { record.update!(column: value) }
#
# To get audit history:
#   record.versions
#   record.paper_trail.previous_version
#
module Auditable
  extend ActiveSupport::Concern

  included do
    has_paper_trail(
      meta: {
        company_id: :paper_trail_company_id,
        user_name: :paper_trail_user_name,
        user_email: :paper_trail_user_email
      },
      skip: [:updated_at] # Don't create version just for timestamp changes
    )
  end

  # Returns the company_id for the audit trail metadata
  # Uses the record's company if available, falls back to Current.company
  def paper_trail_company_id
    if respond_to?(:company_id) && company_id.present?
      company_id
    elsif defined?(Current) && Current.company
      Current.company.id
    end
  end

  # Returns the current user's name for the audit trail
  def paper_trail_user_name
    if defined?(Current) && Current.user
      Current.user.name
    end
  end

  # Returns the current user's email for the audit trail
  def paper_trail_user_email
    if defined?(Current) && Current.user
      Current.user.email
    end
  end

  # Get all audit history versions for this record
  def audit_history
    versions.reorder(created_at: :desc, id: :desc)
  end

  # Get the last N audit entries
  def recent_audit_entries(limit = 10)
    audit_history.limit(limit)
  end

  # Get audit entries for a specific date range
  def audit_entries_between(start_date, end_date)
    versions.where(created_at: start_date..end_date).order(created_at: :desc)
  end

  # Get audit entries by event type (create, update, destroy)
  def audit_entries_by_event(event)
    versions.where(event: event).order(created_at: :desc)
  end

  # Get the user who made a specific change
  def audit_user_for_version(version)
    return nil unless version.whodunnit.present?

    User.find_by(id: version.whodunnit)
  end

  # Format version changes for display
  def format_version_changes(version)
    return {} unless version.object_changes.present?

    changes = YAML.load(version.object_changes, permitted_classes: [ActiveSupport::TimeWithZone, Time, Date, BigDecimal, Symbol])
    formatted = {}

    changes.each do |attribute, values|
      next if attribute.in?(%w[updated_at created_at])

      old_value, new_value = values
      formatted[attribute] = {
        old: format_audit_value(attribute, old_value),
        new: format_audit_value(attribute, new_value)
      }
    end

    formatted
  end

  private

  # Format a single value for audit display
  def format_audit_value(attribute, value)
    return "-" if value.nil?

    case attribute
    when /_at$/, /_date$/
      value.is_a?(Time) || value.is_a?(DateTime) ? I18n.l(value, format: :short) : value.to_s
    when /amount$/, /balance$/, /total$/, /value$/
      ActionController::Base.helpers.number_to_currency(value, unit: "R$ ", separator: ",", delimiter: ".")
    when /status$/
      value.to_s.humanize
    else
      value.to_s
    end
  rescue StandardError
    value.to_s
  end

  class_methods do
    # Get all versions for this model class within a company
    def audit_log_for_company(company_id)
      PaperTrail::Version.where(
        item_type: name,
        company_id: company_id
      ).order(created_at: :desc)
    end

    # Get versions created by a specific user
    def audit_log_for_user(user_id)
      PaperTrail::Version.where(
        item_type: name,
        whodunnit: user_id.to_s
      ).order(created_at: :desc)
    end

    # Get all versions for this model class
    def full_audit_log
      PaperTrail::Version.where(item_type: name).order(created_at: :desc)
    end
  end
end
