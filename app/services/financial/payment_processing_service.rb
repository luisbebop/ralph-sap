# frozen_string_literal: true

module Financial
  # Service for processing payments with automatic journal entry creation
  #
  # When a receivable is paid (receipt):
  #   D - Bank/Cash Account (asset increases)
  #   C - Accounts Receivable (asset decreases)
  #
  # When a payable is paid (disbursement):
  #   D - Accounts Payable (liability decreases)
  #   C - Bank/Cash Account (asset decreases)
  #
  # Usage:
  #   result = Financial::PaymentProcessingService.new(
  #     installment: installment,
  #     amount: 1000.00,
  #     payment_date: Date.current,
  #     payment_method: "pix",
  #     bank_account_id: account.id,
  #     user: current_user,
  #     notes: "Payment received"
  #   ).call
  #
  class PaymentProcessingService
    Result = Struct.new(:success?, :installment, :journal_entry, :errors, keyword_init: true)

    def initialize(installment:, amount:, payment_date:, payment_method:, bank_account_id:, user:, notes: nil)
      @installment = installment
      @amount = amount.to_d
      @payment_date = payment_date || Date.current
      @payment_method = payment_method
      @bank_account_id = bank_account_id
      @user = user
      @notes = notes
      @errors = []
    end

    def call
      validate_inputs
      return failure_result if @errors.any?

      ActiveRecord::Base.transaction do
        process_payment
        create_journal_entry if should_create_journal_entry?

        return failure_result if @errors.any?
      end

      Result.new(
        success?: true,
        installment: @installment,
        journal_entry: @journal_entry,
        errors: []
      )
    rescue ActiveRecord::RecordInvalid => e
      @errors << e.message
      failure_result
    rescue StandardError => e
      @errors << "Erro ao processar pagamento: #{e.message}"
      failure_result
    end

    private

    def validate_inputs
      @errors << "Parcela não encontrada" unless @installment.present?
      @errors << "Valor deve ser maior que zero" unless @amount.positive?
      @errors << "Data de pagamento é obrigatória" unless @payment_date.present?
      @errors << "Usuário é obrigatório" unless @user.present?

      return if @errors.any?

      unless @installment.pending? || @installment.status == "overdue"
        @errors << "Parcela já foi paga ou cancelada"
      end

      if @amount > @installment.remaining_amount
        @errors << "Valor maior que o saldo restante (#{format_currency(@installment.remaining_amount)})"
      end
    end

    def process_payment
      new_paid_amount = @installment.paid_amount + @amount
      new_status = new_paid_amount >= @installment.net_amount ? :paid : :pending

      @installment.update!(
        paid_amount: new_paid_amount,
        payment_date: @payment_date,
        payment_method: @payment_method || @installment.payment_method,
        status: new_status,
        notes: [@installment.notes, @notes].compact.join("\n").presence
      )

      # Update parent document status
      update_parent_status
    end

    def update_parent_status
      if @installment.is_a?(ReceivableInstallment)
        @installment.receivable.update_status!
      elsif @installment.is_a?(PayableInstallment)
        @installment.payable.update_status!
      end
    end

    def should_create_journal_entry?
      @bank_account_id.present? && bank_account.present? && counterpart_account.present?
    end

    def create_journal_entry
      @journal_entry = company.journal_entries.create!(
        user: @user,
        entry_date: @payment_date,
        competence_date: @payment_date,
        description: journal_entry_description,
        document_type: parent_document.document_type,
        document_number: parent_document.document_number,
        document_date: parent_document.document_date,
        status: :draft
      )

      create_journal_entry_lines
      post_journal_entry

      # Link journal entry to installment
      @installment.update!(journal_entry: @journal_entry)
    end

    def create_journal_entry_lines
      if @installment.is_a?(ReceivableInstallment)
        create_receipt_lines
      else
        create_disbursement_lines
      end
    end

    # Receipt (Recebimento):
    # D - Bank/Cash (asset increases)
    # C - Accounts Receivable (asset decreases)
    def create_receipt_lines
      # Debit bank/cash account
      @journal_entry.lines.create!(
        account: bank_account,
        line_number: 1,
        description: "Recebimento - #{parent_document.entity.display_name}",
        debit_amount: @amount,
        credit_amount: 0
      )

      # Credit accounts receivable
      @journal_entry.lines.create!(
        account: counterpart_account,
        line_number: 2,
        description: "Recebimento - #{parent_document.display_description}",
        debit_amount: 0,
        credit_amount: @amount
      )
    end

    # Disbursement (Pagamento):
    # D - Accounts Payable (liability decreases)
    # C - Bank/Cash (asset decreases)
    def create_disbursement_lines
      # Debit accounts payable
      @journal_entry.lines.create!(
        account: counterpart_account,
        line_number: 1,
        description: "Pagamento - #{parent_document.display_description}",
        debit_amount: @amount,
        credit_amount: 0
      )

      # Credit bank/cash account
      @journal_entry.lines.create!(
        account: bank_account,
        line_number: 2,
        description: "Pagamento - #{parent_document.entity.display_name}",
        debit_amount: 0,
        credit_amount: @amount
      )
    end

    def post_journal_entry
      unless @journal_entry.post!(@user)
        @errors.concat(@journal_entry.errors.full_messages)
        raise ActiveRecord::Rollback
      end
    end

    def company
      @company ||= @installment.company
    end

    def parent_document
      @parent_document ||= if @installment.is_a?(ReceivableInstallment)
        @installment.receivable
      else
        @installment.payable
      end
    end

    def bank_account
      @bank_account ||= company.accounts.find_by(id: @bank_account_id)
    end

    def counterpart_account
      @counterpart_account ||= if @installment.is_a?(ReceivableInstallment)
        # Use receivable_account from receivable, or default to "Clientes - Duplicatas a Receber"
        @installment.receivable.receivable_account ||
          company.accounts.find_by(code: "1.01.02.001") ||
          company.accounts.analytical.active.find_by("name LIKE ?", "%Clientes%")
      else
        # Use payable_account from payable, or default to "Fornecedores"
        @installment.payable.payable_account ||
          company.accounts.find_by(code: "2.01.01.001") ||
          company.accounts.analytical.active.find_by("name LIKE ?", "%Fornecedores%")
      end
    end

    def journal_entry_description
      if @installment.is_a?(ReceivableInstallment)
        "Recebimento CR ##{parent_document.formatted_receivable_number} - Parcela #{@installment.installment_label} - #{parent_document.entity.display_name}"
      else
        "Pagamento CP ##{parent_document.formatted_payable_number} - Parcela #{@installment.installment_label} - #{parent_document.entity.display_name}"
      end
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

    def failure_result
      Result.new(
        success?: false,
        installment: @installment,
        journal_entry: nil,
        errors: @errors
      )
    end
  end
end
