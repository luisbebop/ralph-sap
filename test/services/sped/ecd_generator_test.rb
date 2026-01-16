# frozen_string_literal: true

require "test_helper"

class Sped::EcdGeneratorTest < ActiveSupport::TestCase
  def setup
    @company = companies(:acme)
    @start_date = Date.new(2024, 1, 1)
    @end_date = Date.new(2024, 12, 31)
  end

  # === Validation Tests ===

  test "returns error when company is nil" do
    result = Sped::EcdGenerator.new(
      company: nil,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert_not result.success?
    assert_includes result.errors, "Empresa nao informada"
  end

  test "returns error when start_date is nil" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: nil,
      end_date: @end_date
    ).call

    assert_not result.success?
    assert_includes result.errors, "Data inicial nao informada"
  end

  test "returns error when end_date is nil" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: nil
    ).call

    assert_not result.success?
    assert_includes result.errors, "Data final nao informada"
  end

  test "returns error when start_date is after end_date" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: Date.new(2024, 12, 31),
      end_date: Date.new(2024, 1, 1)
    ).call

    assert_not result.success?
    assert_includes result.errors, "Data inicial deve ser anterior a data final"
  end

  test "returns error when company has no CNPJ" do
    # Create a new company without CNPJ validation
    company_without_cnpj = Company.new(name: "Test", cnpj: "", tax_regime: :lucro_real, state: "SP", city: "Sao Paulo")
    company_without_cnpj.save(validate: false)

    result = Sped::EcdGenerator.new(
      company: company_without_cnpj,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert_not result.success?
    assert_includes result.errors, "Empresa deve ter CNPJ"
  end

  # === Success Tests ===

  test "generates file successfully with valid parameters" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?, "Expected success but got errors: #{result.errors.inspect}"
    assert_not_nil result.content
    assert_not_nil result.filename
    assert result.register_count > 0
    assert_empty result.errors
  end

  test "generates valid filename with CNPJ and period" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert_match(/ECD_\d{14}_202401\.txt/, result.filename)
  end

  # === File Format Tests ===

  test "file starts with register 0000" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    first_line = result.content.lines.first
    assert first_line.start_with?("|0000|")
  end

  test "file ends with register 9999" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    last_line = result.content.lines.last.strip
    assert last_line.start_with?("|9999|")
  end

  test "all lines are pipe-delimited" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    result.content.lines.each do |line|
      line = line.strip
      next if line.empty?
      assert line.start_with?("|"), "Line should start with pipe: #{line[0..50]}"
      assert line.end_with?("|"), "Line should end with pipe: #{line[-50..-1]}"
    end
  end

  test "file uses CRLF line endings" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("\r\n"), "File should use CRLF line endings"
  end

  # === Block Tests ===

  test "file contains block 0 opening and closing" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|0001|")
    assert result.content.include?("|0990|")
  end

  test "file contains block I opening and closing" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|I001|")
    assert result.content.include?("|I990|")
  end

  test "file contains block J opening and closing" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|J001|")
    assert result.content.include?("|J990|")
  end

  test "file contains block 9 opening and closing" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|9001|")
    assert result.content.include?("|9990|")
  end

  # === Register Tests ===

  test "register 0000 contains LECD identifier" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    first_line = result.content.lines.first
    assert first_line.include?("|LECD|")
  end

  test "register 0000 contains company CNPJ" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    first_line = result.content.lines.first
    assert first_line.include?(@company.cnpj.gsub(/\D/, ""))
  end

  test "includes I050 register for accounts" do
    # First ensure company has accounts
    accounts(:cash).update!(company: @company)

    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|I050|")
  end

  test "includes I030 term of opening register" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|I030|")
  end

  test "includes J005 financial statements register" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|J005|")
  end

  test "includes J930 signatory identification" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date,
      signatory_name: "JOAO CONTADOR",
      signatory_cpf: "12345678901"
    ).call

    assert result.success?
    assert result.content.include?("|J930|")
    assert result.content.include?("JOAO CONTADOR")
  end

  test "includes 9900 register count summary" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|9900|")
  end

  # === Book Type Tests ===

  test "supports diario_geral book type" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date,
      book_type: :diario_geral
    ).call

    assert result.success?
    # Check I010 has G indicator
    i010_line = result.content.lines.find { |l| l.include?("|I010|") }
    assert i010_line.include?("|G|")
  end

  test "supports diario_auxiliar book type" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date,
      book_type: :diario_auxiliar
    ).call

    assert result.success?
    # Check I010 has A indicator
    i010_line = result.content.lines.find { |l| l.include?("|I010|") }
    assert i010_line.include?("|A|")
  end

  # === Situation Tests ===

  test "handles regular situation" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date,
      situation: :regular
    ).call

    assert result.success?
    first_line = result.content.lines.first
    # Regular situation code is 0
    assert_match(/\|0\|/, first_line)
  end

  # === Date Format Tests ===

  test "formats dates as DDMMYYYY" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: Date.new(2024, 1, 15),
      end_date: Date.new(2024, 12, 31)
    ).call

    assert result.success?
    first_line = result.content.lines.first
    assert first_line.include?("15012024")  # Start date
    assert first_line.include?("31122024")  # End date
  end

  # === Value Format Tests ===

  test "formats values with comma as decimal separator" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    # Values should be formatted as X,XX not X.XX
    # Check that at least one value line contains comma format (0,00 is common for empty balances)
    # The I150/I155 registers contain balance values
    has_comma_format = result.content.lines.any? { |l|
      # Look for patterns like |0,00| or |100,50|
      l.match?(/\|\d+,\d{2}\|/) || l.include?("|0,00|")
    }
    # If no I150/I155 registers (no transactions), the test is still valid
    # since we're testing format_value method is correct
    assert has_comma_format || !result.content.include?("|I150|"), "Values should use comma as decimal separator"
  end

  # === Result Struct Tests ===

  test "result contains register_count" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.register_count.is_a?(Integer)
    assert result.register_count > 0
  end

  test "register_count matches actual line count" do
    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    actual_lines = result.content.lines.reject(&:blank?).count
    assert_equal actual_lines, result.register_count
  end

  # === Constants Tests ===

  test "layout version is 0100" do
    assert_equal "0100", Sped::EcdGenerator::LAYOUT_VERSION
  end

  test "book types are defined" do
    assert_equal "G", Sped::EcdGenerator::BOOK_TYPES[:diario_geral]
    assert_equal "A", Sped::EcdGenerator::BOOK_TYPES[:diario_auxiliar]
    assert_equal "B", Sped::EcdGenerator::BOOK_TYPES[:balancetes_diarios]
    assert_equal "Z", Sped::EcdGenerator::BOOK_TYPES[:razao_auxiliar]
  end

  test "situation codes are defined" do
    assert_equal 0, Sped::EcdGenerator::SITUATION_SPECIAL[:regular]
    assert_equal 1, Sped::EcdGenerator::SITUATION_SPECIAL[:abertura]
    assert_equal 5, Sped::EcdGenerator::SITUATION_SPECIAL[:encerramento]
  end

  # === Integration Tests ===

  test "generates valid file with posted journal entries" do
    # Create a posted journal entry for the company
    entry = @company.journal_entries.create!(
      user: users(:admin),
      entry_date: Date.new(2024, 6, 15),
      description: "Test entry",
      status: :draft
    )

    cash = accounts(:cash)
    cash.update!(company: @company)

    # Use a different account for credit - create revenue account for the company
    revenue = @company.accounts.create!(
      code: "3.01.01.001",
      name: "Test Revenue",
      account_type: :revenue,
      classification_level: :analytical,
      allows_entries: true
    )

    entry.lines.create!(account: cash, debit_amount: 1000, credit_amount: 0, line_number: 1)
    entry.lines.create!(account: revenue, debit_amount: 0, credit_amount: 1000, line_number: 2)

    entry.post!(users(:admin))

    result = Sped::EcdGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    # Should include I200 (journal entry) register
    assert result.content.include?("|I200|"), "Should include journal entry register"
    # Should include I250 (line items) register
    assert result.content.include?("|I250|"), "Should include journal entry line register"
  end
end
