# frozen_string_literal: true

require "test_helper"

class Fiscal::TaxCalculatorTest < ActiveSupport::TestCase
  def setup
    @company = companies(:default)
    @calculator = Fiscal::TaxCalculator.new(@company)
  end

  # ============================================
  # Initialization Tests
  # ============================================

  test "initializes with company" do
    assert_equal @company, @calculator.company
  end

  # ============================================
  # ICMS Calculation Tests - Normal Regime
  # ============================================

  test "calculate_icms returns zero for non-taxable CST" do
    @company.update!(tax_regime: :lucro_presumido)

    params = {
      total_value: 1000.00,
      icms_cst: "40", # Isenta
      icms_csosn: nil
    }

    result = @calculator.calculate_icms(params)

    assert result.success?
    assert_equal 0, result.taxes.amount
    assert_equal "40", result.taxes.cst
  end

  test "calculate_icms for CST 00 normal regime" do
    @company.update!(tax_regime: :lucro_presumido, state: "SP")

    params = {
      total_value: 1000.00,
      discount_value: 0,
      freight_value: 0,
      insurance_value: 0,
      other_expenses: 0,
      icms_cst: "00",
      icms_csosn: nil,
      icms_rate: 18.0
    }

    result = @calculator.calculate_icms(params)

    assert result.success?
    assert_equal 1000.00, result.taxes.base
    assert_equal 18.0, result.taxes.rate
    assert_equal 180.00, result.taxes.amount
  end

  test "calculate_icms with reduction for CST 20" do
    @company.update!(tax_regime: :lucro_presumido, state: "SP")

    params = {
      total_value: 1000.00,
      discount_value: 0,
      freight_value: 0,
      insurance_value: 0,
      other_expenses: 0,
      icms_cst: "20",
      icms_reduction: 33.33,
      icms_rate: 18.0
    }

    result = @calculator.calculate_icms(params)

    assert result.success?
    # Base = 1000 * (1 - 33.33/100) = 666.70
    assert_in_delta 666.70, result.taxes.base, 0.01
    assert_equal 18.0, result.taxes.rate
    assert_in_delta 120.01, result.taxes.amount, 0.01
  end

  test "calculate_icms includes freight and insurance in base" do
    @company.update!(tax_regime: :lucro_presumido, state: "SP")

    params = {
      total_value: 1000.00,
      discount_value: 50.00,
      freight_value: 100.00,
      insurance_value: 50.00,
      other_expenses: 20.00,
      icms_cst: "00",
      icms_rate: 18.0
    }

    result = @calculator.calculate_icms(params)

    assert result.success?
    # Base = 1000 - 50 + 100 + 50 + 20 = 1120
    assert_equal 1120.00, result.taxes.base
    assert_in_delta 201.60, result.taxes.amount, 0.01
  end

  # ============================================
  # ICMS Calculation Tests - Simples Nacional
  # ============================================

  test "calculate_icms for Simples Nacional CSOSN 102" do
    @company.update!(tax_regime: :simples_nacional)

    params = {
      total_value: 1000.00,
      icms_csosn: "102", # Tributada sem permissao de credito
      discount_value: 0
    }

    result = @calculator.calculate_icms(params)

    assert result.success?
    # CSOSN 102 does not allow credit
    assert_equal 0, result.taxes.amount
  end

  test "calculate_icms for Simples Nacional CSOSN 101 with credit" do
    @company.update!(tax_regime: :simples_nacional)

    params = {
      total_value: 1000.00,
      icms_csosn: "101", # Tributada com permissao de credito
      discount_value: 0,
      simples_bracket: 3
    }

    result = @calculator.calculate_icms(params)

    assert result.success?
    # Bracket 3 credit rate = 2.33%
    assert_equal 1000.00, result.taxes.base
    assert_equal 2.33, result.taxes.rate
    assert_in_delta 23.30, result.taxes.amount, 0.01
  end

  # ============================================
  # ICMS-ST Calculation Tests
  # ============================================

  test "calculate_icms_st with MVA" do
    @company.update!(tax_regime: :lucro_presumido, state: "SP")

    params = {
      total_value: 1000.00,
      discount_value: 0,
      freight_value: 0,
      insurance_value: 0,
      other_expenses: 0,
      ipi_amount: 0,
      icms_rate: 12.0,       # Interstate rate
      icms_st_rate: 18.0,    # Destination internal rate
      icms_st_mva: 40.0      # MVA 40%
    }

    result = @calculator.calculate_icms_st(params)

    assert result.success?
    # ST Base = 1000 * 1.40 = 1400
    assert_equal 1400.00, result.taxes.base
    # Own ICMS = 1000 * 12% = 120
    # Full ST ICMS = 1400 * 18% = 252
    # ST = 252 - 120 = 132
    assert_in_delta 132.00, result.taxes.amount, 0.01
  end

  test "calculate_icms_st includes IPI in base" do
    @company.update!(tax_regime: :lucro_presumido, state: "SP")

    params = {
      total_value: 1000.00,
      discount_value: 0,
      freight_value: 0,
      insurance_value: 0,
      other_expenses: 0,
      ipi_amount: 100.00,
      icms_rate: 12.0,
      icms_st_rate: 18.0,
      icms_st_mva: 40.0
    }

    result = @calculator.calculate_icms_st(params)

    assert result.success?
    # Base operation = 1000 + 100 = 1100
    # ST Base = 1100 * 1.40 = 1540
    assert_equal 1540.00, result.taxes.base
  end

  # ============================================
  # PIS Calculation Tests
  # ============================================

  test "calculate_pis returns zero for non-taxable CST" do
    @company.update!(tax_regime: :lucro_presumido)

    params = {
      total_value: 1000.00,
      pis_cst: "04", # Monofasica
      discount_value: 0
    }

    result = @calculator.calculate_pis(params)

    assert result.success?
    assert_equal 0, result.taxes.amount
    assert_equal "04", result.taxes.cst
  end

  test "calculate_pis for Lucro Presumido CST 01" do
    @company.update!(tax_regime: :lucro_presumido)

    params = {
      total_value: 1000.00,
      pis_cst: "01",
      discount_value: 0,
      pis_rate: 0
    }

    result = @calculator.calculate_pis(params)

    assert result.success?
    assert_equal 1000.00, result.taxes.base
    # Cumulative rate = 0.65%
    assert_equal 0.65, result.taxes.rate
    assert_in_delta 6.50, result.taxes.amount, 0.01
  end

  test "calculate_pis for Lucro Real CST 01" do
    @company.update!(tax_regime: :lucro_real)

    params = {
      total_value: 1000.00,
      pis_cst: "01",
      discount_value: 0,
      pis_rate: 0
    }

    result = @calculator.calculate_pis(params)

    assert result.success?
    # Non-cumulative rate = 1.65%
    assert_equal 1.65, result.taxes.rate
    assert_in_delta 16.50, result.taxes.amount, 0.01
  end

  test "calculate_pis with custom rate" do
    @company.update!(tax_regime: :lucro_presumido)

    params = {
      total_value: 1000.00,
      pis_cst: "01",
      discount_value: 0,
      pis_rate: 2.0
    }

    result = @calculator.calculate_pis(params)

    assert result.success?
    assert_equal 2.0, result.taxes.rate
    assert_equal 20.00, result.taxes.amount
  end

  test "calculate_pis with discount" do
    @company.update!(tax_regime: :lucro_presumido)

    params = {
      total_value: 1000.00,
      pis_cst: "01",
      discount_value: 100.00,
      pis_rate: 0
    }

    result = @calculator.calculate_pis(params)

    assert result.success?
    assert_equal 900.00, result.taxes.base
    assert_in_delta 5.85, result.taxes.amount, 0.01
  end

  # ============================================
  # COFINS Calculation Tests
  # ============================================

  test "calculate_cofins returns zero for non-taxable CST" do
    @company.update!(tax_regime: :lucro_presumido)

    params = {
      total_value: 1000.00,
      cofins_cst: "04",
      discount_value: 0
    }

    result = @calculator.calculate_cofins(params)

    assert result.success?
    assert_equal 0, result.taxes.amount
  end

  test "calculate_cofins for Lucro Presumido CST 01" do
    @company.update!(tax_regime: :lucro_presumido)

    params = {
      total_value: 1000.00,
      cofins_cst: "01",
      discount_value: 0,
      cofins_rate: 0
    }

    result = @calculator.calculate_cofins(params)

    assert result.success?
    assert_equal 1000.00, result.taxes.base
    # Cumulative rate = 3.0%
    assert_equal 3.0, result.taxes.rate
    assert_equal 30.00, result.taxes.amount
  end

  test "calculate_cofins for Lucro Real CST 01" do
    @company.update!(tax_regime: :lucro_real)

    params = {
      total_value: 1000.00,
      cofins_cst: "01",
      discount_value: 0,
      cofins_rate: 0
    }

    result = @calculator.calculate_cofins(params)

    assert result.success?
    # Non-cumulative rate = 7.6%
    assert_equal 7.6, result.taxes.rate
    assert_equal 76.00, result.taxes.amount
  end

  # ============================================
  # IPI Calculation Tests
  # ============================================

  test "calculate_ipi returns zero for non-taxable CST" do
    params = {
      total_value: 1000.00,
      ipi_cst: "53", # Nao tributada
      discount_value: 0
    }

    result = @calculator.calculate_ipi(params)

    assert result.success?
    assert_equal 0, result.taxes.amount
  end

  test "calculate_ipi for CST 50" do
    params = {
      total_value: 1000.00,
      ipi_cst: "50", # Saida tributada
      discount_value: 0,
      ipi_rate: 10.0
    }

    result = @calculator.calculate_ipi(params)

    assert result.success?
    assert_equal 1000.00, result.taxes.base
    assert_equal 10.0, result.taxes.rate
    assert_equal 100.00, result.taxes.amount
  end

  test "calculate_ipi determines rate by NCM" do
    params = {
      total_value: 1000.00,
      ipi_cst: "50",
      discount_value: 0,
      ipi_rate: 0,
      ncm_code: "87032100" # Vehicles chapter
    }

    result = @calculator.calculate_ipi(params)

    assert result.success?
    # Vehicles get industrialized rate (10%)
    assert_equal 10.0, result.taxes.rate
    assert_equal 100.00, result.taxes.amount
  end

  test "calculate_ipi essential products rate" do
    params = {
      total_value: 1000.00,
      ipi_cst: "50",
      discount_value: 0,
      ipi_rate: 0,
      ncm_code: "02013000" # Food products
    }

    result = @calculator.calculate_ipi(params)

    assert result.success?
    # Food gets essential rate (0%)
    assert_equal 0.0, result.taxes.rate
    assert_equal 0.00, result.taxes.amount
  end

  # ============================================
  # ISS Calculation Tests
  # ============================================

  test "calculate_iss with default rate" do
    params = {
      total_value: 1000.00,
      discount_value: 0,
      iss_rate: 0
    }

    result = @calculator.calculate_iss(params)

    assert result.success?
    assert_equal 1000.00, result.taxes.base
    # Default rate = 5%
    assert_equal 5.0, result.taxes.rate
    assert_equal 50.00, result.taxes.amount
  end

  test "calculate_iss with custom rate" do
    params = {
      total_value: 1000.00,
      discount_value: 0,
      iss_rate: 3.0
    }

    result = @calculator.calculate_iss(params)

    assert result.success?
    assert_equal 3.0, result.taxes.rate
    assert_equal 30.00, result.taxes.amount
  end

  test "calculate_iss enforces minimum rate" do
    params = {
      total_value: 1000.00,
      discount_value: 0,
      iss_rate: 1.0 # Below minimum
    }

    result = @calculator.calculate_iss(params)

    assert result.success?
    # Enforced minimum = 2%
    assert_equal 2.0, result.taxes.rate
    assert_equal 20.00, result.taxes.amount
  end

  test "calculate_iss enforces maximum rate" do
    params = {
      total_value: 1000.00,
      discount_value: 0,
      iss_rate: 10.0 # Above maximum
    }

    result = @calculator.calculate_iss(params)

    assert result.success?
    # Enforced maximum = 5%
    assert_equal 5.0, result.taxes.rate
    assert_equal 50.00, result.taxes.amount
  end

  test "calculate_iss with withholding flag" do
    params = {
      total_value: 1000.00,
      discount_value: 0,
      iss_rate: 5.0,
      iss_withheld: true
    }

    result = @calculator.calculate_iss(params)

    assert result.success?
    assert result.taxes.additional_info[:withheld]
  end

  # ============================================
  # Calculate All Tests
  # ============================================

  test "calculate_all for product" do
    @company.update!(tax_regime: :lucro_presumido, state: "SP")

    params = {
      total_value: 1000.00,
      discount_value: 0,
      freight_value: 0,
      insurance_value: 0,
      other_expenses: 0,
      is_service: false,
      operation_type: :outgoing,
      icms_cst: "00",
      icms_rate: 18.0,
      pis_cst: "01",
      cofins_cst: "01",
      ipi_cst: "50",
      ipi_rate: 10.0
    }

    result = @calculator.calculate_all(params)

    assert result.success?
    assert result.taxes[:icms].present?
    assert result.taxes[:pis].present?
    assert result.taxes[:cofins].present?
    assert result.taxes[:ipi].present?
    assert_nil result.taxes[:iss]
  end

  test "calculate_all for service" do
    @company.update!(tax_regime: :lucro_presumido)

    params = {
      total_value: 1000.00,
      discount_value: 0,
      is_service: true,
      operation_type: :outgoing,
      pis_cst: "01",
      cofins_cst: "01",
      iss_rate: 5.0
    }

    result = @calculator.calculate_all(params)

    assert result.success?
    assert_nil result.taxes[:icms]
    assert_nil result.taxes[:ipi]
    assert result.taxes[:pis].present?
    assert result.taxes[:cofins].present?
    assert result.taxes[:iss].present?
  end

  # ============================================
  # Interstate ICMS Rate Tests
  # ============================================

  test "interstate_icms_rate same state returns internal rate" do
    rate = @calculator.interstate_icms_rate("SP", "SP")
    assert_equal 18.0, rate
  end

  test "interstate_icms_rate south/southeast to north/northeast" do
    # SP to BA
    rate = @calculator.interstate_icms_rate("SP", "BA")
    assert_equal 7.0, rate
  end

  test "interstate_icms_rate south/southeast to south/southeast" do
    # SP to RJ
    rate = @calculator.interstate_icms_rate("SP", "RJ")
    assert_equal 12.0, rate
  end

  test "interstate_icms_rate north/northeast to any" do
    # BA to SP
    rate = @calculator.interstate_icms_rate("BA", "SP")
    assert_equal 12.0, rate
  end

  # ============================================
  # Internal ICMS Rate Tests
  # ============================================

  test "internal_icms_rate returns correct rate for SP" do
    rate = @calculator.internal_icms_rate("SP")
    assert_equal 18.0, rate
  end

  test "internal_icms_rate returns correct rate for RJ" do
    rate = @calculator.internal_icms_rate("RJ")
    assert_equal 22.0, rate
  end

  test "internal_icms_rate returns default for unknown state" do
    rate = @calculator.internal_icms_rate("XX")
    assert_equal 18.0, rate
  end

  # ============================================
  # CST Suggestion Tests
  # ============================================

  test "suggest_cst_codes for Simples Nacional outgoing" do
    @company.update!(tax_regime: :simples_nacional)

    codes = @calculator.suggest_cst_codes(:outgoing)

    assert_equal "102", codes[:icms_csosn]
    assert_equal "49", codes[:pis_cst]
    assert_equal "49", codes[:cofins_cst]
  end

  test "suggest_cst_codes for Lucro Presumido outgoing" do
    @company.update!(tax_regime: :lucro_presumido)

    codes = @calculator.suggest_cst_codes(:outgoing)

    assert_equal "00", codes[:icms_cst]
    assert_equal "01", codes[:pis_cst]
    assert_equal "01", codes[:cofins_cst]
    assert_equal "50", codes[:ipi_cst]
  end

  test "suggest_cst_codes for Lucro Real incoming" do
    @company.update!(tax_regime: :lucro_real)

    codes = @calculator.suggest_cst_codes(:incoming)

    assert_equal "00", codes[:icms_cst]
    assert_equal "50", codes[:pis_cst]
    assert_equal "50", codes[:cofins_cst]
    assert_equal "00", codes[:ipi_cst]
  end

  # ============================================
  # Total Tax Amount Tests
  # ============================================

  test "total_tax_amount sums all taxes" do
    taxes = {
      icms: Fiscal::TaxCalculator::TaxResult.new(base: 1000, rate: 18, amount: 180),
      pis: Fiscal::TaxCalculator::TaxResult.new(base: 1000, rate: 0.65, amount: 6.50),
      cofins: Fiscal::TaxCalculator::TaxResult.new(base: 1000, rate: 3.0, amount: 30),
      ipi: Fiscal::TaxCalculator::TaxResult.new(base: 1000, rate: 10, amount: 100)
    }

    total = @calculator.total_tax_amount(taxes)

    assert_in_delta 316.50, total, 0.01
  end

  # ============================================
  # Error Handling Tests
  # ============================================

  test "calculate_all handles errors gracefully" do
    params = {
      total_value: nil, # This should cause an error
      is_service: false,
      icms_cst: "00"
    }

    result = @calculator.calculate_all(params)

    # Should return result even with errors
    assert_not_nil result
    assert result.taxes.present? || result.errors.present?
  end

  # ============================================
  # Constants Tests
  # ============================================

  test "ICMS_INTERNAL_RATES contains all Brazilian states" do
    brazilian_states = %w[AC AL AM AP BA CE DF ES GO MA MG MS MT PA PB PE PI PR RJ RN RO RR RS SC SE SP TO]

    brazilian_states.each do |state|
      assert Fiscal::TaxCalculator::ICMS_INTERNAL_RATES.key?(state),
             "Missing ICMS rate for state: #{state}"
    end
  end

  test "PIS_RATES contains cumulative and non_cumulative" do
    assert Fiscal::TaxCalculator::PIS_RATES.key?(:cumulative)
    assert Fiscal::TaxCalculator::PIS_RATES.key?(:non_cumulative)
  end

  test "COFINS_RATES contains cumulative and non_cumulative" do
    assert Fiscal::TaxCalculator::COFINS_RATES.key?(:cumulative)
    assert Fiscal::TaxCalculator::COFINS_RATES.key?(:non_cumulative)
  end
end
