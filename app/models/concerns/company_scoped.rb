# frozen_string_literal: true

# CompanyScoped concern for multi-tenant models
# Include this concern in any model that should be scoped to a company
#
# Usage:
#   class Account < ApplicationRecord
#     include CompanyScoped
#   end
#
module CompanyScoped
  extend ActiveSupport::Concern

  included do
    belongs_to :company

    validates :company, presence: true

    # Default scope to current company (must be set via Current.company)
    default_scope { where(company: Current.company) if Current.company }

    # Scope to specific company
    scope :for_company, ->(company) { unscoped.where(company: company) }
  end

  class_methods do
    # Create record for the current company
    def create_for_current_company(attributes = {})
      create(attributes.merge(company: Current.company))
    end

    # Create record for a specific company
    def create_for_company(company, attributes = {})
      create(attributes.merge(company: company))
    end
  end
end
