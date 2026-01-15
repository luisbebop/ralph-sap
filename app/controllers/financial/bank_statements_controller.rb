# frozen_string_literal: true

module Financial
  class BankStatementsController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!
    before_action :set_bank_statement, only: [:show, :destroy]
    before_action :set_bank_accounts, only: [:index, :new, :create]

    def index
      @bank_statements = current_company.bank_statements.includes(:bank_account, :user).ordered

      # Filters
      if params[:bank_account_id].present?
        @bank_statements = @bank_statements.by_bank_account(params[:bank_account_id])
      end

      if params[:status].present?
        @bank_statements = @bank_statements.by_status(params[:status])
      end

      # Summary stats
      @total_statements = @bank_statements.count
      @completed_count = @bank_statements.completed.count
      @failed_count = @bank_statements.failed.count
      @total_transactions = @bank_statements.sum(:imported_transactions)

      @bank_statements = @bank_statements.page(params[:page]).per(20) if @bank_statements.respond_to?(:page)
    end

    def show
      @transactions = @bank_statement.bank_transactions.ordered.limit(50)
    end

    def new
      @bank_statement = BankStatement.new
      @bank_account = BankAccount.find(params[:bank_account_id]) if params[:bank_account_id].present?
    end

    def create
      bank_account = current_company.bank_accounts.find(params[:bank_account_id])

      # Validate file presence
      unless params[:file].present?
        flash[:alert] = "Selecione um arquivo para importar."
        redirect_to new_financial_bank_statement_path(bank_account_id: params[:bank_account_id])
        return
      end

      # Determine file type from extension or parameter
      file_type = params[:file_type].presence || detect_file_type(params[:file])

      # Build CSV options if applicable
      csv_options = {}
      if file_type == "csv"
        csv_options = {
          col_sep: params[:col_sep].presence || ";",
          date_column: params[:date_column].to_i,
          description_column: params[:description_column].to_i,
          amount_column: params[:amount_column].to_i,
          balance_column: params[:balance_column].present? ? params[:balance_column].to_i : nil,
          date_format: params[:date_format].presence || "%d/%m/%Y",
          skip_header: params[:skip_header] != "0"
        }
      end

      # Import the statement
      service = BankStatementImportService.new(
        bank_account: bank_account,
        file: params[:file],
        file_type: file_type,
        user: current_user,
        options: csv_options
      )

      result = service.call

      if result.success?
        statement = result.statement
        flash[:notice] = "Extrato importado com sucesso! " \
                        "#{statement.imported_transactions} transacoes importadas, " \
                        "#{statement.duplicate_transactions} duplicadas, " \
                        "#{statement.error_transactions} erros."
        redirect_to financial_bank_statement_path(statement)
      else
        flash[:alert] = "Erro ao importar extrato: #{result.errors.join(', ')}"
        redirect_to new_financial_bank_statement_path(bank_account_id: params[:bank_account_id])
      end
    end

    def destroy
      if @bank_statement.can_be_deleted?
        @bank_statement.destroy
        flash[:notice] = "Extrato excluido com sucesso."
      else
        flash[:alert] = "Nao e possivel excluir extrato com transacoes vinculadas."
      end
      redirect_to financial_bank_statements_path
    end

    private

    def set_bank_statement
      @bank_statement = current_company.bank_statements.find(params[:id])
    end

    def set_bank_accounts
      @bank_accounts = current_company.bank_accounts.active.ordered
    end

    def detect_file_type(file)
      return "ofx" unless file.respond_to?(:original_filename)

      extension = File.extname(file.original_filename).downcase.delete(".")
      %w[ofx qfx].include?(extension) ? "ofx" : "csv"
    end
  end
end
