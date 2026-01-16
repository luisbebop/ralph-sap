# frozen_string_literal: true

module Sped
  # SPED ECF (Escrituracao Contabil Fiscal) file generator
  #
  # Generates the ECF file in compliance with Brazilian Federal Revenue
  # layout specifications. The ECF is part of SPED (Sistema Publico de
  # Escrituracao Digital) and contains fiscal accounting information.
  #
  # Reference: Manual de Orientacao do Leiaute da ECF (Receita Federal)
  # http://sped.rfb.gov.br/pasta/show/1644
  #
  # Main blocks:
  # - Block 0: Opening, identification and references
  # - Block C: Recuperation of ECD data
  # - Block E: Information from LALUR/LACS (Real Profit)
  # - Block J: Map of income allocation (Simples Nacional)
  # - Block K: Balance sheet adjustments and DRE
  # - Block L: Profit calculation (Real Profit)
  # - Block M: Tax calculation (Real Profit)
  # - Block N: IRPJ/CSLL calculation
  # - Block P: Presumed Profit calculation
  # - Block T: Arbitrated Profit calculation
  # - Block U: Tax-exempt entities
  # - Block X: Additional informations
  # - Block Y: General information
  # - Block 9: Control and closing
  #
  # Usage:
  #   result = Sped::EcfGenerator.new(
  #     company: company,
  #     start_date: Date.new(2024, 1, 1),
  #     end_date: Date.new(2024, 12, 31)
  #   ).call
  #
  #   if result.success?
  #     content = result.content
  #     filename = result.filename
  #   else
  #     errors = result.errors
  #   end
  #
  class EcfGenerator
    # ECF Layout version (Leiaute 10)
    LAYOUT_VERSION = "0019"

    # Form of taxation for IRPJ (Formas de Tributacao)
    TAXATION_FORMS = {
      lucro_real: "1",            # Lucro Real
      lucro_real_trimestral: "2", # Lucro Real - Estimativa/Trimestral
      lucro_presumido: "3",       # Lucro Presumido
      lucro_arbitrado: "4",       # Lucro Arbitrado
      isento: "5",                # Isento de IRPJ
      imune: "6",                 # Imune de IRPJ
      simples_nacional: "7",      # Simples Nacional (opcional)
      mei: "8"                    # MEI
    }.freeze

    # Qualification types for IRPJ
    QUALIFICATION_TYPES = {
      pj_geral: "01",                # PJ em Geral
      pj_componente_scp: "02",       # PJ Componente de SCP
      scp: "03",                     # SCP
      pj_financeira: "04",           # PJ do Setor Financeiro
      seguros: "05",                 # Seguros
      previdencia: "06",             # Previdencia Complementar
      corretora: "07",               # Corretora de Seguros
      rural: "08",                   # PJ Rural
      imune: "09",                   # Imune
      isenta: "10"                   # Isenta
    }.freeze

    # Special situations
    SITUATION_SPECIAL = {
      regular: "0",        # Regular
      abertura: "1",       # Abertura
      cisao: "2",          # Cisao
      fusao: "3",          # Fusao
      incorporacao: "4",   # Incorporacao
      encerramento: "5"    # Encerramento
    }.freeze

    # CSLL taxation form
    CSLL_TAXATION = {
      lucro_real: "1",
      lucro_presumido: "2",
      resultado_ajustado: "3",
      pj_isenta: "4",
      pj_imune: "5"
    }.freeze

    Result = Struct.new(:success?, :content, :filename, :errors, :register_count, keyword_init: true)

    def initialize(company:, start_date:, end_date:, situation: :regular,
                   signatory_name: nil, signatory_cpf: nil, accountant_name: nil,
                   accountant_cpf: nil, accountant_crc: nil)
      @company = company
      @start_date = start_date
      @end_date = end_date
      @situation = situation
      @signatory_name = signatory_name || "ADMINISTRADOR RESPONSAVEL"
      @signatory_cpf = signatory_cpf || "00000000000"
      @accountant_name = accountant_name || "CONTADOR RESPONSAVEL"
      @accountant_cpf = accountant_cpf || "00000000000"
      @accountant_crc = accountant_crc || "000000"
      @errors = []
      @registers = []
      @register_counts = Hash.new(0)
    end

    def call
      validate_inputs
      return failure_result if @errors.any?

      generate_block_0
      generate_block_c
      generate_block_j if @company.simples_nacional?
      generate_block_k
      generate_block_l if lucro_real?
      generate_block_m if lucro_real?
      generate_block_n
      generate_block_p if lucro_presumido?
      generate_block_x
      generate_block_y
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
        errors: ["Erro ao gerar arquivo ECF: #{e.message}"],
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

    def lucro_real?
      @company.lucro_real?
    end

    def lucro_presumido?
      @company.lucro_presumido?
    end

    # ====================
    # BLOCK 0 - OPENING
    # ====================

    def generate_block_0
      add_register_0000
      add_register_0001
      add_register_0010
      add_register_0020
      add_register_0030_all
      add_register_0035_all
      add_register_0930
      add_register_0990
    end

    # Registro 0000 - Abertura do Arquivo Digital
    def add_register_0000
      add_register(
        "0000",
        "LECF",                                    # LECF = Escrituracao Contabil Fiscal
        format_date(@start_date),                  # DT_INI
        format_date(@end_date),                    # DT_FIN
        @company.name.truncate(100),               # NOME
        clean_cnpj(@company.cnpj),                 # CNPJ
        @company.state,                            # UF
        clean_ie(@company.state_registration),     # IE
        ibge_code(@company.city, @company.state),  # COD_MUN
        clean_im(@company.municipal_registration), # IM
        SITUATION_SPECIAL[@situation],             # IND_SIT_INI_PER
        "0",                                       # SIT_ESPECIAL
        "",                                        # PAT_REMAN_CIS
        "0",                                       # IND_FIN_ESC
        "",                                        # COD_HASH_SUB
        "",                                        # HASH_ECF_ANTERIOR
        "N",                                       # OPT_REFIS
        "N",                                       # OPT_PAES
        ""                                         # CNPJ_SCP
      )
    end

    # Registro 0001 - Abertura do Bloco 0
    def add_register_0001
      add_register("0001", "0")
    end

    # Registro 0010 - Parametros de Tributacao
    def add_register_0010
      add_register(
        "0010",
        "",                                        # HASH_ECF_ANTERIOR
        "N",                                       # OPT_REFIS
        "N",                                       # OPT_PAES
        taxation_form,                             # FORMA_TRIB
        "",                                        # FORMA_APUR (for Lucro Real)
        csll_taxation_form,                        # COD_QUALIF_PJ
        qualification_type,                        # FORMA_TRIB_PER
        "",                                        # MES_BAL_RED
        "N",                                       # TIP_ESC_PRE
        "N",                                       # TIP_ENT
        "N",                                       # FORMA_APUR_I
        "",                                        # APUR_CSLL
        "N"                                        # IND_REC_RECEITA
      )
    end

    # Registro 0020 - Parametros Complementares
    def add_register_0020
      add_register(
        "0020",
        "N",                                       # IND_ALIQ_CSLL
        "N",                                       # IND_QTE_SCP
        "N",                                       # IND_ADM_FUN_CLU
        "N",                                       # IND_PART_CONS
        "N",                                       # IND_OP_EXT
        "N",                                       # IND_OP_VINC
        "N",                                       # IND_PJ_HABILITADA
        "N",                                       # IND_POLO_AM
        "N",                                       # IND_ATIV_RURAL
        "N",                                       # IND_LUC_EXP
        "N",                                       # IND_RED_ISEN
        "N",                                       # IND_FIN
        "N",                                       # IND_DOA_ELEIT
        "N",                                       # IND_PART_EXT
        "N",                                       # IND_MOEDA_FUNC
        "N",                                       # IND_ROY_REC
        "N",                                       # IND_ROY_PAG
        "N",                                       # IND_REND_PART
        "N",                                       # IND_PGT_EXT
        "N",                                       # IND_REC_EXT
        "N",                                       # IND_ATIV_EXTR
        "N",                                       # IND_COM_EXP
        "N",                                       # IND_CAP_INF
        "N",                                       # IND_PGTO_JUR
        "N",                                       # IND_PGTO_DIV
        "N",                                       # IND_PART_COLIG
        "N"                                        # IND_VEND_MERC
      )
    end

    # Registro 0030 - Dados Cadastrais
    def add_register_0030_all
      add_register(
        "0030",
        clean_cnpj(@company.cnpj),                 # CNPJ
        @company.name.truncate(100),               # NOME
        "3",                                       # IND_NAT_PJ (3=PJ em geral)
        cnae_code,                                 # COD_ATIV
        @company.street.to_s.truncate(60),         # END
        @company.number.to_s,                      # NUM
        @company.complement.to_s.truncate(60),     # COMPL
        @company.neighborhood.to_s.truncate(60),   # BAIRRO
        @company.state.to_s,                       # UF
        ibge_code(@company.city, @company.state),  # COD_MUN
        clean_cep(@company.zip_code),              # CEP
        clean_phone(@company.phone),               # NUM_TEL
        @company.email.to_s.truncate(60),          # EMAIL
        ""                                         # NIRE
      )
    end

    # Registro 0035 - Identificacao das SCP
    def add_register_0035_all
      # Only if company has SCP (Sociedade em Conta de Participacao)
      # Skip for now - most companies don't use this
    end

    # Registro 0930 - Identificacao dos Signatarios
    def add_register_0930
      # Administrator/Legal representative
      add_register(
        "0930",
        @signatory_name.truncate(100),             # IDENT_NOM
        clean_cpf(@signatory_cpf),                 # IDENT_CPF
        "001",                                     # IDENT_QUALIF (001=Administrador)
        "",                                        # IND_CRC
        @company.email.to_s.truncate(60),          # EMAIL
        clean_phone(@company.phone)                # FONE
      )

      # Accountant
      add_register(
        "0930",
        @accountant_name.truncate(100),            # IDENT_NOM
        clean_cpf(@accountant_cpf),                # IDENT_CPF
        "900",                                     # IDENT_QUALIF (900=Contador)
        @accountant_crc,                           # IND_CRC
        @company.email.to_s.truncate(60),          # EMAIL
        clean_phone(@company.phone)                # FONE
      )
    end

    # Registro 0990 - Encerramento do Bloco 0
    def add_register_0990
      add_register("0990", (@register_counts["0"] + 1).to_s)
    end

    # ====================
    # BLOCK C - ECD RECOVERY
    # ====================

    def generate_block_c
      add_register_c001
      add_register_c040
      add_register_c050_all
      add_register_c990
    end

    # Registro C001 - Abertura do Bloco C
    def add_register_c001
      has_accounts = @company.accounts.exists?
      add_register("C001", has_accounts ? "0" : "1")
    end

    # Registro C040 - Identificacao do Plano de Contas (Recuperado da ECD)
    def add_register_c040
      return unless @company.accounts.exists?

      add_register(
        "C040",
        "01",                                      # COD_CRIT
        format_date(@start_date),                  # DT_INI
        format_date(@end_date),                    # DT_FIN
        clean_cnpj(@company.cnpj)                  # CNPJ
      )
    end

    # Registro C050 - Plano de Contas (Recuperado)
    def add_register_c050_all
      return unless @company.accounts.exists?

      @company.accounts.ordered.find_each do |account|
        add_register(
          "C050",
          format_date(@start_date),                # DT_ALT
          account.code,                            # COD_CTA
          account.nature == "debit" ? "D" : "C",   # COD_CTA_REF
          sped_account_indicator(account),         # IND_CTA
          account.depth.to_s,                      # NIVEL
          account.name.truncate(255)               # CTA
        )
      end
    end

    # Registro C990 - Encerramento do Bloco C
    def add_register_c990
      add_register("C990", (@register_counts["C"] + 1).to_s)
    end

    # ====================
    # BLOCK J - SIMPLES NACIONAL
    # ====================

    def generate_block_j
      add_register_j001
      add_register_j050
      add_register_j990
    end

    # Registro J001 - Abertura do Bloco J
    def add_register_j001
      add_register("J001", "0")
    end

    # Registro J050 - Mapa de Destinacao do Resultado
    def add_register_j050
      # Generate income distribution map for Simples Nacional
      net_income = calculate_net_income
      return if net_income.zero?

      add_register(
        "J050",
        format_value(net_income.abs),              # VL_RCTO
        net_income >= 0 ? "L" : "P",               # TIP_LAN (L=Lucro, P=Prejuizo)
        "",                                        # VL_TRANSF (transfer value)
        "",                                        # VL_RES_CAP (capital reserve)
        "",                                        # VL_RES_LUC (profit reserve)
        "",                                        # VL_LUC_ACU (accumulated profit)
        "",                                        # VL_DIV_PROP (dividends)
        ""                                         # VL_DIV_PRE (priority dividends)
      )
    end

    # Registro J990 - Encerramento do Bloco J
    def add_register_j990
      add_register("J990", (@register_counts["J"] + 1).to_s)
    end

    # ====================
    # BLOCK K - BALANCE SHEET ADJUSTMENTS
    # ====================

    def generate_block_k
      add_register_k001
      add_register_k030
      add_register_k155_all
      add_register_k355_all
      add_register_k990
    end

    # Registro K001 - Abertura do Bloco K
    def add_register_k001
      add_register("K001", "0")
    end

    # Registro K030 - Periodo
    def add_register_k030
      add_register(
        "K030",
        format_date(@start_date),                  # DT_INI
        format_date(@end_date)                     # DT_FIN
      )
    end

    # Registro K155 - Saldos Finais das Contas Contabeis (Patrimoniais)
    def add_register_k155_all
      # Assets, Liabilities, and Equity accounts
      @company.accounts.balance_sheet.analytical.active.ordered.find_each do |account|
        balance_data = calculate_account_balance(account, nil, @end_date)
        next if balance_data[:closing].zero?

        add_register(
          "K155",
          account.code,                            # COD_CTA
          "",                                      # COD_CTA_REF
          format_value(balance_data[:closing]),    # VL_SLD_FIN
          balance_data[:closing_indicator]         # IND_DC
        )
      end
    end

    # Registro K355 - Saldos Finais das Contas Contabeis (Resultado)
    def add_register_k355_all
      # Revenue, Cost, and Expense accounts
      @company.accounts.income_statement.analytical.active.ordered.find_each do |account|
        balance_data = calculate_account_balance(account, @start_date, @end_date)
        next if balance_data[:closing].zero?

        add_register(
          "K355",
          account.code,                            # COD_CTA
          "",                                      # COD_CTA_REF
          format_value(balance_data[:closing]),    # VL_SLD_FIN
          balance_data[:closing_indicator]         # IND_DC
        )
      end
    end

    # Registro K990 - Encerramento do Bloco K
    def add_register_k990
      add_register("K990", (@register_counts["K"] + 1).to_s)
    end

    # ====================
    # BLOCK L - REAL PROFIT CALCULATION
    # ====================

    def generate_block_l
      add_register_l001
      add_register_l030
      add_register_l100_all
      add_register_l200
      add_register_l300_all
      add_register_l990
    end

    # Registro L001 - Abertura do Bloco L
    def add_register_l001
      add_register("L001", "0")
    end

    # Registro L030 - Identificacao do Periodo
    def add_register_l030
      add_register(
        "L030",
        format_date(@start_date),                  # DT_INI
        format_date(@end_date),                    # DT_FIN
        "A"                                        # PER_APUR (A=Anual)
      )
    end

    # Registro L100 - Balanco Patrimonial
    def add_register_l100_all
      @company.accounts.balance_sheet.analytical.active.ordered.find_each do |account|
        balance_data = calculate_account_balance(account, nil, @end_date)
        next if balance_data[:closing].zero?

        add_register(
          "L100",
          account.code,                            # CODIGO
          account.name.truncate(255),              # DESCRICAO
          balance_sheet_type(account),             # TIPO (A=Ativo, P=Passivo)
          account.depth.to_s,                      # NIVEL
          sped_account_indicator(account),         # COD_NAT (S=Sintetica, A=Analitica)
          format_value(balance_data[:closing]),    # VL_CTA
          balance_data[:closing_indicator]         # IND_DC
        )
      end
    end

    # Registro L200 - Demonstrativo do Lucro Real
    def add_register_l200
      net_income = calculate_net_income
      add_register(
        "L200",
        format_value(net_income.abs),              # VL_LC_ANT
        net_income >= 0 ? "L" : "P"                # IND_VL (L=Lucro, P=Prejuizo)
      )
    end

    # Registro L300 - DRE
    def add_register_l300_all
      @company.accounts.income_statement.analytical.active.ordered.find_each do |account|
        balance_data = calculate_account_balance(account, @start_date, @end_date)
        next if balance_data[:closing].zero?

        add_register(
          "L300",
          account.code,                            # CODIGO
          account.name.truncate(255),              # DESCRICAO
          dre_type(account),                       # TIPO (R=Receita, D=Deducao, C=Custo, X=Despesa)
          account.depth.to_s,                      # NIVEL
          sped_account_indicator(account),         # COD_NAT
          format_value(balance_data[:closing]),    # VL_CTA
          balance_data[:closing_indicator]         # IND_VL
        )
      end
    end

    # Registro L990 - Encerramento do Bloco L
    def add_register_l990
      add_register("L990", (@register_counts["L"] + 1).to_s)
    end

    # ====================
    # BLOCK M - REAL PROFIT TAX
    # ====================

    def generate_block_m
      add_register_m001
      add_register_m010
      add_register_m300
      add_register_m350
      add_register_m990
    end

    # Registro M001 - Abertura do Bloco M
    def add_register_m001
      add_register("M001", "0")
    end

    # Registro M010 - Identificacao do Periodo
    def add_register_m010
      add_register(
        "M010",
        format_date(@start_date),                  # DT_INI
        format_date(@end_date)                     # DT_FIN
      )
    end

    # Registro M300 - IRPJ sobre Lucro Real
    def add_register_m300
      net_income = calculate_net_income
      tax_base = [net_income, 0].max
      irpj = calculate_irpj(tax_base)

      add_register(
        "M300",
        format_value(tax_base),                    # VL_BC_IRPJ
        format_value(irpj[:normal]),               # VL_IRPJ (15%)
        format_value(irpj[:additional])            # VL_IRPJ_AD (10% adicional)
      )
    end

    # Registro M350 - CSLL sobre Lucro Real
    def add_register_m350
      net_income = calculate_net_income
      tax_base = [net_income, 0].max
      csll = calculate_csll(tax_base)

      add_register(
        "M350",
        format_value(tax_base),                    # VL_BC_CSLL
        format_value(csll)                         # VL_CSLL
      )
    end

    # Registro M990 - Encerramento do Bloco M
    def add_register_m990
      add_register("M990", (@register_counts["M"] + 1).to_s)
    end

    # ====================
    # BLOCK N - IRPJ/CSLL CALCULATION
    # ====================

    def generate_block_n
      add_register_n001
      add_register_n030
      add_register_n500 if lucro_real?
      add_register_n620
      add_register_n630
      add_register_n990
    end

    # Registro N001 - Abertura do Bloco N
    def add_register_n001
      add_register("N001", "0")
    end

    # Registro N030 - Identificacao do Periodo
    def add_register_n030
      add_register(
        "N030",
        format_date(@start_date),                  # DT_INI
        format_date(@end_date)                     # DT_FIN
      )
    end

    # Registro N500 - IRPJ Lucro Real
    def add_register_n500
      net_income = calculate_net_income
      tax_base = [net_income, 0].max
      irpj = calculate_irpj(tax_base)
      total_irpj = irpj[:normal] + irpj[:additional]

      add_register(
        "N500",
        format_value(tax_base),                    # VL_BC_IRPJ
        format_value(irpj[:normal]),               # VL_IRPJ
        format_value(irpj[:additional]),           # VL_IRPJ_AD
        format_value(total_irpj)                   # VL_IRPJ_TOT
      )
    end

    # Registro N620 - IRPJ Devido
    def add_register_n620
      net_income = calculate_net_income
      tax_base = [net_income, 0].max
      irpj = calculate_irpj(tax_base)
      total_irpj = irpj[:normal] + irpj[:additional]

      add_register(
        "N620",
        format_value(total_irpj),                  # VL_IRPJ_TOT
        "0,00",                                    # VL_DEDUCOES
        format_value(total_irpj)                   # VL_IRPJ_DEV
      )
    end

    # Registro N630 - CSLL Devido
    def add_register_n630
      net_income = calculate_net_income
      tax_base = [net_income, 0].max
      csll = calculate_csll(tax_base)

      add_register(
        "N630",
        format_value(csll),                        # VL_CSLL_TOT
        "0,00",                                    # VL_DEDUCOES
        format_value(csll)                         # VL_CSLL_DEV
      )
    end

    # Registro N990 - Encerramento do Bloco N
    def add_register_n990
      add_register("N990", (@register_counts["N"] + 1).to_s)
    end

    # ====================
    # BLOCK P - PRESUMED PROFIT
    # ====================

    def generate_block_p
      add_register_p001
      add_register_p030
      add_register_p100
      add_register_p150
      add_register_p200
      add_register_p300
      add_register_p400
      add_register_p500
      add_register_p990
    end

    # Registro P001 - Abertura do Bloco P
    def add_register_p001
      add_register("P001", "0")
    end

    # Registro P030 - Identificacao do Periodo
    def add_register_p030
      add_register(
        "P030",
        format_date(@start_date),                  # DT_INI
        format_date(@end_date)                     # DT_FIN
      )
    end

    # Registro P100 - Receita Bruta - Lucro Presumido
    def add_register_p100
      gross_revenue = calculate_gross_revenue

      add_register(
        "P100",
        "01",                                      # CODIGO (01=Receita Bruta Geral)
        "Receita Bruta de Vendas e Servicos",      # DESCRICAO
        format_value(gross_revenue)                # VALOR
      )
    end

    # Registro P150 - Base de Calculo IRPJ - Lucro Presumido
    def add_register_p150
      gross_revenue = calculate_gross_revenue
      # Default presumption rate for services/commerce: 32% / 8%
      presumption_rate = @company.cnae.to_s.start_with?("4") ? 0.08 : 0.32
      tax_base = gross_revenue * presumption_rate

      add_register(
        "P150",
        format_value(gross_revenue),               # VL_REC_BRT
        format_value(presumption_rate * 100),      # PERC_PRES
        format_value(tax_base)                     # VL_BC_IRPJ
      )
    end

    # Registro P200 - IRPJ sobre Lucro Presumido
    def add_register_p200
      gross_revenue = calculate_gross_revenue
      presumption_rate = @company.cnae.to_s.start_with?("4") ? 0.08 : 0.32
      tax_base = gross_revenue * presumption_rate
      irpj = calculate_irpj(tax_base)

      add_register(
        "P200",
        format_value(tax_base),                    # VL_BC_IRPJ
        format_value(irpj[:normal]),               # VL_IRPJ
        format_value(irpj[:additional])            # VL_IRPJ_AD
      )
    end

    # Registro P300 - Base de Calculo CSLL - Lucro Presumido
    def add_register_p300
      gross_revenue = calculate_gross_revenue
      # CSLL presumption: 32% for services, 12% for others
      csll_rate = @company.cnae.to_s.start_with?("4") ? 0.12 : 0.32
      tax_base = gross_revenue * csll_rate

      add_register(
        "P300",
        format_value(gross_revenue),               # VL_REC_BRT
        format_value(csll_rate * 100),             # PERC_PRES
        format_value(tax_base)                     # VL_BC_CSLL
      )
    end

    # Registro P400 - CSLL sobre Lucro Presumido
    def add_register_p400
      gross_revenue = calculate_gross_revenue
      csll_rate = @company.cnae.to_s.start_with?("4") ? 0.12 : 0.32
      tax_base = gross_revenue * csll_rate
      csll = calculate_csll(tax_base)

      add_register(
        "P400",
        format_value(tax_base),                    # VL_BC_CSLL
        format_value(csll)                         # VL_CSLL
      )
    end

    # Registro P500 - Apuracao IRPJ/CSLL - Lucro Presumido
    def add_register_p500
      gross_revenue = calculate_gross_revenue
      irpj_rate = @company.cnae.to_s.start_with?("4") ? 0.08 : 0.32
      csll_rate = @company.cnae.to_s.start_with?("4") ? 0.12 : 0.32

      irpj_base = gross_revenue * irpj_rate
      csll_base = gross_revenue * csll_rate

      irpj = calculate_irpj(irpj_base)
      csll = calculate_csll(csll_base)
      total_irpj = irpj[:normal] + irpj[:additional]

      add_register(
        "P500",
        format_value(total_irpj),                  # VL_IRPJ
        format_value(csll)                         # VL_CSLL
      )
    end

    # Registro P990 - Encerramento do Bloco P
    def add_register_p990
      add_register("P990", (@register_counts["P"] + 1).to_s)
    end

    # ====================
    # BLOCK X - ADDITIONAL INFO
    # ====================

    def generate_block_x
      add_register_x001
      add_register_x990
    end

    # Registro X001 - Abertura do Bloco X
    def add_register_x001
      # Block X is optional - mark as empty
      add_register("X001", "1")
    end

    # Registro X990 - Encerramento do Bloco X
    def add_register_x990
      add_register("X990", (@register_counts["X"] + 1).to_s)
    end

    # ====================
    # BLOCK Y - GENERAL INFO
    # ====================

    def generate_block_y
      add_register_y001
      add_register_y600
      add_register_y800
      add_register_y990
    end

    # Registro Y001 - Abertura do Bloco Y
    def add_register_y001
      add_register("Y001", "0")
    end

    # Registro Y600 - Identificacao da PJ
    def add_register_y600
      add_register(
        "Y600",
        format_date(@start_date),                  # DT_ALT
        @company.name.truncate(100),               # NOME
        clean_cnpj(@company.cnpj),                 # CNPJ
        @company.state.to_s,                       # UF
        clean_ie(@company.state_registration),     # IE
        ibge_code(@company.city, @company.state)   # COD_MUN
      )
    end

    # Registro Y800 - Outras Informacoes
    def add_register_y800
      # Optional additional text
      add_register(
        "Y800",
        "INF_AD",                                  # TIPO_DOC
        "Arquivo gerado automaticamente pelo sistema contabil" # DESC_DOC
      )
    end

    # Registro Y990 - Encerramento do Bloco Y
    def add_register_y990
      add_register("Y990", (@register_counts["Y"] + 1).to_s)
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
      counts = Hash.new(0)
      @registers.each do |reg|
        type = reg.split("|")[1]
        counts[type] += 1
      end

      # Add 9900 for each type plus itself and 9990, 9999
      counts["9900"] = counts.size + 3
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
      add_register("9990", (@register_counts["9"] + 2).to_s)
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
      return "0,00" if value.nil? || value.to_d.zero?
      format("%.2f", value.to_d.abs).gsub(".", ",")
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

    def clean_im(im)
      im.to_s.gsub(/\D/, "")
    end

    def clean_cep(cep)
      cep.to_s.gsub(/\D/, "").rjust(8, "0")
    end

    def clean_phone(phone)
      phone.to_s.gsub(/\D/, "")
    end

    def ibge_code(city, state)
      codes = {
        "AC" => "12", "AL" => "27", "AM" => "13", "AP" => "16",
        "BA" => "29", "CE" => "23", "DF" => "53", "ES" => "32",
        "GO" => "52", "MA" => "21", "MG" => "31", "MS" => "50",
        "MT" => "51", "PA" => "15", "PB" => "25", "PE" => "26",
        "PI" => "22", "PR" => "41", "RJ" => "33", "RN" => "24",
        "RO" => "11", "RR" => "14", "RS" => "43", "SC" => "42",
        "SE" => "28", "SP" => "35", "TO" => "17"
      }
      "#{codes[state] || '35'}00000"
    end

    def cnae_code
      @company.cnae.to_s.gsub(/\D/, "").presence || "0000000"
    end

    def sped_account_indicator(account)
      account.analytical? ? "A" : "S"
    end

    def taxation_form
      case @company.tax_regime
      when "lucro_real"
        TAXATION_FORMS[:lucro_real]
      when "lucro_presumido"
        TAXATION_FORMS[:lucro_presumido]
      when "simples_nacional"
        TAXATION_FORMS[:simples_nacional]
      else
        TAXATION_FORMS[:lucro_presumido]
      end
    end

    def csll_taxation_form
      case @company.tax_regime
      when "lucro_real"
        CSLL_TAXATION[:lucro_real]
      when "lucro_presumido"
        CSLL_TAXATION[:lucro_presumido]
      else
        CSLL_TAXATION[:lucro_presumido]
      end
    end

    def qualification_type
      QUALIFICATION_TYPES[:pj_geral]
    end

    def balance_sheet_type(account)
      case account.account_type
      when "asset" then "A"
      when "liability" then "P"
      when "equity" then "PL"
      else "O"
      end
    end

    def dre_type(account)
      case account.account_type
      when "revenue" then "R"
      when "cost" then "C"
      when "expense" then "D"
      else "O"
      end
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

    def calculate_net_income
      revenue = calculate_total_revenue
      costs = calculate_total_costs
      expenses = calculate_total_expenses

      revenue - costs - expenses
    end

    def calculate_gross_revenue
      @company.accounts.revenues.sum { |account|
        balance_data = calculate_account_balance(account, @start_date, @end_date)
        balance_data[:closing]
      }
    end

    def calculate_total_revenue
      @company.accounts.revenues.analytical.sum { |account|
        balance_data = calculate_account_balance(account, @start_date, @end_date)
        balance_data[:closing]
      }
    end

    def calculate_total_costs
      @company.accounts.costs.analytical.sum { |account|
        balance_data = calculate_account_balance(account, @start_date, @end_date)
        balance_data[:closing]
      }
    end

    def calculate_total_expenses
      @company.accounts.expenses.analytical.sum { |account|
        balance_data = calculate_account_balance(account, @start_date, @end_date)
        balance_data[:closing]
      }
    end

    # IRPJ calculation (15% + 10% additional above R$ 60,000/quarter or R$ 240,000/year)
    def calculate_irpj(tax_base)
      return { normal: 0, additional: 0 } if tax_base <= 0

      # 15% on total base
      normal = tax_base * 0.15

      # 10% additional on amount exceeding R$ 240,000/year
      annual_limit = 240_000
      additional = if tax_base > annual_limit
        (tax_base - annual_limit) * 0.10
      else
        0
      end

      { normal: normal, additional: additional }
    end

    # CSLL calculation (9% standard rate)
    def calculate_csll(tax_base)
      return 0 if tax_base <= 0
      tax_base * 0.09
    end

    def generate_filename
      period = @start_date.strftime("%Y%m")
      cnpj = clean_cnpj(@company.cnpj)
      "ECF_#{cnpj}_#{period}.txt"
    end
  end
end
