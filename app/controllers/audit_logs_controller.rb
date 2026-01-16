# frozen_string_literal: true

class AuditLogsController < ApplicationController
  before_action :authenticate_user!
  before_action :require_company!

  def index
    @versions = PaperTrail::Version
      .where(company_id: current_company.id)
      .order(created_at: :desc)
      .includes(:item)

    # Filter by model type
    if params[:item_type].present?
      @versions = @versions.where(item_type: params[:item_type])
    end

    # Filter by event type
    if params[:event].present?
      @versions = @versions.where(event: params[:event])
    end

    # Filter by user
    if params[:user_id].present?
      @versions = @versions.where(whodunnit: params[:user_id])
    end

    # Filter by date range
    if params[:start_date].present?
      @versions = @versions.where("created_at >= ?", Date.parse(params[:start_date]).beginning_of_day)
    end

    if params[:end_date].present?
      @versions = @versions.where("created_at <= ?", Date.parse(params[:end_date]).end_of_day)
    end

    # Search in object changes
    if params[:search].present?
      search_term = "%#{params[:search]}%"
      @versions = @versions.where(
        "object LIKE ? OR object_changes LIKE ?",
        search_term, search_term
      )
    end

    @versions = @versions.page(params[:page]).per(25)

    # Stats for summary cards
    @total_versions = PaperTrail::Version.where(company_id: current_company.id).count
    @today_versions = PaperTrail::Version.where(company_id: current_company.id)
                                         .where("created_at >= ?", Date.current.beginning_of_day).count
    @users_count = PaperTrail::Version.where(company_id: current_company.id)
                                      .distinct.count(:whodunnit)

    # Get available model types for filter
    @available_types = PaperTrail::Version
      .where(company_id: current_company.id)
      .distinct.pluck(:item_type)
      .sort

    # Get users for filter
    @available_users = User.where(id: PaperTrail::Version
      .where(company_id: current_company.id)
      .distinct.pluck(:whodunnit))
  end

  def show
    @version = PaperTrail::Version.find(params[:id])

    # Security: Ensure version belongs to current company
    unless @version.company_id == current_company.id
      redirect_to audit_logs_path, alert: "Registro nao encontrado."
      return
    end

    @item = @version.item
    @changes = parse_changes(@version)
    @user = User.find_by(id: @version.whodunnit)
  end

  private

  def parse_changes(version)
    return {} unless version.object_changes.present?

    begin
      changes = YAML.safe_load(
        version.object_changes,
        permitted_classes: [ActiveSupport::TimeWithZone, Time, Date, BigDecimal, Symbol]
      )

      formatted = {}
      changes.each do |attribute, values|
        next if attribute.in?(%w[updated_at])

        old_value, new_value = values
        formatted[attribute] = {
          old: format_value(attribute, old_value),
          new: format_value(attribute, new_value)
        }
      end

      formatted
    rescue StandardError => e
      Rails.logger.error "Error parsing version changes: #{e.message}"
      {}
    end
  end

  def format_value(attribute, value)
    return "-" if value.nil?

    case attribute
    when /_at$/, /_date$/
      if value.is_a?(Time) || value.is_a?(DateTime)
        value.strftime("%d/%m/%Y %H:%M")
      elsif value.is_a?(Date)
        value.strftime("%d/%m/%Y")
      else
        value.to_s
      end
    when /amount$/, /balance$/, /total$/, /value$/
      format_currency(value)
    when /status$/
      value.to_s.humanize
    else
      value.to_s.truncate(100)
    end
  rescue StandardError
    value.to_s
  end

  def format_currency(value)
    ActionController::Base.helpers.number_to_currency(
      value || 0,
      unit: "R$ ",
      separator: ",",
      delimiter: ".",
      precision: 2
    )
  end
end
