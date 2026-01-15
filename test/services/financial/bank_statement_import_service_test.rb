# frozen_string_literal: true

require "test_helper"

class Financial::BankStatementImportServiceTest < ActiveSupport::TestCase
  setup do
    @company = companies(:acme)
    @bank_account = bank_accounts(:conta_principal)
    @user = users(:admin)
  end

  # OFX Parsing Tests
  test "imports OFX file successfully" do
    ofx_content = <<~OFX
      OFXHEADER:100
      DATA:OFXSGML
      VERSION:102
      <OFX>
      <BANKMSGSRSV1>
      <STMTTRNRS>
      <STMTRS>
      <DTSTART>20240101
      <DTEND>20240131
      <LEDGERBAL>
      <BALAMT>5000.00
      </LEDGERBAL>
      <BANKTRANLIST>
      <STMTTRN>
      <TRNTYPE>CREDIT
      <DTPOSTED>20240105
      <TRNAMT>1500.00
      <FITID>2024010500001
      <NAME>DEPOSITO PIX CLIENTE
      </STMTTRN>
      <STMTTRN>
      <TRNTYPE>DEBIT
      <DTPOSTED>20240110
      <TRNAMT>-500.00
      <FITID>2024011000001
      <NAME>PAGAMENTO FORNECEDOR TED
      </STMTTRN>
      </BANKTRANLIST>
      </STMTRS>
      </STMTTRNRS>
      </BANKMSGSRSV1>
      </OFX>
    OFX

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: ofx_content,
      file_type: "ofx",
      user: @user
    )

    result = service.call

    assert result.success?
    assert result.statement.present?
    assert result.statement.completed?
    assert_equal 2, result.statement.total_transactions
    assert_equal 2, result.statement.imported_transactions
    assert_equal 0, result.statement.duplicate_transactions
    assert_equal "ofx", result.statement.file_type
  end

  test "parses OFX transaction types correctly" do
    ofx_content = <<~OFX
      <OFX>
      <BANKTRANLIST>
      <STMTTRN>
      <TRNTYPE>CREDIT
      <DTPOSTED>20240105
      <TRNAMT>1000.00
      <FITID>TX001
      <NAME>DEPOSITO
      </STMTTRN>
      <STMTTRN>
      <TRNTYPE>DEBIT
      <DTPOSTED>20240106
      <TRNAMT>-200.00
      <FITID>TX002
      <NAME>SAQUE
      </STMTTRN>
      </BANKTRANLIST>
      </OFX>
    OFX

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: ofx_content,
      file_type: "ofx",
      user: @user
    )

    result = service.call
    assert result.success?

    deposit = @bank_account.bank_transactions.find_by(statement_id: "TX001")
    withdrawal = @bank_account.bank_transactions.find_by(statement_id: "TX002")

    assert deposit.deposito?
    assert_equal BigDecimal("1000.00"), deposit.amount

    assert withdrawal.saque?
    assert_equal BigDecimal("200.00"), withdrawal.amount
  end

  # CSV Parsing Tests
  test "imports CSV file successfully" do
    csv_content = <<~CSV
      Data;Descricao;Valor
      15/01/2024;Deposito PIX;1500,00
      16/01/2024;Pagamento Boleto;-350,50
      17/01/2024;TED Recebida;2000,00
    CSV

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: csv_content,
      file_type: "csv",
      user: @user,
      options: {
        col_sep: ";",
        date_column: 0,
        description_column: 1,
        amount_column: 2,
        date_format: "%d/%m/%Y",
        skip_header: true
      }
    )

    result = service.call

    assert result.success?
    assert_equal 3, result.statement.total_transactions
    assert_equal 3, result.statement.imported_transactions
    assert_equal "csv", result.statement.file_type
  end

  test "handles Brazilian number format in CSV" do
    csv_content = <<~CSV
      Data;Descricao;Valor
      15/01/2024;Deposito;1.234,56
      16/01/2024;Pagamento;-987,65
    CSV

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: csv_content,
      file_type: "csv",
      user: @user,
      options: {
        col_sep: ";",
        date_column: 0,
        description_column: 1,
        amount_column: 2,
        date_format: "%d/%m/%Y",
        skip_header: true
      }
    )

    result = service.call
    assert result.success?

    # Get the transactions imported from this statement (they have notes containing statement number)
    statement_transactions = @bank_account.bank_transactions.where("notes LIKE ?", "%#{result.statement.statement_number}%")
    deposit = statement_transactions.deposits.first
    withdrawal = statement_transactions.withdrawals.first

    assert_not_nil deposit, "Deposit should have been imported"
    assert_not_nil withdrawal, "Withdrawal should have been imported"
    assert_equal BigDecimal("1234.56"), deposit.amount
    assert_equal BigDecimal("987.65"), withdrawal.amount
  end

  # Duplicate Detection Tests
  test "skips duplicate transactions based on statement_id" do
    # Create existing transaction with same statement_id
    BankTransaction.create!(
      company: @company,
      bank_account: @bank_account,
      user: @user,
      statement_id: "TX001",
      transaction_date: Date.current,
      transaction_type: :deposito,
      amount: 100,
      description: "Existing",
      status: :confirmed
    )

    ofx_content = <<~OFX
      <OFX>
      <BANKTRANLIST>
      <STMTTRN>
      <TRNTYPE>CREDIT
      <DTPOSTED>20240105
      <TRNAMT>1000.00
      <FITID>TX001
      <NAME>Duplicate transaction
      </STMTTRN>
      <STMTTRN>
      <TRNTYPE>CREDIT
      <DTPOSTED>20240106
      <TRNAMT>500.00
      <FITID>TX002
      <NAME>New transaction
      </STMTTRN>
      </BANKTRANLIST>
      </OFX>
    OFX

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: ofx_content,
      file_type: "ofx",
      user: @user
    )

    result = service.call

    assert result.success?
    assert_equal 2, result.statement.total_transactions
    assert_equal 1, result.statement.imported_transactions
    assert_equal 1, result.statement.duplicate_transactions
  end

  # Document Type Detection Tests
  test "detects PIX document type from description" do
    ofx_content = <<~OFX
      <OFX>
      <BANKTRANLIST>
      <STMTTRN>
      <TRNTYPE>CREDIT
      <DTPOSTED>20240105
      <TRNAMT>100.00
      <FITID>PIX001
      <NAME>RECEBIDO PIX DE JOAO
      </STMTTRN>
      </BANKTRANLIST>
      </OFX>
    OFX

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: ofx_content,
      file_type: "ofx",
      user: @user
    )

    result = service.call
    assert result.success?

    transaction = @bank_account.bank_transactions.find_by(statement_id: "PIX001")
    assert_equal "PIX", transaction.document_type
  end

  test "detects TED document type from description" do
    ofx_content = <<~OFX
      <OFX>
      <BANKTRANLIST>
      <STMTTRN>
      <TRNTYPE>CREDIT
      <DTPOSTED>20240105
      <TRNAMT>5000.00
      <FITID>TED001
      <NAME>TED RECEBIDA EMPRESA XYZ
      </STMTTRN>
      </BANKTRANLIST>
      </OFX>
    OFX

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: ofx_content,
      file_type: "ofx",
      user: @user
    )

    result = service.call
    assert result.success?

    transaction = @bank_account.bank_transactions.find_by(statement_id: "TED001")
    assert_equal "TED", transaction.document_type
  end

  # Category Detection Tests
  test "categorizes salary payment transactions" do
    ofx_content = <<~OFX
      <OFX>
      <BANKTRANLIST>
      <STMTTRN>
      <TRNTYPE>DEBIT
      <DTPOSTED>20240105
      <TRNAMT>-5000.00
      <FITID>SAL001
      <NAME>FOLHA DE PAGAMENTO FUNC
      </STMTTRN>
      </BANKTRANLIST>
      </OFX>
    OFX

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: ofx_content,
      file_type: "ofx",
      user: @user
    )

    result = service.call
    assert result.success?

    transaction = @bank_account.bank_transactions.find_by(statement_id: "SAL001")
    assert_equal "folha_pagamento", transaction.category
  end

  test "categorizes tax payment transactions" do
    ofx_content = <<~OFX
      <OFX>
      <BANKTRANLIST>
      <STMTTRN>
      <TRNTYPE>DEBIT
      <DTPOSTED>20240115
      <TRNAMT>-1500.00
      <FITID>TAX001
      <NAME>DARF IRPJ 2024
      </STMTTRN>
      </BANKTRANLIST>
      </OFX>
    OFX

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: ofx_content,
      file_type: "ofx",
      user: @user
    )

    result = service.call
    assert result.success?

    transaction = @bank_account.bank_transactions.find_by(statement_id: "TAX001")
    assert_equal "impostos", transaction.category
  end

  test "categorizes bank fee transactions" do
    ofx_content = <<~OFX
      <OFX>
      <BANKTRANLIST>
      <STMTTRN>
      <TRNTYPE>DEBIT
      <DTPOSTED>20240105
      <TRNAMT>-35.00
      <FITID>FEE001
      <NAME>TARIFA MANUTENCAO CONTA
      </STMTTRN>
      </BANKTRANLIST>
      </OFX>
    OFX

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: ofx_content,
      file_type: "ofx",
      user: @user
    )

    result = service.call
    assert result.success?

    transaction = @bank_account.bank_transactions.find_by(statement_id: "FEE001")
    assert_equal "tarifas", transaction.category
  end

  # Validation Tests
  test "fails when bank_account is missing" do
    service = Financial::BankStatementImportService.new(
      bank_account: nil,
      file: "content",
      file_type: "ofx",
      user: @user
    )

    result = service.call

    assert_not result.success?
    assert_includes result.errors, "Conta bancaria e obrigatoria"
  end

  test "fails when file is missing" do
    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: nil,
      file_type: "ofx",
      user: @user
    )

    result = service.call

    assert_not result.success?
    assert_includes result.errors, "Arquivo e obrigatorio"
  end

  test "fails when file_type is invalid" do
    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: "content",
      file_type: "pdf",
      user: @user
    )

    result = service.call

    assert_not result.success?
    assert_includes result.errors, "Tipo de arquivo invalido. Use 'ofx' ou 'csv'"
  end

  test "fails when user is missing" do
    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: "content",
      file_type: "ofx",
      user: nil
    )

    result = service.call

    assert_not result.success?
    assert_includes result.errors, "Usuario e obrigatorio"
  end

  # Date Range Extraction Tests
  test "extracts date range from OFX file" do
    ofx_content = <<~OFX
      <OFX>
      <DTSTART>20240101
      <DTEND>20240131
      <BANKTRANLIST>
      <STMTTRN>
      <TRNTYPE>CREDIT
      <DTPOSTED>20240115
      <TRNAMT>100.00
      <FITID>TX001
      <NAME>Test
      </STMTTRN>
      </BANKTRANLIST>
      </OFX>
    OFX

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: ofx_content,
      file_type: "ofx",
      user: @user
    )

    result = service.call

    assert result.success?
    assert_equal Date.new(2024, 1, 1), result.statement.start_date
    assert_equal Date.new(2024, 1, 31), result.statement.end_date
  end

  test "extracts date range from transactions when not in header" do
    ofx_content = <<~OFX
      <OFX>
      <BANKTRANLIST>
      <STMTTRN>
      <TRNTYPE>CREDIT
      <DTPOSTED>20240105
      <TRNAMT>100.00
      <FITID>TX001
      <NAME>First
      </STMTTRN>
      <STMTTRN>
      <TRNTYPE>CREDIT
      <DTPOSTED>20240120
      <TRNAMT>200.00
      <FITID>TX002
      <NAME>Last
      </STMTTRN>
      </BANKTRANLIST>
      </OFX>
    OFX

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: ofx_content,
      file_type: "ofx",
      user: @user
    )

    result = service.call

    assert result.success?
    assert_equal Date.new(2024, 1, 5), result.statement.start_date
    assert_equal Date.new(2024, 1, 20), result.statement.end_date
  end

  # Balance Extraction Tests
  test "extracts balance from OFX file" do
    ofx_content = <<~OFX
      <OFX>
      <LEDGERBAL>
      <BALAMT>5000.50
      </LEDGERBAL>
      <AVAILBAL>
      <BALAMT>4500.00
      </AVAILBAL>
      <BANKTRANLIST>
      <STMTTRN>
      <TRNTYPE>CREDIT
      <DTPOSTED>20240105
      <TRNAMT>100.00
      <FITID>TX001
      <NAME>Test
      </STMTTRN>
      </BANKTRANLIST>
      </OFX>
    OFX

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: ofx_content,
      file_type: "ofx",
      user: @user
    )

    result = service.call

    assert result.success?
    assert_equal BigDecimal("4500.00"), result.statement.opening_balance
    assert_equal BigDecimal("5000.50"), result.statement.closing_balance
  end

  # Transaction Status Tests
  test "imported transactions are created with pending status" do
    ofx_content = <<~OFX
      <OFX>
      <BANKTRANLIST>
      <STMTTRN>
      <TRNTYPE>CREDIT
      <DTPOSTED>20240105
      <TRNAMT>100.00
      <FITID>STATUS001
      <NAME>Test
      </STMTTRN>
      </BANKTRANLIST>
      </OFX>
    OFX

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: ofx_content,
      file_type: "ofx",
      user: @user
    )

    result = service.call
    assert result.success?

    transaction = @bank_account.bank_transactions.find_by(statement_id: "STATUS001")
    assert transaction.pending?
    assert_equal "pendente", transaction.reconciliation_status
  end

  # Notes Tests
  test "adds import note to transactions" do
    ofx_content = <<~OFX
      <OFX>
      <BANKTRANLIST>
      <STMTTRN>
      <TRNTYPE>CREDIT
      <DTPOSTED>20240105
      <TRNAMT>100.00
      <FITID>NOTE001
      <NAME>Test
      </STMTTRN>
      </BANKTRANLIST>
      </OFX>
    OFX

    service = Financial::BankStatementImportService.new(
      bank_account: @bank_account,
      file: ofx_content,
      file_type: "ofx",
      user: @user
    )

    result = service.call
    assert result.success?

    transaction = @bank_account.bank_transactions.find_by(statement_id: "NOTE001")
    assert transaction.notes.include?("Importado do extrato")
  end
end
