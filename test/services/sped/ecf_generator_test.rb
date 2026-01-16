# frozen_string_literal: true

require "test_helper"

class Sped::EcfGeneratorTest < ActiveSupport::TestCase
  def setup
    @company = companies(:acme)
    @start_date = Date.new(2024, 1, 1)
    @end_date = Date.new(2024, 12, 31)
  end

  # === Validation Tests ===

  test "returns error when company is nil" do
    result = Sped::EcfGenerator.new(
      company: nil,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert_not result.success?
    assert_includes result.errors, "Empresa nao informada"
  end

  test "returns error when start_date is nil" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: nil,
      end_date: @end_date
    ).call

    assert_not result.success?
    assert_includes result.errors, "Data inicial nao informada"
  end

  test "returns error when end_date is nil" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: nil
    ).call

    assert_not result.success?
    assert_includes result.errors, "Data final nao informada"
  end

  test "returns error when start_date is after end_date" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: Date.new(2024, 12, 31),
      end_date: Date.new(2024, 1, 1)
    ).call

    assert_not result.success?
    assert_includes result.errors, "Data inicial deve ser anterior a data final"
  end

  test "returns error when company has no CNPJ" do
    company_without_cnpj = Company.new(name: "Test", cnpj: "", tax_regime: :lucro_real, state: "SP", city: "Sao Paulo")
    company_without_cnpj.save(validate: false)

    result = Sped::EcfGenerator.new(
      company: company_without_cnpj,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert_not result.success?
    assert_includes result.errors, "Empresa deve ter CNPJ"
  end

  # === Success Tests ===

  test "generates file successfully with valid parameters" do
    result = Sped::EcfGenerator.new(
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
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert_match(/ECF_\d{14}_202401\.txt/, result.filename)
  end

  # === File Format Tests ===

  test "file starts with register 0000" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    first_line = result.content.lines.first
    assert first_line.start_with?("|0000|")
  end

  test "file ends with register 9999" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    last_line = result.content.lines.last.strip
    assert last_line.start_with?("|9999|")
  end

  test "all lines are pipe-delimited" do
    result = Sped::EcfGenerator.new(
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
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("\r\n"), "File should use CRLF line endings"
  end

  # === Block Tests ===

  test "file contains block 0 opening and closing" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|0001|")
    assert result.content.include?("|0990|")
  end

  test "file contains block C opening and closing" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|C001|")
    assert result.content.include?("|C990|")
  end

  test "file contains block K opening and closing" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|K001|")
    assert result.content.include?("|K990|")
  end

  test "file contains block N opening and closing" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|N001|")
    assert result.content.include?("|N990|")
  end

  test "file contains block Y opening and closing" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|Y001|")
    assert result.content.include?("|Y990|")
  end

  test "file contains block 9 opening and closing" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|9001|")
    assert result.content.include?("|9990|")
  end

  # === Register Tests ===

  test "register 0000 contains LECF identifier" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    first_line = result.content.lines.first
    assert first_line.include?("|LECF|")
  end

  test "register 0000 contains company CNPJ" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    first_line = result.content.lines.first
    assert first_line.include?(@company.cnpj.gsub(/\D/, ""))
  end

  test "includes 0010 register with taxation parameters" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|0010|")
  end

  test "includes 0030 register with company data" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|0030|")
  end

  test "includes 0930 signatory register" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date,
      signatory_name: "JOAO ADMINISTRADOR",
      signatory_cpf: "12345678901",
      accountant_name: "MARIA CONTADORA",
      accountant_cpf: "98765432109",
      accountant_crc: "SP-123456"
    ).call

    assert result.success?
    assert result.content.include?("|0930|")
    assert result.content.include?("JOAO ADMINISTRADOR")
    assert result.content.include?("MARIA CONTADORA")
  end

  test "includes K030 period identification" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|K030|")
  end

  test "includes N030 period identification" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|N030|")
  end

  test "includes N620 IRPJ due register" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|N620|")
  end

  test "includes N630 CSLL due register" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|N630|")
  end

  test "includes Y600 company identification" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|Y600|")
  end

  test "includes 9900 register count summary" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|9900|")
  end

  # === Tax Regime Tests ===

  test "lucro real company includes block L" do
    @company.update!(tax_regime: :lucro_real)

    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|L001|")
    assert result.content.include?("|L990|")
  end

  test "lucro real company includes block M" do
    @company.update!(tax_regime: :lucro_real)

    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|M001|")
    assert result.content.include?("|M990|")
  end

  test "lucro presumido company includes block P" do
    @company.update!(tax_regime: :lucro_presumido)

    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|P001|")
    assert result.content.include?("|P990|")
  end

  test "simples nacional company includes block J" do
    @company.update!(tax_regime: :simples_nacional)

    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.content.include?("|J001|")
    assert result.content.include?("|J990|")
  end

  # === Situation Tests ===

  test "handles regular situation" do
    result = Sped::EcfGenerator.new(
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
    result = Sped::EcfGenerator.new(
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
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    # Values should be formatted as X,XX not X.XX
    has_comma_format = result.content.lines.any? { |l|
      l.match?(/\|\d+,\d{2}\|/) || l.include?("|0,00|")
    }
    assert has_comma_format, "Values should use comma as decimal separator"
  end

  # === Result Struct Tests ===

  test "result contains register_count" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    assert result.register_count.is_a?(Integer)
    assert result.register_count > 0
  end

  test "register_count matches actual line count" do
    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    actual_lines = result.content.lines.reject(&:blank?).count
    assert_equal actual_lines, result.register_count
  end

  # === Constants Tests ===

  test "layout version is 0019" do
    assert_equal "0019", Sped::EcfGenerator::LAYOUT_VERSION
  end

  test "taxation forms are defined" do
    assert_equal "1", Sped::EcfGenerator::TAXATION_FORMS[:lucro_real]
    assert_equal "3", Sped::EcfGenerator::TAXATION_FORMS[:lucro_presumido]
    assert_equal "7", Sped::EcfGenerator::TAXATION_FORMS[:simples_nacional]
  end

  test "situation codes are defined" do
    assert_equal "0", Sped::EcfGenerator::SITUATION_SPECIAL[:regular]
    assert_equal "1", Sped::EcfGenerator::SITUATION_SPECIAL[:abertura]
    assert_equal "5", Sped::EcfGenerator::SITUATION_SPECIAL[:encerramento]
  end

  # === Tax Calculation Tests ===

  test "calculates IRPJ with additional tax" do
    # Create company and accounts with revenue for tax calculation
    @company.update!(tax_regime: :lucro_real)

    # Ensure accounts exist
    cash = accounts(:cash)
    cash.update!(company: @company)

    revenue = @company.accounts.create!(
      code: "3.01.01.001",
      name: "Test Revenue",
      account_type: :revenue,
      classification_level: :analytical,
      allows_entries: true
    )

    # Create journal entry with revenue
    entry = @company.journal_entries.create!(
      user: users(:admin),
      entry_date: Date.new(2024, 6, 15),
      description: "Test entry",
      status: :draft
    )

    # 300,000 revenue (above 240,000 limit)
    entry.lines.create!(account: cash, debit_amount: 300_000, credit_amount: 0, line_number: 1)
    entry.lines.create!(account: revenue, debit_amount: 0, credit_amount: 300_000, line_number: 2)
    entry.post!(users(:admin))

    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    # Should include M300 and M350 registers for tax calculation
    assert result.content.include?("|M300|")
    assert result.content.include?("|M350|")
  end

  # === Integration Tests ===

  test "generates valid file with account balances" do
    # Ensure company has accounts
    cash = accounts(:cash)
    cash.update!(company: @company)

    result = Sped::EcfGenerator.new(
      company: @company,
      start_date: @start_date,
      end_date: @end_date
    ).call

    assert result.success?
    # Should include C050 for chart of accounts
    assert result.content.include?("|C050|")
  end
end
