# frozen_string_literal: true

module Financial
  class PayablesController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!
    before_action :set_payable, only: %i[show edit update destroy pay cancel]

    def index
      @payables = current_company.payables.includes(:entity, :installments).ordered

      # Filter by status
      if params[:status].present?
        @payables = @payables.by_status(params[:status])
      end

      # Filter by entity
      if params[:entity_id].present?
        @payables = @payables.by_entity(params[:entity_id])
      end

      # Filter by date range
      if params[:start_date].present? && params[:end_date].present?
        @payables = @payables.by_date_range(params[:start_date], params[:end_date])
      elsif params[:period].present?
        case params[:period]
        when "today"
          @payables = @payables.where(due_date: Date.current)
        when "this_week"
          @payables = @payables.where(due_date: Date.current..Date.current.end_of_week)
        when "this_month"
          @payables = @payables.where(due_date: Date.current.beginning_of_month..Date.current.end_of_month)
        when "overdue"
          @payables = @payables.pending.where("due_date < ?", Date.current)
        end
      end

      # Search
      if params[:search].present?
        term = "%#{params[:search]}%"
        @payables = @payables.joins(:entity).where(
          "payables.payable_number::text LIKE ? OR payables.description LIKE ? OR entities.name LIKE ?",
          term, term, term
        )
      end

      @status_filter = params[:status]
      @entity_filter = params[:entity_id]
      @period_filter = params[:period]
      @search_term = params[:search]

      # Summary stats
      @summary = {
        total_pending: current_company.payables.pending.sum(:net_amount),
        total_overdue: current_company.payables.overdue.sum(:net_amount) +
                       current_company.payables.pending.where("due_date < ?", Date.current).sum(:net_amount),
        total_paid_month: current_company.payables.paid
                           .where(updated_at: Date.current.beginning_of_month..Date.current.end_of_month)
                           .sum(:net_amount),
        count_pending: current_company.payables.pending.count,
        count_overdue: current_company.payables.overdue.count +
                       current_company.payables.pending.where("due_date < ?", Date.current).count
      }
    end

    def show
      @installments = @payable.installments.ordered
      @bank_accounts = current_company.accounts.analytical.active
                        .where("code LIKE ? OR code LIKE ?", "1.01.01%", "1.01.01.%")
                        .ordered
    end

    def new
      @payable = current_company.payables.build(
        issue_date: Date.current,
        due_date: Date.current + 30.days,
        installment_count: 1,
        installment_interval: 30
      )
      @suppliers = current_company.entities.suppliers.active.ordered
      @accounts = current_company.accounts.analytical.active.ordered
    end

    def edit
      @suppliers = current_company.entities.suppliers.active.ordered
      @accounts = current_company.accounts.analytical.active.ordered
    end

    def create
      @payable = current_company.payables.build(payable_params)
      @payable.user = current_user

      if @payable.save
        @payable.generate_installments!
        redirect_to financial_payable_path(@payable), notice: "Conta a pagar criada com sucesso."
      else
        @suppliers = current_company.entities.suppliers.active.ordered
        @accounts = current_company.accounts.analytical.active.ordered
        render :new, status: :unprocessable_entity
      end
    end

    def update
      if @payable.update(payable_params)
        redirect_to financial_payable_path(@payable), notice: "Conta a pagar atualizada com sucesso."
      else
        @suppliers = current_company.entities.suppliers.active.ordered
        @accounts = current_company.accounts.analytical.active.ordered
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @payable.paid? || @payable.partial?
        redirect_to financial_payable_path(@payable),
          alert: "Nao e possivel excluir conta a pagar com pagamentos."
      else
        @payable.destroy
        redirect_to financial_payables_path, notice: "Conta a pagar excluida com sucesso."
      end
    end

    # POST /financial/payables/:id/pay
    def pay
      @installment = @payable.installments.find(params[:installment_id])

      amount = parse_currency(params[:amount])
      payment_date = params[:payment_date].present? ? Date.parse(params[:payment_date]) : Date.current
      payment_method = params[:payment_method]
      bank_account_id = params[:bank_account_id]
      notes = params[:notes]

      result = Financial::PaymentProcessingService.new(
        installment: @installment,
        amount: amount,
        payment_date: payment_date,
        payment_method: payment_method,
        bank_account_id: bank_account_id,
        user: current_user,
        notes: notes
      ).call

      if result.success?
        notice_message = "Pagamento registrado com sucesso."
        if result.journal_entry.present?
          notice_message += " Lancamento ##{result.journal_entry.formatted_entry_number} criado."
        end
        redirect_to financial_payable_path(@payable), notice: notice_message
      else
        redirect_to financial_payable_path(@payable),
          alert: "Erro ao registrar pagamento: #{result.errors.join(', ')}"
      end
    end

    # POST /financial/payables/:id/cancel
    def cancel
      if @payable.cancel!
        redirect_to financial_payable_path(@payable), notice: "Conta a pagar cancelada."
      else
        redirect_to financial_payable_path(@payable),
          alert: "Nao e possivel cancelar. Existem pagamentos registrados."
      end
    end

    private

    def set_payable
      @payable = current_company.payables.find(params[:id])
    end

    def payable_params
      params.require(:payable).permit(
        :entity_id,
        :document_type, :document_number, :document_date,
        :description,
        :gross_amount, :discount_amount, :addition_amount,
        :irrf_amount, :pis_amount, :cofins_amount,
        :csll_amount, :iss_amount, :inss_amount,
        :ipi_amount, :icms_amount,
        :issue_date, :due_date,
        :installment_count, :installment_interval,
        :expense_account_id, :payable_account_id,
        :category, :barcode, :notes
      )
    end

    def parse_currency(value)
      return 0 if value.blank?
      # Handle Brazilian format: 1.234,56 -> 1234.56
      value.to_s.gsub(".", "").gsub(",", ".").to_d
    end
  end
end
