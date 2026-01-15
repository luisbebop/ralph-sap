# frozen_string_literal: true

# Current holds thread-local attributes for the current request
# Used for multi-tenant scoping and audit trails
#
# Usage in controllers:
#   Current.company = current_user.active_company
#   Current.user = current_user
#
# Usage in models:
#   default_scope { where(company: Current.company) if Current.company }
#
class Current < ActiveSupport::CurrentAttributes
  attribute :user, :company

  # Set both user and company at once
  def user=(user)
    super
    self.company = user&.active_company
  end
end
