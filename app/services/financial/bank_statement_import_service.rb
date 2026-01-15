# frozen_string_literal: true

module Financial
  # Service for importing bank statements from OFX and CSV files.
  # Supports Brazilian bank formats and creates bank transactions.
  class BankStatementImportService
    Result = Struct.new(:success?, :statement, :errors, keyword_init: true)

    attr_reader :bank_account, :file, :file_type, :user, :options

    def initialize(bank_account:, file:, file_type:, user:, options: {})
      @bank_account = bank_account
      @file = file
      @file_type = file_type.to_s.downcase
      @user = user
      @options = options
    end

    def call
      validate_inputs!

      statement = nil
      errors = []

      ActiveRecord::Base.transaction do
        # Parse the file content
        parsed_data = parse_file

        # Create the bank statement record
        statement = create_statement(parsed_data)

        # Import transactions
        import_result = import_transactions(statement, parsed_data[:transactions])

        # Update statement with results
        statement.mark_completed!(
          imported: import_result[:imported],
          duplicates: import_result[:duplicates],
          errors: import_result[:errors],
          error_messages: import_result[:error_messages]
        )

        errors = import_result[:errors_list] if import_result[:errors_list].any?
      end

      Result.new(success?: true, statement: statement, errors: errors)
    rescue ParseError => e
      Result.new(success?: false, statement: nil, errors: [e.message])
    rescue ActiveRecord::RecordInvalid => e
      Result.new(success?: false, statement: nil, errors: [e.message])
    rescue StandardError => e
      Result.new(success?: false, statement: nil, errors: ["Erro ao importar arquivo: #{e.message}"])
    end

    private

    def validate_inputs!
      raise ParseError, "Conta bancaria e obrigatoria" unless bank_account.present?
      raise ParseError, "Arquivo e obrigatorio" unless file.present?
      raise ParseError, "Tipo de arquivo invalido. Use 'ofx' ou 'csv'" unless %w[ofx csv].include?(file_type)
      raise ParseError, "Usuario e obrigatorio" unless user.present?
    end

    def parse_file
      case file_type
      when "ofx"
        parse_ofx
      when "csv"
        parse_csv
      else
        raise ParseError, "Tipo de arquivo nao suportado: #{file_type}"
      end
    end

    def parse_ofx
      content = read_file_content
      OFXParser.new(content).parse
    end

    def parse_csv
      content = read_file_content
      CSVParser.new(content, options).parse
    end

    def read_file_content
      if file.respond_to?(:read)
        file.read.force_encoding("UTF-8")
      elsif file.is_a?(String) && File.exist?(file)
        File.read(file, encoding: "UTF-8")
      elsif file.is_a?(String)
        file
      else
        raise ParseError, "Formato de arquivo nao reconhecido"
      end
    end

    def create_statement(parsed_data)
      BankStatement.create!(
        company: bank_account.company,
        bank_account: bank_account,
        user: user,
        file_name: extract_file_name,
        file_type: file_type,
        start_date: parsed_data[:start_date],
        end_date: parsed_data[:end_date],
        opening_balance: parsed_data[:opening_balance],
        closing_balance: parsed_data[:closing_balance],
        total_transactions: parsed_data[:transactions].size,
        status: :processing
      )
    end

    def extract_file_name
      if file.respond_to?(:original_filename)
        file.original_filename
      elsif file.respond_to?(:path)
        File.basename(file.path)
      else
        "import_#{Time.current.strftime('%Y%m%d%H%M%S')}.#{file_type}"
      end
    end

    def import_transactions(statement, transactions)
      imported = 0
      duplicates = 0
      errors = 0
      errors_list = []

      transactions.each_with_index do |txn_data, index|
        begin
          # Check for duplicates based on statement_id (unique identifier from bank)
          if txn_data[:statement_id].present? && duplicate_exists?(txn_data[:statement_id])
            duplicates += 1
            next
          end

          # Create the transaction
          create_transaction(statement, txn_data)
          imported += 1
        rescue ActiveRecord::RecordInvalid => e
          errors += 1
          errors_list << "Linha #{index + 1}: #{e.message}"
        rescue StandardError => e
          errors += 1
          errors_list << "Linha #{index + 1}: #{e.message}"
        end
      end

      {
        imported: imported,
        duplicates: duplicates,
        errors: errors,
        errors_list: errors_list,
        error_messages: errors_list.any? ? errors_list.join("\n") : nil
      }
    end

    def duplicate_exists?(statement_id)
      bank_account.bank_transactions.where(statement_id: statement_id).exists?
    end

    def create_transaction(statement, txn_data)
      # Determine transaction type based on amount sign
      transaction_type = txn_data[:amount].to_d >= 0 ? :deposito : :saque
      amount = txn_data[:amount].to_d.abs

      BankTransaction.create!(
        company: bank_account.company,
        bank_account: bank_account,
        user: user,
        statement_id: txn_data[:statement_id],
        statement_description: txn_data[:description],
        transaction_date: txn_data[:date],
        competence_date: txn_data[:date],
        transaction_type: transaction_type,
        amount: amount,
        description: txn_data[:description]&.truncate(255),
        document_type: map_document_type(txn_data),
        document_number: txn_data[:check_number] || txn_data[:reference_number],
        counterparty_name: txn_data[:counterparty_name],
        counterparty_document: txn_data[:counterparty_document],
        category: categorize_transaction(txn_data),
        status: :pending,
        reconciliation_status: :pendente,
        notes: "Importado do extrato #{statement.statement_number}"
      )
    end

    def map_document_type(txn_data)
      type = txn_data[:type]&.upcase || ""
      description = txn_data[:description]&.upcase || ""

      case
      when type.include?("PIX") || description.include?("PIX")
        "PIX"
      when type.include?("TED") || description.include?("TED")
        "TED"
      when type.include?("DOC") || description.include?("DOC")
        "DOC"
      when type.include?("BOLETO") || description.include?("BOLETO")
        "Boleto"
      when type.include?("CHEQUE") || description.include?("CHEQUE")
        "Cheque"
      when type.include?("CART") || description.include?("CART")
        "Cartao"
      when type.include?("DEB") || description.include?("DEB AUT")
        "Debito Automatico"
      else
        "Outros"
      end
    end

    def categorize_transaction(txn_data)
      description = txn_data[:description]&.upcase || ""

      case
      when description.match?(/SALARIO|FOLHA|PAGTO\s*FUNC/)
        :folha_pagamento
      when description.match?(/IMPOSTO|DARF|GPS|FGTS|INSS|IRRF/)
        :impostos
      when description.match?(/TARIFA|TAR\s*|IOF|ANUIDADE/)
        :tarifas
      when description.match?(/JUROS|RENDIMENTO/)
        :juros
      when description.match?(/FORNEC|PAGTO\s*FORNEC/)
        :fornecedores
      when description.match?(/VENDA|RECEB|CLIENTE/)
        :vendas
      when description.match?(/INVEST|APLIC|CDB|POUPANCA/)
        :investimentos
      when description.match?(/EMPREST|FINANC|PARCELA/)
        :emprestimos
      else
        :outros
      end
    end

    # Custom error class for parsing errors
    class ParseError < StandardError; end

    # OFX file parser
    class OFXParser
      attr_reader :content

      def initialize(content)
        @content = content
      end

      def parse
        # Remove SGML header if present
        xml_content = extract_xml_content

        # Parse OFX structure
        transactions = []
        start_date = nil
        end_date = nil
        opening_balance = nil
        closing_balance = nil

        # Extract account balance information
        if xml_content =~ /<LEDGERBAL>.*?<BALAMT>([^<]+)/m
          closing_balance = $1.to_f
        end

        if xml_content =~ /<AVAILBAL>.*?<BALAMT>([^<]+)/m
          opening_balance = $1.to_f
        end

        # Extract date range
        if xml_content =~ /<DTSTART>(\d{8,14})/
          start_date = parse_ofx_date($1)
        end

        if xml_content =~ /<DTEND>(\d{8,14})/
          end_date = parse_ofx_date($1)
        end

        # Extract transactions - handle both XML-style (with closing tags) and SGML-style
        # First try XML-style with closing tags
        if xml_content.include?("</STMTTRN>")
          xml_content.scan(/<STMTTRN>(.*?)<\/STMTTRN>/m) do |match|
            txn_xml = match[0]
            txn = parse_transaction(txn_xml)
            transactions << txn if txn

            # Update date range from transactions
            if txn && txn[:date]
              start_date = txn[:date] if start_date.nil? || txn[:date] < start_date
              end_date = txn[:date] if end_date.nil? || txn[:date] > end_date
            end
          end
        else
          # SGML-style: <STMTTRN> followed by fields until next <STMTTRN> or </BANKTRANLIST>
          # Split by <STMTTRN> and process each block
          blocks = xml_content.split(/<STMTTRN>/i)
          blocks.shift # Remove the part before the first <STMTTRN>

          blocks.each do |block|
            # Stop at next tag that starts a new section
            txn_xml = block.split(/<(?:\/BANKTRANLIST|STMTTRN)>/i).first || block
            txn = parse_transaction(txn_xml)
            transactions << txn if txn

            # Update date range from transactions
            if txn && txn[:date]
              start_date = txn[:date] if start_date.nil? || txn[:date] < start_date
              end_date = txn[:date] if end_date.nil? || txn[:date] > end_date
            end
          end
        end

        # Default dates if not found
        start_date ||= Date.current.beginning_of_month
        end_date ||= Date.current

        {
          transactions: transactions,
          start_date: start_date,
          end_date: end_date,
          opening_balance: opening_balance,
          closing_balance: closing_balance
        }
      end

      private

      def extract_xml_content
        # OFX files can have SGML header before XML content
        if content.include?("<OFX>")
          content[content.index("<OFX>")..-1]
        else
          content
        end
      end

      def parse_transaction(xml)
        txn = {}

        # Transaction type
        if xml =~ /<TRNTYPE>([^<]+)/
          txn[:type] = $1.strip
        end

        # Date
        if xml =~ /<DTPOSTED>(\d{8,14})/
          txn[:date] = parse_ofx_date($1)
        end

        # Amount
        if xml =~ /<TRNAMT>([^<]+)/
          txn[:amount] = $1.strip.gsub(",", ".").to_f
        end

        # Transaction ID (FITID)
        if xml =~ /<FITID>([^<]+)/
          txn[:statement_id] = $1.strip
        end

        # Check number
        if xml =~ /<CHECKNUM>([^<]+)/
          txn[:check_number] = $1.strip
        end

        # Reference number
        if xml =~ /<REFNUM>([^<]+)/
          txn[:reference_number] = $1.strip
        end

        # Description (NAME or MEMO)
        if xml =~ /<NAME>([^<]+)/
          txn[:description] = $1.strip
        elsif xml =~ /<MEMO>([^<]+)/
          txn[:description] = $1.strip
        end

        # Add memo to description if both present
        if xml =~ /<MEMO>([^<]+)/ && txn[:description].present?
          memo = $1.strip
          txn[:description] = "#{txn[:description]} - #{memo}" unless txn[:description].include?(memo)
        end

        txn[:date].present? && txn[:amount].present? ? txn : nil
      end

      def parse_ofx_date(date_str)
        # OFX dates can be YYYYMMDD or YYYYMMDDHHMMSS
        year = date_str[0..3].to_i
        month = date_str[4..5].to_i
        day = date_str[6..7].to_i
        Date.new(year, month, day)
      rescue ArgumentError
        nil
      end
    end

    # CSV file parser
    class CSVParser
      attr_reader :content, :options

      DEFAULT_OPTIONS = {
        col_sep: ";",
        date_column: 0,
        description_column: 1,
        amount_column: 2,
        balance_column: nil,
        date_format: "%d/%m/%Y",
        skip_header: true,
        encoding: "UTF-8"
      }.freeze

      def initialize(content, options = {})
        @content = content
        @options = DEFAULT_OPTIONS.merge(options.symbolize_keys)
      end

      def parse
        require "csv"

        transactions = []
        start_date = nil
        end_date = nil
        opening_balance = nil
        closing_balance = nil

        rows = CSV.parse(content, col_sep: options[:col_sep], liberal_parsing: true)

        # Skip header row if configured
        rows = rows.drop(1) if options[:skip_header] && rows.any?

        rows.each_with_index do |row, index|
          next if row.compact.empty?

          txn = parse_row(row, index)
          next unless txn

          transactions << txn

          # Track date range
          if txn[:date]
            start_date = txn[:date] if start_date.nil? || txn[:date] < start_date
            end_date = txn[:date] if end_date.nil? || txn[:date] > end_date
          end

          # Track balance
          if options[:balance_column] && row[options[:balance_column]].present?
            balance = parse_amount(row[options[:balance_column]])
            opening_balance ||= balance
            closing_balance = balance
          end
        end

        # Default dates if not found
        start_date ||= Date.current.beginning_of_month
        end_date ||= Date.current

        {
          transactions: transactions,
          start_date: start_date,
          end_date: end_date,
          opening_balance: opening_balance,
          closing_balance: closing_balance
        }
      end

      private

      def parse_row(row, index)
        date = parse_date(row[options[:date_column]])
        return nil unless date

        description = row[options[:description_column]]&.strip
        amount = parse_amount(row[options[:amount_column]])
        return nil unless amount

        {
          date: date,
          description: description,
          amount: amount,
          statement_id: "CSV_#{date.strftime('%Y%m%d')}_#{index}_#{amount.abs.to_i}"
        }
      end

      def parse_date(value)
        return nil if value.blank?

        Date.strptime(value.strip, options[:date_format])
      rescue ArgumentError
        # Try alternative formats
        begin
          Date.parse(value.strip)
        rescue ArgumentError
          nil
        end
      end

      def parse_amount(value)
        return nil if value.blank?

        # Handle Brazilian number format (1.234,56)
        cleaned = value.to_s.strip
          .gsub(/[R$\s]/, "")     # Remove currency symbol and spaces
          .gsub(/\.(?=\d{3})/, "") # Remove thousand separators
          .gsub(",", ".")          # Convert decimal comma to dot

        cleaned.to_f
      rescue StandardError
        nil
      end
    end
  end
end
