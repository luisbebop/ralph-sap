# frozen_string_literal: true

module Sped
  # SPED ECD (Escrituracao Contabil Digital) file generator
  #
  # Generates the ECD file in compliance with Brazilian Federal Revenue
  # layout specifications. The ECD is part of SPED (Sistema Publico de
  # Escrituracao Digital) and contains digital accounting books.
  #
  # Reference: Manual de Orientacao do Leiaute da ECD (Receita Federal)
  # http://sped.rfb.gov.br/pasta/show/1569
  #
  # Main blocks:
  # - Block 0: Opening and identification
  # - Block I: Journal entries (Livro Diario)
  # - Block J: Financial statements (Demonstracoes Contabeis)
  # - Block 9: Control and closing
  #
  # Usage:
  #   result = Sped::EcdGenerator.new(
  #     company: company,
  #     start_date: Date.new(2024, 1, 1),
  #     end_date: Date.new(2024, 12, 31),
  #     book_type: :diario_geral
  #   ).call
  #
  #   if result.success?
  #     content = result.content
  #     filename = result.filename
  #   else
  #     errors = result.errors
  #   end
  #
  class EcdGenerator
    # ECD Layout version (Leiaute 10)
    LAYOUT_VERSION = "0100"

    # Book types (Livros)
    BOOK_TYPES = {
      diario_geral: "G", # Livro Diario Geral
      diario_auxiliar: "A", # Livro Diario com Escrituracao Resumida (Auxiliar)
      balancetes_diarios: "B", # Balancetes Diarios e Balancos
      razao_auxiliar: "Z" # Razao Auxiliar
    }.freeze

    # Situation codes
    SITUATION_SPECIAL = {
      regular: 0,           # Regular
      abertura: 1,          # Abertura
      cisao: 2,             # Cisao
      fusao: 3,             # Fusao
      incorporacao: 4,      # Incorporacao
      encerramento: 5,      # Encerramento
      transformacao: 6,     # Transformacao
      extincao: 7           # Extincao
    }.freeze

    Result = Struct.new(:success?, :content, :filename, :errors, :register_count, keyword_init: true)

    def initialize(company:, start_date:, end_date:, book_type: :diario_geral, situation: :regular, signatory_name: nil, signatory_cpf: nil)
      @company = company
      @start_date = start_date
      @end_date = end_date
      @book_type = book_type
      @situation = situation
      @signatory_name = signatory_name || "CONTADOR RESPONSAVEL"
      @signatory_cpf = signatory_cpf || "00000000000"
      @errors = []
      @registers = []
      @register_counts = Hash.new(0)
    end

    def call
      validate_inputs
      return failure_result if @errors.any?

      generate_block_0
      generate_block_i
      generate_block_j
      generate_block_9

      content = @registers.join("\r\n") + "\r\n"
      filename = generate_filename

      Result.new(
        success?: true,
        content: content,
        filename: filename,
        errors: [],
        register_count: @registers.size
      )
    rescue StandardError => e
      Result.new(
        success?: false,
        content: nil,
        filename: nil,
        errors: [ "Erro ao gerar arquivo ECD: #{e.message}" ],
        register_count: 0
      )
    end

    private

    def validate_inputs
      @errors << "Empresa nao informada" if @company.nil?
      @errors << "Data inicial nao informada" if @start_date.nil?
      @errors << "Data final nao informada" if @end_date.nil?
      @errors << "Data inicial deve ser anterior a data final" if @start_date && @end_date && @start_date > @end_date
      @errors << "Empresa deve ter CNPJ" if @company&.cnpj.blank?
      @errors << "Empresa deve ter endereco completo" unless company_has_address?
    end

    def company_has_address?
      return false unless @company
      @company.city.present? && @company.state.present?
    end

    def failure_result
      Result.new(success?: false, content: nil, filename: nil, errors: @errors, register_count: 0)
    end

    # ====================
    # BLOCK 0 - OPENING
    # ====================

    def generate_block_0
      add_register_0000
      add_register_0001
      add_register_0007
      add_register_0020_all
      add_register_0150_all
      add_register_0990
    end

    # Registro 0000 - Abertura do Arquivo Digital
    def add_register_0000
      add_register(
        "0000",
        "LECD",                                    # LECD = Escrituracao Contabil Digital
        format_date(@start_date),                 # DT_INI
        format_date(@end_date),                   # DT_FIN
        @company.name.truncate(100),              # NOME
        clean_cnpj(@company.cnpj),                # CNPJ
        @company.state,                           # UF
        clean_ie(@company.state_registration),    # IE
        ibge_code(@company.city, @company.state), # COD_MUN
        "",                                       # IM (optional)
        SITUATION_SPECIAL[@situation].to_s,       # IND_SIT_ESP
        "0",                                      # IND_SIT_INI_PER
        BOOK_TYPES[@book_type],                   # IND_NIRE
        "0",                                      # IND_FIN_ESC (0=Original)
        "",                                       # COD_HASH_SUB (empty for original)
        "0",                                      # IND_GRANDE_PORTE (0=Nao)
        cpc_pme_indicator,                        # TIP_ECD
        "",                                       # COD_SCP (empty if not SCP)
        "",                                       # IDENT_MF (empty)
        "0",                                      # IND_ESC_CONS (0=Nao consolidada)
        "0"                                       # IND_CENTRALIZADA (0=Nao centralizada)
      )
    end

    # Registro 0001 - Abertura do Bloco 0
    def add_register_0001
      # IND_DAD: 0 = bloco com dados, 1 = bloco sem dados
      add_register("0001", "0")
    end

    # Registro 0007 - Outras Inscricoes Cadastrais
    def add_register_0007
      # Only if company has other registrations
      return unless @company.municipal_registration.present?

      add_register(
        "0007",
        "IM",                                     # COD_INS_MUN
        @company.municipal_registration          # NUM_INS_MUN
      )
    end

    # Registro 0020 - Escrituracao Contabil Descentralizada (per account)
    def add_register_0020_all
      # For decentralized accounting - not commonly used
      # Only add if company has branches
      # Skip for now - most companies don't use this
    end

    # Registro 0150 - Tabela de Participantes
    def add_register_0150_all
      # Get entities from fiscal documents in the period
      # Note: Journal entries don't have direct entity references in this system
      entity_ids = FiscalDocument
        .where(company: @company)
        .where(issue_date: @start_date..@end_date)
        .where.not(entity_id: nil)
        .distinct
        .pluck(:entity_id)

      # Also include entities from receivables and payables in the period
      receivable_entity_ids = Receivable
        .where(company: @company)
        .where(issue_date: @start_date..@end_date)
        .where.not(entity_id: nil)
        .distinct
        .pluck(:entity_id)

      payable_entity_ids = Payable
        .where(company: @company)
        .where(issue_date: @start_date..@end_date)
        .where.not(entity_id: nil)
        .distinct
        .pluck(:entity_id)

      all_entity_ids = (entity_ids + receivable_entity_ids + payable_entity_ids).uniq

      entities = Entity.where(id: all_entity_ids)

      entities.find_each do |entity|
        add_register_0150(entity)
      end
    end

    # Registro 0150 - Participante
    def add_register_0150(entity)
      add_register(
        "0150",
        entity.id.to_s.rjust(10, "0"),           # COD_PART
        entity.name.truncate(100),                # NOME
        entity.cpf? ? "1" : "2",                  # COD_PAIS (1=Brasil, 2=Exterior)
        clean_document(entity.document_number),   # CPF/CNPJ
        entity.cpf? ? "1" : "2",                  # COD_MUN (for foreign use 2)
        "",                                       # SUFRAMA
        entity.street.to_s.truncate(60),          # END
        entity.number.to_s,                       # NUM
        entity.complement.to_s.truncate(60),      # COMPL
        entity.neighborhood.to_s.truncate(60),    # BAIRRO
        entity.state.to_s,                        # UF
        clean_cep(entity.zip_code)                # CEP
      )
    end

    # Registro 0990 - Encerramento do Bloco 0
    def add_register_0990
      add_register("0990", (@register_counts["0"] + 1).to_s)
    end

    # ====================
    # BLOCK I - JOURNAL
    # ====================

    def generate_block_i
      add_register_i001
      add_register_i010
      add_register_i012
      generate_journal_entries
      add_register_i990
    end

    # Registro I001 - Abertura do Bloco I
    def add_register_i001
      has_data = @company.journal_entries
                        .where(entry_date: @start_date..@end_date)
                        .where(status: :posted)
                        .exists?
      add_register("I001", has_data ? "0" : "1")
    end

    # Registro I010 - Identificacao da Escrituracao Contabil
    def add_register_i010
      add_register(
        "I010",
        "0",                            # IND_ESC (0=Nao iniciou periodo)
        BOOK_TYPES[@book_type]          # COD_VER_LC
      )
    end

    # Registro I012 - Livros Auxiliares ao Diario
    def add_register_i012
      # Only for auxiliary books - skip for diario_geral
      return unless @book_type == :diario_auxiliar

      add_register(
        "I012",
        "1",                            # NUM_ORD
        "S",                            # NAT_LIVR (Sintetico)
        "01",                           # TIPO (Resumido)
        "",                             # COD_HASH_AUX
        format_date(@start_date),       # DT_INI_ESC
        format_date(@end_date),         # DT_FIN_ESC
        "",                             # DESC
        "0",                            # TIP_ESP_ESC
        ""                              # COD_VER_LC
      )
    end

    # Generate I030, I050, I051, I052, I053, I075, I100, I150, I155, I200, I250
    def generate_journal_entries
      # I030 - Termo de Abertura do Livro
      add_register_i030

      # I050 - Plano de Contas
      add_register_i050_all

      # I075 - Tabela de Historico Padronizado (optional)
      # Skip - using free-form descriptions

      # I100 - Centro de Custo (optional)
      add_register_i100_all

      # I150 - Saldos Periodicos (Identification)
      add_register_i150_all

      # I200 - Lancamento Contabil
      add_register_i200_all

      # I300-I310 - Composicao dos Saldos (optional - for analytical companies)
      # Skip - using standard layout

      # I350, I355 - Saldos das Contas de Resultado
      add_register_i350_all

      # I500, I510 - Parametros de Impressao/Visualizacao (optional)
      # Skip

      # I550, I555 - Registro de Impressao e Visualizacao (optional)
      # Skip
    end

    # Registro I030 - Termo de Abertura do Livro
    def add_register_i030
      add_register(
        "I030",
        format_date(@start_date),             # DT_INI
        format_date(@end_date),               # DT_FIN
        "1",                                  # NUM_ORD
        "LIVRO DIARIO",                       # NAT_LIVR
        "1",                                  # QTD_LIN
        @company.name.truncate(100),          # NOME
        "",                                   # NIRE
        clean_cnpj(@company.cnpj),            # CNPJ
        format_date(@start_date),             # DT_ARQ
        ""                                    # DESC_MUN
      )
    end

    # Registro I050 - Plano de Contas
    def add_register_i050_all
      @company.accounts.ordered.find_each do |account|
        add_register_i050(account)

        # I051 - Plano de Contas Referencial (RFB reference)
        add_register_i051(account) if account.sped_code.present?

        # I052 - Indicacao dos Codigos de Aglutinacao (for financial statements)
        # Skip - using standard aggregation
      end
    end

    # Registro I050 - Conta
    def add_register_i050(account)
      add_register(
        "I050",
        format_date(@start_date),             # DT_ALT
        account.nature == "debit" ? "D" : "C", # COD_NAT
        sped_account_indicator(account),       # IND_CTA (S=Sintetica, A=Analitica)
        account.depth.to_s,                    # NIVEL
        account.code,                          # COD_CTA
        "",                                    # COD_CTA_SUP (parent code)
        account.name.truncate(255)             # CTA
      )
    end

    # Registro I051 - Plano de Contas Referencial
    def add_register_i051(account)
      add_register(
        "I051",
        account.sped_code,                    # COD_CCUS
        account.sped_description.to_s.truncate(255) # DESC_CCUS
      )
    end

    # Registro I100 - Centro de Custo
    def add_register_i100_all
      @company.cost_centers.active.ordered.find_each do |cost_center|
        add_register(
          "I100",
          format_date(@start_date),                 # DT_ALT
          cost_center.code,                         # COD_CCUS
          cost_center.name.truncate(255)            # CCUS
        )
      end
    end

    # Registro I150 - Saldos Periodicos (mensal)
    def add_register_i150_all
      # Generate monthly balances
      current_date = @start_date.beginning_of_month
      while current_date <= @end_date
        month_end = [ current_date.end_of_month, @end_date ].min

        @company.accounts.analytical.active.ordered.find_each do |account|
          balance_data = calculate_account_balance(account, current_date, month_end)
          next if balance_data[:opening].zero? && balance_data[:debits].zero? && balance_data[:credits].zero?

          add_register_i150(account, current_date, month_end, balance_data)

          # I155 - Detalhes dos Saldos Periodicos
          add_register_i155(account, balance_data)
        end

        current_date = current_date.next_month.beginning_of_month
      end
    end

    # Registro I150 - Saldo Periodico
    def add_register_i150(account, period_start, period_end, balance_data)
      add_register(
        "I150",
        format_date(period_start),              # DT_INI
        format_date(period_end),                # DT_FIN
        format_value(balance_data[:opening]),   # VL_SLD_INI
        balance_data[:opening_indicator],       # IND_DC_INI
        format_value(balance_data[:debits]),    # VL_DEB
        format_value(balance_data[:credits]),   # VL_CRED
        format_value(balance_data[:closing]),   # VL_SLD_FIN
        balance_data[:closing_indicator]        # IND_DC_FIN
      )
    end

    # Registro I155 - Detalhe dos Saldos Periodicos
    def add_register_i155(account, balance_data)
      add_register(
        "I155",
        account.code,                           # COD_CTA
        "",                                     # COD_CCUS
        format_value(balance_data[:opening]),   # VL_SLD_INI
        balance_data[:opening_indicator],       # IND_DC_INI
        format_value(balance_data[:debits]),    # VL_DEB
        format_value(balance_data[:credits]),   # VL_CRED
        format_value(balance_data[:closing]),   # VL_SLD_FIN
        balance_data[:closing_indicator]        # IND_DC_FIN
      )
    end

    # Registro I200 - Lancamento Contabil
    def add_register_i200_all
      @entry_sequence = 0

      @company.journal_entries
              .where(entry_date: @start_date..@end_date)
              .where(status: :posted)
              .includes(:lines, lines: :account)
              .order(:entry_date, :entry_number)
              .find_each do |entry|
        @entry_sequence += 1
        add_register_i200(entry)

        # I250 - Partidas do Lancamento
        entry.lines.order(:line_number).each do |line|
          add_register_i250(entry, line)
        end
      end
    end

    # Registro I200 - Lancamento
    def add_register_i200(entry)
      add_register(
        "I200",
        @entry_sequence.to_s.rjust(10, "0"),   # NUM_LCTO
        format_date(entry.entry_date),          # DT_LCTO
        format_value(entry.total_debit),        # VL_LCTO
        "N"                                     # IND_LCTO (N=Normal, E=Encerramento, X=Extemporaneo)
      )
    end

    # Registro I250 - Partidas do Lancamento
    def add_register_i250(entry, line)
      add_register(
        "I250",
        line.account.code,                      # COD_CTA
        line.cost_center&.code.to_s,            # COD_CCUS
        format_value(line.debit_amount.to_d > 0 ? line.debit_amount : line.credit_amount), # VL_DC
        line.debit_amount.to_d > 0 ? "D" : "C", # IND_DC
        "",                                     # NUM_ARQ (empty)
        "",                                     # COD_HIST_PAD (empty - free-form)
        line.description.to_s.truncate(255),    # HIST
        ""                                      # COD_PART
      )
    end

    # Registro I350 - Saldos das Contas de Resultado Antes do Encerramento
    def add_register_i350_all
      # Only if there are income statement accounts with balance
      income_accounts = @company.accounts.income_statement.analytical.active

      income_accounts.find_each do |account|
        balance = calculate_account_balance(account, @start_date, @end_date)
        next if balance[:closing].zero?

        add_register(
          "I350",
          format_date(@end_date),               # DT_RES
          account.code,                         # COD_CTA
          format_value(balance[:closing]),      # VL_CTA
          balance[:closing_indicator]           # IND_DC
        )
      end

      # I355 - Detalhes dos Saldos das Contas de Resultado (per cost center)
      income_accounts.find_each do |account|
        @company.cost_centers.active.find_each do |cost_center|
          balance = calculate_cost_center_balance(account, cost_center, @start_date, @end_date)
          next if balance.zero?

          add_register(
            "I355",
            account.code,                       # COD_CTA
            cost_center.code,                   # COD_CCUS
            format_value(balance.abs),          # VL_CTA
            balance >= 0 ? "D" : "C"            # IND_DC
          )
        end
      end
    end

    # Registro I990 - Encerramento do Bloco I
    def add_register_i990
      add_register("I990", (@register_counts["I"] + 1).to_s)
    end

    # ====================
    # BLOCK J - FINANCIAL STATEMENTS
    # ====================

    def generate_block_j
      add_register_j001
      add_register_j005
      generate_balance_sheet
      generate_income_statement
      add_register_j800
      add_register_j900
      add_register_j930
      add_register_j990
    end

    # Registro J001 - Abertura do Bloco J
    def add_register_j001
      add_register("J001", "0")
    end

    # Registro J005 - Demonstracoes Contabeis
    def add_register_j005
      add_register(
        "J005",
        format_date(@start_date),               # DT_INI
        format_date(@end_date),                 # DT_FIN
        "0",                                    # ID_DEM (0=Individual)
        "2"                                     # CAB_DEM (2=Exercicio social)
      )
    end

    # Generate J100 - Balanco Patrimonial
    def generate_balance_sheet
      sequence = 0

      # Assets
      @company.accounts.assets.ordered.find_each do |account|
        balance = calculate_account_balance(account, nil, @end_date)[:closing]
        next if balance.zero? && account.analytical?

        sequence += 1
        add_register_j100(sequence, account, balance, "A")
      end

      # Liabilities
      @company.accounts.liabilities.ordered.find_each do |account|
        balance = calculate_account_balance(account, nil, @end_date)[:closing]
        next if balance.zero? && account.analytical?

        sequence += 1
        add_register_j100(sequence, account, balance, "P")
      end

      # Equity
      @company.accounts.equity.ordered.find_each do |account|
        balance = calculate_account_balance(account, nil, @end_date)[:closing]
        next if balance.zero? && account.analytical?

        sequence += 1
        add_register_j100(sequence, account, balance, "PL")
      end
    end

    # Registro J100 - Balanco Patrimonial
    def add_register_j100(sequence, account, balance, grupo)
      add_register(
        "J100",
        account.code,                           # COD_AGL
        account.depth.to_s,                     # NIVEL_AGL
        sped_account_indicator(account),        # IND_GRP_BAL
        account.name.truncate(255),             # DESCR_COD_AGL
        format_value(balance.abs),              # VL_CTA
        balance >= 0 ? "D" : "C",               # IND_DC_BAL
        ""                                      # VL_CTA_ULT_DRE
      )
    end

    # Generate J150 - DRE
    def generate_income_statement
      sequence = 0

      # Revenue accounts
      @company.accounts.revenues.ordered.find_each do |account|
        balance = calculate_account_balance(account, @start_date, @end_date)[:closing]
        next if balance.zero? && account.analytical?

        sequence += 1
        add_register_j150(sequence, account, balance)
      end

      # Cost accounts
      @company.accounts.costs.ordered.find_each do |account|
        balance = calculate_account_balance(account, @start_date, @end_date)[:closing]
        next if balance.zero? && account.analytical?

        sequence += 1
        add_register_j150(sequence, account, balance)
      end

      # Expense accounts
      @company.accounts.expenses.ordered.find_each do |account|
        balance = calculate_account_balance(account, @start_date, @end_date)[:closing]
        next if balance.zero? && account.analytical?

        sequence += 1
        add_register_j150(sequence, account, balance)
      end
    end

    # Registro J150 - DRE
    def add_register_j150(sequence, account, balance)
      add_register(
        "J150",
        account.code,                           # COD_AGL
        account.depth.to_s,                     # NIVEL_AGL
        account.name.truncate(255),             # DESCR_COD_AGL
        format_value(balance.abs),              # VL_CTA
        balance >= 0 ? "D" : "C",               # IND_VL
        ""                                      # VL_CTA_ULT_DRE
      )
    end

    # Registro J800 - Outras Informacoes
    def add_register_j800
      # Skip - optional block for additional information
    end

    # Registro J900 - Termo de Encerramento
    def add_register_j900
      add_register(
        "J900",
        "TERMO DE ENCERRAMENTO",                # TERM
        total_lines.to_s,                       # NUM_ORD
        @company.name.truncate(100),            # NAT_LIVR
        format_date(Date.current),              # DT_INI_ESC
        "",                                     # DT_FIN_ESC
        ""                                      # HASH
      )
    end

    # Registro J930 - Identificacao dos Signatarios
    def add_register_j930
      # Accountant
      add_register(
        "J930",
        @signatory_name.truncate(100),          # IDENT_NOM
        clean_cpf(@signatory_cpf),              # IDENT_CPF
        "900",                                  # IDENT_QUALIF (900=Contador)
        "",                                     # COD_ASSIN
        "",                                     # IND_CRC
        "",                                     # EMAIL
        "",                                     # FONE
        "",                                     # UF_CRC
        "",                                     # NUM_SEQ_CRC
        "",                                     # DT_CRC
        ""                                      # IND_RESP_LEGAL
      )
    end

    # Registro J990 - Encerramento do Bloco J
    def add_register_j990
      add_register("J990", (@register_counts["J"] + 1).to_s)
    end

    # ====================
    # BLOCK 9 - CONTROL
    # ====================

    def generate_block_9
      add_register_9001
      add_register_9900_all
      add_register_9990
      add_register_9999
    end

    # Registro 9001 - Abertura do Bloco 9
    def add_register_9001
      add_register("9001", "0")
    end

    # Registro 9900 - Registros do Arquivo
    def add_register_9900_all
      # Count all register types
      counts = Hash.new(0)
      @registers.each do |reg|
        type = reg.split("|")[1]
        counts[type] += 1
      end

      # Add 9900 for each type plus itself and 9990, 9999
      counts["9900"] = counts.size + 3  # +3 for 9900, 9990, 9999
      counts["9990"] = 1
      counts["9999"] = 1

      counts.sort.each do |type, count|
        add_register(
          "9900",
          type,
          count.to_s
        )
      end
    end

    # Registro 9990 - Encerramento do Bloco 9
    def add_register_9990
      add_register("9990", (@register_counts["9"] + 2).to_s)  # +2 for 9990 and 9999
    end

    # Registro 9999 - Encerramento do Arquivo Digital
    def add_register_9999
      add_register("9999", (@registers.size + 1).to_s)
    end

    # ====================
    # HELPER METHODS
    # ====================

    def add_register(type, *fields)
      line = "|#{type}|#{fields.join('|')}|"
      @registers << line
      block = type[0]
      @register_counts[block] += 1
    end

    def format_date(date)
      return "" if date.nil?
      date.strftime("%d%m%Y")
    end

    def format_value(value)
      return "0,00" if value.nil? || value.zero?
      # Brazilian format with comma as decimal separator
      format("%.2f", value.abs).gsub(".", ",")
    end

    def clean_cnpj(cnpj)
      cnpj.to_s.gsub(/\D/, "").rjust(14, "0")
    end

    def clean_cpf(cpf)
      cpf.to_s.gsub(/\D/, "").rjust(11, "0")
    end

    def clean_ie(ie)
      ie.to_s.gsub(/\D/, "")
    end

    def clean_cep(cep)
      cep.to_s.gsub(/\D/, "").rjust(8, "0")
    end

    def clean_document(doc)
      doc.to_s.gsub(/\D/, "")
    end

    def ibge_code(city, state)
      # State IBGE codes
      codes = {
        "AC" => "12", "AL" => "27", "AM" => "13", "AP" => "16",
        "BA" => "29", "CE" => "23", "DF" => "53", "ES" => "32",
        "GO" => "52", "MA" => "21", "MG" => "31", "MS" => "50",
        "MT" => "51", "PA" => "15", "PB" => "25", "PE" => "26",
        "PI" => "22", "PR" => "41", "RJ" => "33", "RN" => "24",
        "RO" => "11", "RR" => "14", "RS" => "43", "SC" => "42",
        "SE" => "28", "SP" => "35", "TO" => "17"
      }
      # Returns state code + generic municipality (in production, use IBGE table)
      "#{codes[state] || '35'}00000"
    end

    def sped_account_indicator(account)
      account.analytical? ? "A" : "S"
    end

    def cpc_pme_indicator
      # TIP_ECD: 0=ECD Normal, 1=ECD PME (small business)
      @company.simples_nacional? ? "1" : "0"
    end

    def calculate_account_balance(account, start_date, end_date)
      entries_before = if start_date
        @company.ledger_entries
                .by_account(account.id)
                .where("entry_date < ?", start_date)
      else
        @company.ledger_entries.none
      end

      entries_period = if start_date && end_date
        @company.ledger_entries
                .by_account(account.id)
                .by_date_range(start_date, end_date)
      else
        @company.ledger_entries
                .by_account(account.id)
                .where("entry_date <= ?", end_date)
      end

      debits_before = entries_before.sum(:debit_amount)
      credits_before = entries_before.sum(:credit_amount)
      period_debits = entries_period.sum(:debit_amount)
      period_credits = entries_period.sum(:credit_amount)

      # Calculate balances based on account nature
      opening = calculate_net_balance(account, debits_before, credits_before)
      closing = calculate_net_balance(account, debits_before + period_debits, credits_before + period_credits)

      {
        opening: opening.abs,
        opening_indicator: balance_indicator(account, opening),
        debits: period_debits,
        credits: period_credits,
        closing: closing.abs,
        closing_indicator: balance_indicator(account, closing)
      }
    end

    def calculate_net_balance(account, total_debits, total_credits)
      if account.debit?
        total_debits - total_credits
      else
        total_credits - total_debits
      end
    end

    def balance_indicator(account, balance)
      return "D" if balance.zero?

      if balance >= 0
        account.debit? ? "D" : "C"
      else
        account.debit? ? "C" : "D"
      end
    end

    def calculate_cost_center_balance(account, cost_center, start_date, end_date)
      entries = @company.ledger_entries
                        .by_account(account.id)
                        .by_cost_center(cost_center.id)
                        .by_date_range(start_date, end_date)

      debits = entries.sum(:debit_amount)
      credits = entries.sum(:credit_amount)

      if account.debit?
        debits - credits
      else
        credits - debits
      end
    end

    def total_lines
      @registers.size
    end

    def generate_filename
      period = @start_date.strftime("%Y%m")
      cnpj = clean_cnpj(@company.cnpj)
      "ECD_#{cnpj}_#{period}.txt"
    end
  end
end
