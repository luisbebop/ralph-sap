# frozen_string_literal: true

module Financial
  class ReceivablesController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!
    before_action :set_receivable, only: %i[show edit update destroy receive cancel]

    def index
      @receivables = current_company.receivables.includes(:entity, :installments).ordered

      # Filter by status
      if params[:status].present?
        @receivables = @receivables.by_status(params[:status])
      end

      # Filter by entity
      if params[:entity_id].present?
        @receivables = @receivables.by_entity(params[:entity_id])
      end

      # Filter by date range
      if params[:start_date].present? && params[:end_date].present?
        @receivables = @receivables.by_date_range(params[:start_date], params[:end_date])
      elsif params[:period].present?
        case params[:period]
        when "today"
          @receivables = @receivables.where(due_date: Date.current)
        when "this_week"
          @receivables = @receivables.where(due_date: Date.current..Date.current.end_of_week)
        when "this_month"
          @receivables = @receivables.where(due_date: Date.current.beginning_of_month..Date.current.end_of_month)
        when "overdue"
          @receivables = @receivables.pending.where("due_date < ?", Date.current)
        end
      end

      # Search
      if params[:search].present?
        term = "%#{params[:search]}%"
        @receivables = @receivables.joins(:entity).where(
          "receivables.receivable_number::text LIKE ? OR receivables.description LIKE ? OR entities.name LIKE ?",
          term, term, term
        )
      end

      @status_filter = params[:status]
      @entity_filter = params[:entity_id]
      @period_filter = params[:period]
      @search_term = params[:search]

      # Summary stats
      @summary = {
        total_pending: current_company.receivables.pending.sum(:net_amount),
        total_overdue: current_company.receivables.overdue.sum(:net_amount) +
                       current_company.receivables.pending.where("due_date < ?", Date.current).sum(:net_amount),
        total_paid_month: current_company.receivables.paid
                           .where(updated_at: Date.current.beginning_of_month..Date.current.end_of_month)
                           .sum(:net_amount),
        count_pending: current_company.receivables.pending.count,
        count_overdue: current_company.receivables.overdue.count +
                       current_company.receivables.pending.where("due_date < ?", Date.current).count
      }
    end

    def show
      @installments = @receivable.installments.ordered
      @bank_accounts = current_company.accounts.analytical.active
                        .where("code LIKE ? OR code LIKE ?", "1.01.01%", "1.01.01.%")
                        .ordered
    end

    def new
      @receivable = current_company.receivables.build(
        issue_date: Date.current,
        due_date: Date.current + 30.days,
        installment_count: 1,
        installment_interval: 30
      )
      @customers = current_company.entities.customers.active.ordered
      @accounts = current_company.accounts.analytical.active.ordered
    end

    def edit
      @customers = current_company.entities.customers.active.ordered
      @accounts = current_company.accounts.analytical.active.ordered
    end

    def create
      @receivable = current_company.receivables.build(receivable_params)
      @receivable.user = current_user

      if @receivable.save
        @receivable.generate_installments!
        redirect_to financial_receivable_path(@receivable), notice: "Conta a receber criada com sucesso."
      else
        @customers = current_company.entities.customers.active.ordered
        @accounts = current_company.accounts.analytical.active.ordered
        render :new, status: :unprocessable_entity
      end
    end

    def update
      if @receivable.update(receivable_params)
        redirect_to financial_receivable_path(@receivable), notice: "Conta a receber atualizada com sucesso."
      else
        @customers = current_company.entities.customers.active.ordered
        @accounts = current_company.accounts.analytical.active.ordered
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @receivable.paid? || @receivable.partial?
        redirect_to financial_receivable_path(@receivable),
          alert: "Nao e possivel excluir conta a receber com pagamentos."
      else
        @receivable.destroy
        redirect_to financial_receivables_path, notice: "Conta a receber excluida com sucesso."
      end
    end

    # POST /financial/receivables/:id/receive
    def receive
      @installment = @receivable.installments.find(params[:installment_id])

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
        redirect_to financial_receivable_path(@receivable), notice: notice_message
      else
        redirect_to financial_receivable_path(@receivable),
          alert: "Erro ao registrar pagamento: #{result.errors.join(', ')}"
      end
    end

    # POST /financial/receivables/:id/cancel
    def cancel
      if @receivable.cancel!
        redirect_to financial_receivable_path(@receivable), notice: "Conta a receber cancelada."
      else
        redirect_to financial_receivable_path(@receivable),
          alert: "Nao e possivel cancelar. Existem pagamentos registrados."
      end
    end

    private

    def set_receivable
      @receivable = current_company.receivables.find(params[:id])
    end

    def receivable_params
      params.require(:receivable).permit(
        :entity_id,
        :document_type, :document_number, :document_date,
        :description,
        :gross_amount, :discount_amount, :addition_amount,
        :irrf_amount, :pis_amount, :cofins_amount,
        :csll_amount, :iss_amount, :inss_amount,
        :issue_date, :due_date,
        :installment_count, :installment_interval,
        :revenue_account_id, :receivable_account_id,
        :category, :notes
      )
    end

    def parse_currency(value)
      return 0 if value.blank?
      # Handle Brazilian format: 1.234,56 -> 1234.56
      value.to_s.gsub(".", "").gsub(",", ".").to_d
    end
  end
end
