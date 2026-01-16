# frozen_string_literal: true

module Fiscal
  # TaxCalculator provides unified tax calculation for Brazilian fiscal operations.
  # Supports ICMS, ICMS-ST, PIS, COFINS, IPI, and ISS calculations based on
  # company tax regime (Simples Nacional, Lucro Presumido, Lucro Real) and
  # operation type (entrada/saida).
  #
  # Usage:
  #   calculator = Fiscal::TaxCalculator.new(company)
  #   result = calculator.calculate_icms(item_params)
  #   result = calculator.calculate_all(item_params)
  #
  class TaxCalculator
    # Standard ICMS rates by state (internal operations)
    ICMS_INTERNAL_RATES = {
      "AC" => 19.0, "AL" => 19.0, "AM" => 20.0, "AP" => 18.0,
      "BA" => 20.5, "CE" => 20.0, "DF" => 20.0, "ES" => 17.0,
      "GO" => 19.0, "MA" => 22.0, "MG" => 18.0, "MS" => 17.0,
      "MT" => 17.0, "PA" => 19.0, "PB" => 20.0, "PE" => 20.5,
      "PI" => 21.0, "PR" => 19.5, "RJ" => 22.0, "RN" => 20.0,
      "RO" => 19.5, "RR" => 20.0, "RS" => 17.0, "SC" => 17.0,
      "SE" => 19.0, "SP" => 18.0, "TO" => 20.0
    }.freeze

    # Interstate ICMS rates based on origin state
    ICMS_INTERSTATE_RATES = {
      # From South/Southeast (SP, RJ, MG, PR, RS, SC) to North/Northeast/Center-West
      "south_southeast_to_others" => 7.0,
      # From North/Northeast/Center-West to any state
      "others_to_any" => 12.0,
      # From South/Southeast to South/Southeast
      "south_southeast_to_south_southeast" => 12.0
    }.freeze

    # South and Southeast states for interstate ICMS calculation
    SOUTH_SOUTHEAST_STATES = %w[SP RJ MG PR RS SC ES].freeze

    # PIS/COFINS rates by tax regime
    PIS_RATES = {
      cumulative: 0.65,      # Lucro Presumido
      non_cumulative: 1.65   # Lucro Real
    }.freeze

    COFINS_RATES = {
      cumulative: 3.0,       # Lucro Presumido
      non_cumulative: 7.6    # Lucro Real
    }.freeze

    # Simples Nacional credit rates by revenue bracket (Anexo I - Comercio)
    SIMPLES_NACIONAL_ICMS_CREDIT = {
      1 => 1.25,  # Up to R$ 180,000.00
      2 => 1.86,  # R$ 180,000.01 to R$ 360,000.00
      3 => 2.33,  # R$ 360,000.01 to R$ 720,000.00
      4 => 2.56,  # R$ 720,000.01 to R$ 1,800,000.00
      5 => 2.58,  # R$ 1,800,000.01 to R$ 3,600,000.00
      6 => 2.82   # R$ 3,600,000.01 to R$ 4,800,000.00
    }.freeze

    # Common IPI rates by product category (simplified)
    IPI_RATES = {
      industrialized: 10.0,
      essential: 0.0,
      superfluous: 30.0,
      default: 5.0
    }.freeze

    # ISS rate range by municipality (typically 2% to 5%)
    ISS_RATE_RANGE = { min: 2.0, max: 5.0 }.freeze

    Result = Struct.new(:success?, :taxes, :errors, keyword_init: true)
    TaxResult = Struct.new(:base, :rate, :amount, :cst, :additional_info, keyword_init: true)

    attr_reader :company

    def initialize(company)
      @company = company
    end

    # Calculate all applicable taxes for an item
    # @param params [Hash] Item parameters including:
    #   - total_value: Base value for calculation
    #   - operation_type: :incoming or :outgoing
    #   - is_service: true/false
    #   - ncm_code: NCM code (optional)
    #   - cfop_code: CFOP code
    #   - destination_state: Destination UF (optional)
    #   - icms_cst/csosn, pis_cst, cofins_cst, ipi_cst: Tax situation codes
    #   - rates: Hash of override rates (optional)
    #   - discount_value, freight_value, insurance_value, other_expenses: Additional values
    # @return [Result] with taxes hash containing all calculated taxes
    def calculate_all(params)
      errors = []
      taxes = {}

      begin
        # Calculate ICMS (for products)
        unless params[:is_service]
          icms_result = calculate_icms(params)
          taxes[:icms] = icms_result
          errors.concat(icms_result.errors) unless icms_result.success?

          # Calculate ICMS-ST if applicable
          if requires_icms_st?(params)
            icms_st_result = calculate_icms_st(params)
            taxes[:icms_st] = icms_st_result
          end

          # Calculate IPI (for products only)
          ipi_result = calculate_ipi(params)
          taxes[:ipi] = ipi_result
          errors.concat(ipi_result.errors) unless ipi_result.success?
        end

        # Calculate PIS
        pis_result = calculate_pis(params)
        taxes[:pis] = pis_result
        errors.concat(pis_result.errors) unless pis_result.success?

        # Calculate COFINS
        cofins_result = calculate_cofins(params)
        taxes[:cofins] = cofins_result
        errors.concat(cofins_result.errors) unless cofins_result.success?

        # Calculate ISS (for services)
        if params[:is_service]
          iss_result = calculate_iss(params)
          taxes[:iss] = iss_result
          errors.concat(iss_result.errors) unless iss_result.success?
        end

        Result.new(success?: errors.empty?, taxes: taxes, errors: errors)
      rescue StandardError => e
        Result.new(success?: false, taxes: taxes, errors: ["Erro no calculo: #{e.message}"])
      end
    end

    # Calculate ICMS based on CST/CSOSN and operation
    # @param params [Hash] Calculation parameters
    # @return [Result] with TaxResult
    def calculate_icms(params)
      errors = []
      tax_result = TaxResult.new(base: 0, rate: 0, amount: 0)

      begin
        cst = params[:icms_cst]
        csosn = params[:icms_csosn]

        # Determine which CST system to use based on tax regime
        if company.simples_nacional?
          result = calculate_icms_simples(params, csosn)
        else
          result = calculate_icms_normal(params, cst)
        end

        Result.new(success?: true, taxes: result, errors: [])
      rescue StandardError => e
        Result.new(success?: false, taxes: tax_result, errors: ["Erro ICMS: #{e.message}"])
      end
    end

    # Calculate ICMS-ST (Substituicao Tributaria)
    # @param params [Hash] Calculation parameters including :icms_st_mva, :icms_st_rate
    # @return [Result] with TaxResult
    def calculate_icms_st(params)
      begin
        total_value = params[:total_value].to_d
        discount = params[:discount_value].to_d
        freight = params[:freight_value].to_d
        insurance = params[:insurance_value].to_d
        other = params[:other_expenses].to_d
        ipi = params[:ipi_amount].to_d

        # MVA (Margem de Valor Agregado)
        mva = params[:icms_st_mva].to_d
        mva = 40.0 if mva.zero? # Default MVA if not specified

        # ICMS-ST rate (destination state internal rate)
        icms_st_rate = params[:icms_st_rate].to_d
        if icms_st_rate.zero?
          dest_state = params[:destination_state] || company.state
          icms_st_rate = ICMS_INTERNAL_RATES[dest_state] || 18.0
        end

        # Own ICMS
        own_icms_rate = params[:icms_rate].to_d
        own_icms_rate = calculate_icms_rate(params) if own_icms_rate.zero?

        # Base calculation
        base_operation = total_value - discount + freight + insurance + other + ipi

        # ICMS-ST base with MVA
        icms_st_base = (base_operation * (1 + mva / 100)).round(2)

        # ICMS-ST calculation
        own_icms = (base_operation * own_icms_rate / 100).round(2)
        icms_st_full = (icms_st_base * icms_st_rate / 100).round(2)
        icms_st_amount = (icms_st_full - own_icms).round(2)
        icms_st_amount = 0 if icms_st_amount.negative?

        tax_result = TaxResult.new(
          base: icms_st_base,
          rate: icms_st_rate,
          amount: icms_st_amount,
          cst: params[:icms_cst] || params[:icms_csosn],
          additional_info: { mva: mva, own_icms: own_icms }
        )

        Result.new(success?: true, taxes: tax_result, errors: [])
      rescue StandardError => e
        Result.new(
          success?: false,
          taxes: TaxResult.new(base: 0, rate: 0, amount: 0),
          errors: ["Erro ICMS-ST: #{e.message}"]
        )
      end
    end

    # Calculate PIS
    # @param params [Hash] Calculation parameters including :pis_cst
    # @return [Result] with TaxResult
    def calculate_pis(params)
      begin
        cst = params[:pis_cst]
        total_value = params[:total_value].to_d
        discount = params[:discount_value].to_d

        # Determine if PIS is taxable based on CST
        taxable_csts = %w[01 02 03]
        credit_csts = %w[50 51 52 53 54 55 56 60 61 62 63 64 65 66 67]

        unless taxable_csts.include?(cst) || (params[:operation_type] == :incoming && credit_csts.include?(cst))
          return Result.new(
            success?: true,
            taxes: TaxResult.new(base: 0, rate: 0, amount: 0, cst: cst),
            errors: []
          )
        end

        # Determine rate based on CST and regime
        rate = params[:pis_rate].to_d
        if rate.zero?
          rate = determine_pis_rate(cst)
        end

        # Base calculation
        pis_base = (total_value - discount).round(2)
        pis_amount = (pis_base * rate / 100).round(2)

        tax_result = TaxResult.new(
          base: pis_base,
          rate: rate,
          amount: pis_amount,
          cst: cst
        )

        Result.new(success?: true, taxes: tax_result, errors: [])
      rescue StandardError => e
        Result.new(
          success?: false,
          taxes: TaxResult.new(base: 0, rate: 0, amount: 0),
          errors: ["Erro PIS: #{e.message}"]
        )
      end
    end

    # Calculate COFINS
    # @param params [Hash] Calculation parameters including :cofins_cst
    # @return [Result] with TaxResult
    def calculate_cofins(params)
      begin
        cst = params[:cofins_cst]
        total_value = params[:total_value].to_d
        discount = params[:discount_value].to_d

        # Determine if COFINS is taxable based on CST
        taxable_csts = %w[01 02 03]
        credit_csts = %w[50 51 52 53 54 55 56 60 61 62 63 64 65 66 67]

        unless taxable_csts.include?(cst) || (params[:operation_type] == :incoming && credit_csts.include?(cst))
          return Result.new(
            success?: true,
            taxes: TaxResult.new(base: 0, rate: 0, amount: 0, cst: cst),
            errors: []
          )
        end

        # Determine rate based on CST and regime
        rate = params[:cofins_rate].to_d
        if rate.zero?
          rate = determine_cofins_rate(cst)
        end

        # Base calculation
        cofins_base = (total_value - discount).round(2)
        cofins_amount = (cofins_base * rate / 100).round(2)

        tax_result = TaxResult.new(
          base: cofins_base,
          rate: rate,
          amount: cofins_amount,
          cst: cst
        )

        Result.new(success?: true, taxes: tax_result, errors: [])
      rescue StandardError => e
        Result.new(
          success?: false,
          taxes: TaxResult.new(base: 0, rate: 0, amount: 0),
          errors: ["Erro COFINS: #{e.message}"]
        )
      end
    end

    # Calculate IPI
    # @param params [Hash] Calculation parameters including :ipi_cst
    # @return [Result] with TaxResult
    def calculate_ipi(params)
      begin
        cst = params[:ipi_cst]
        total_value = params[:total_value].to_d
        discount = params[:discount_value].to_d

        # IPI taxable CSTs
        taxable_csts = %w[00 49 50 99]

        unless taxable_csts.include?(cst)
          return Result.new(
            success?: true,
            taxes: TaxResult.new(base: 0, rate: 0, amount: 0, cst: cst),
            errors: []
          )
        end

        # Determine rate
        rate = params[:ipi_rate].to_d
        if rate.zero?
          rate = determine_ipi_rate(params[:ncm_code])
        end

        # Base calculation
        ipi_base = (total_value - discount).round(2)
        ipi_amount = (ipi_base * rate / 100).round(2)

        tax_result = TaxResult.new(
          base: ipi_base,
          rate: rate,
          amount: ipi_amount,
          cst: cst
        )

        Result.new(success?: true, taxes: tax_result, errors: [])
      rescue StandardError => e
        Result.new(
          success?: false,
          taxes: TaxResult.new(base: 0, rate: 0, amount: 0),
          errors: ["Erro IPI: #{e.message}"]
        )
      end
    end

    # Calculate ISS (for services)
    # @param params [Hash] Calculation parameters including :iss_rate
    # @return [Result] with TaxResult
    def calculate_iss(params)
      begin
        total_value = params[:total_value].to_d
        discount = params[:discount_value].to_d

        # ISS rate (usually defined by municipality, default 5%)
        rate = params[:iss_rate].to_d
        rate = 5.0 if rate.zero?

        # Validate ISS rate range
        rate = ISS_RATE_RANGE[:min] if rate < ISS_RATE_RANGE[:min]
        rate = ISS_RATE_RANGE[:max] if rate > ISS_RATE_RANGE[:max]

        # Base calculation
        iss_base = (total_value - discount).round(2)
        iss_amount = (iss_base * rate / 100).round(2)

        # ISS withholding (retido na fonte)
        withheld = params[:iss_withheld] == true

        tax_result = TaxResult.new(
          base: iss_base,
          rate: rate,
          amount: iss_amount,
          additional_info: { withheld: withheld }
        )

        Result.new(success?: true, taxes: tax_result, errors: [])
      rescue StandardError => e
        Result.new(
          success?: false,
          taxes: TaxResult.new(base: 0, rate: 0, amount: 0),
          errors: ["Erro ISS: #{e.message}"]
        )
      end
    end

    # Get ICMS rate for interstate operations
    # @param origin_state [String] Origin UF
    # @param destination_state [String] Destination UF
    # @return [Float] ICMS rate
    def interstate_icms_rate(origin_state, destination_state)
      return ICMS_INTERNAL_RATES[destination_state] || 18.0 if origin_state == destination_state

      origin_south_southeast = SOUTH_SOUTHEAST_STATES.include?(origin_state)
      dest_south_southeast = SOUTH_SOUTHEAST_STATES.include?(destination_state)

      if origin_south_southeast
        dest_south_southeast ? 12.0 : 7.0
      else
        12.0
      end
    end

    # Get internal ICMS rate for a state
    # @param state [String] State UF
    # @return [Float] Internal ICMS rate
    def internal_icms_rate(state)
      ICMS_INTERNAL_RATES[state] || 18.0
    end

    # Suggest tax codes based on operation and tax regime
    # @param operation_type [Symbol] :incoming or :outgoing
    # @param is_service [Boolean]
    # @return [Hash] Suggested CST codes
    def suggest_cst_codes(operation_type, is_service: false)
      codes = {}

      if company.simples_nacional?
        if operation_type == :outgoing
          codes[:icms_csosn] = "102" # Tributada sem credito
          codes[:pis_cst] = "49"     # Outras saidas
          codes[:cofins_cst] = "49"  # Outras saidas
        else
          codes[:icms_csosn] = "500" # ICMS cobrado anteriormente por ST
          codes[:pis_cst] = "98"     # Outras entradas
          codes[:cofins_cst] = "98"  # Outras entradas
        end
      else
        if operation_type == :outgoing
          codes[:icms_cst] = "00"    # Tributada integralmente
          codes[:pis_cst] = "01"     # Aliquota normal
          codes[:cofins_cst] = "01"  # Aliquota normal
          codes[:ipi_cst] = "50"     # Saida tributada
        else
          codes[:icms_cst] = "00"    # Tributada integralmente
          codes[:pis_cst] = "50"     # Com direito a credito
          codes[:cofins_cst] = "50"  # Com direito a credito
          codes[:ipi_cst] = "00"     # Entrada com credito
        end
      end

      codes
    end

    # Calculate total taxes from a tax result hash
    # @param taxes [Hash] Hash of TaxResult objects
    # @return [BigDecimal] Total tax amount
    def total_tax_amount(taxes)
      taxes.values.sum { |t| t.is_a?(TaxResult) ? t.amount.to_d : 0 }
    end

    private

    def calculate_icms_normal(params, cst)
      total_value = params[:total_value].to_d
      discount = params[:discount_value].to_d
      freight = params[:freight_value].to_d
      insurance = params[:insurance_value].to_d
      other = params[:other_expenses].to_d
      ipi = params[:ipi_amount].to_d
      reduction = params[:icms_reduction].to_d

      # Taxable ICMS situations
      taxable_csts = %w[00 10 20 70 90]

      unless taxable_csts.include?(cst)
        return TaxResult.new(base: 0, rate: 0, amount: 0, cst: cst)
      end

      # Calculate base
      base = total_value - discount + freight + insurance + other

      # Add IPI to ICMS base for certain operations (entrada de industria)
      if params[:include_ipi_in_icms_base]
        base += ipi
      end

      # Apply reduction for CST 20, 70
      if reduction > 0 && %w[20 70].include?(cst)
        base = (base * (1 - reduction / 100)).round(2)
      end

      # Determine rate
      rate = params[:icms_rate].to_d
      rate = calculate_icms_rate(params) if rate.zero?

      amount = (base * rate / 100).round(2)

      TaxResult.new(
        base: base.round(2),
        rate: rate,
        amount: amount,
        cst: cst
      )
    end

    def calculate_icms_simples(params, csosn)
      total_value = params[:total_value].to_d
      discount = params[:discount_value].to_d

      # CSOSN codes that allow credit
      credit_csosn = %w[101 201 900]

      unless credit_csosn.include?(csosn)
        return TaxResult.new(base: 0, rate: 0, amount: 0, cst: csosn)
      end

      base = (total_value - discount).round(2)

      # Get Simples Nacional credit rate
      bracket = params[:simples_bracket] || 3 # Default to bracket 3
      rate = params[:icms_rate].to_d
      rate = SIMPLES_NACIONAL_ICMS_CREDIT[bracket] || 2.33 if rate.zero?

      amount = (base * rate / 100).round(2)

      TaxResult.new(
        base: base,
        rate: rate,
        amount: amount,
        cst: csosn,
        additional_info: { simples_bracket: bracket }
      )
    end

    def calculate_icms_rate(params)
      origin = company.state
      destination = params[:destination_state] || origin

      if origin == destination
        internal_icms_rate(origin)
      else
        interstate_icms_rate(origin, destination)
      end
    end

    def requires_icms_st?(params)
      cst = params[:icms_cst]
      csosn = params[:icms_csosn]

      st_csts = %w[10 30 60 70]
      st_csosns = %w[201 202 203 500]

      st_csts.include?(cst) || st_csosns.include?(csosn)
    end

    def determine_pis_rate(cst)
      # CST 01 = normal rate, CST 02 = differentiated rate
      if company.lucro_real?
        cst == "02" ? 1.65 : PIS_RATES[:non_cumulative]
      else
        cst == "02" ? 0.65 : PIS_RATES[:cumulative]
      end
    end

    def determine_cofins_rate(cst)
      # CST 01 = normal rate, CST 02 = differentiated rate
      if company.lucro_real?
        cst == "02" ? 7.6 : COFINS_RATES[:non_cumulative]
      else
        cst == "02" ? 3.0 : COFINS_RATES[:cumulative]
      end
    end

    def determine_ipi_rate(ncm_code)
      return IPI_RATES[:default] if ncm_code.blank?

      # Simplified IPI rate determination by NCM chapter
      # In production, this would use a full TIPI table
      chapter = ncm_code[0..1].to_i

      case chapter
      when 1..24
        # Food and agricultural products - generally lower IPI
        IPI_RATES[:essential]
      when 84..85
        # Machinery and electrical equipment
        IPI_RATES[:default]
      when 87
        # Vehicles - variable rates
        IPI_RATES[:industrialized]
      when 22, 24
        # Beverages and tobacco - higher rates
        IPI_RATES[:superfluous]
      else
        IPI_RATES[:default]
      end
    end
  end
end
