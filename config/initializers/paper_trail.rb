# frozen_string_literal: true

# PaperTrail configuration for audit trail
# https://github.com/paper-trail-gem/paper_trail

PaperTrail.config.enabled = true
PaperTrail.config.has_paper_trail_defaults = {
  on: [:create, :update, :destroy],
  versions: { class_name: "PaperTrail::Version" }
}

# Serializer configuration
# Using YAML for compatibility across SQLite (dev/test) and PostgreSQL (production)
PaperTrail.config.serializer = PaperTrail::Serializers::YAML

# Store object changes (diff) alongside the full object
PaperTrail.config.object_changes_adapter = nil

# Version number for tracking schema changes
PaperTrail.config.version_limit = nil

# Silence the ActiveRecord 8 compatibility warning in development
# PaperTrail 15.2 works fine with Rails 8, just not officially documented yet
if Rails.env.development? || Rails.env.test?
  ENV["PT_SILENCE_AR_COMPAT_WARNING"] = "1"
end
