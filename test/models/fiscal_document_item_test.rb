# frozen_string_literal: true

require "test_helper"

class FiscalDocumentItemTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
    @fiscal_document = fiscal_documents(:nfe_draft)
    Current.company = @company
  end

  # Validations

  test "valid fiscal document item" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto Teste",
      cfop_code: "5102",
      quantity: 10,
      unit_price: 100,
      total_value: 1000
    )
    assert item.valid?
  end

  test "requires item_number" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      product_description: "Produto",
      cfop_code: "5102",
      quantity: 1,
      unit_price: 10,
      total_value: 10
    )
    assert_not item.valid?
    assert item.errors[:item_number].any?
  end

  test "item_number must be positive" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 0,
      product_description: "Produto",
      cfop_code: "5102",
      quantity: 1,
      unit_price: 10,
      total_value: 10
    )
    assert_not item.valid?
    assert item.errors[:item_number].any?
  end

  test "item_number must be unique within fiscal_document" do
    existing = fiscal_document_items(:item_draft_1)
    item = FiscalDocumentItem.new(
      fiscal_document: existing.fiscal_document,
      company: @company,
      item_number: existing.item_number, # Same number
      product_description: "Outro Produto",
      cfop_code: "5102",
      quantity: 1,
      unit_price: 10,
      total_value: 10
    )
    assert_not item.valid?
    assert item.errors[:item_number].any?
  end

  test "requires product_description" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      cfop_code: "5102",
      quantity: 1,
      unit_price: 10,
      total_value: 10
    )
    assert_not item.valid?
    assert item.errors[:product_description].any?
  end

  test "requires cfop_code" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto",
      quantity: 1,
      unit_price: 10,
      total_value: 10
    )
    assert_not item.valid?
    assert item.errors[:cfop_code].any?
  end

  test "cfop_code must have 4 digits" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto",
      cfop_code: "51", # Too short
      quantity: 1,
      unit_price: 10,
      total_value: 10
    )
    assert_not item.valid?
    assert_includes item.errors[:cfop_code], "deve ter 4 digitos"
  end

  test "ncm_code must have 8 digits when present" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto",
      cfop_code: "5102",
      ncm_code: "8517", # Too short
      quantity: 1,
      unit_price: 10,
      total_value: 10
    )
    assert_not item.valid?
    assert_includes item.errors[:ncm_code], "deve ter 8 digitos"
  end

  test "quantity must be positive" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto",
      cfop_code: "5102",
      quantity: 0,
      unit_price: 10,
      total_value: 0
    )
    assert_not item.valid?
    assert item.errors[:quantity].any?
  end

  test "validates icms_origin when present" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto",
      cfop_code: "5102",
      quantity: 1,
      unit_price: 10,
      total_value: 10,
      icms_origin: "9" # Invalid
    )
    assert_not item.valid?
    assert item.errors[:icms_origin].any?
  end

  test "validates icms_cst when present" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto",
      cfop_code: "5102",
      quantity: 1,
      unit_price: 10,
      total_value: 10,
      icms_cst: "99" # Invalid
    )
    assert_not item.valid?
    assert item.errors[:icms_cst].any?
  end

  # Constants

  test "ICMS_ORIGINS constant" do
    assert_equal "Nacional", FiscalDocumentItem::ICMS_ORIGINS["0"]
    assert_equal "Estrangeira - Importacao Direta", FiscalDocumentItem::ICMS_ORIGINS["1"]
  end

  test "ICMS_CST constant" do
    assert_equal "Tributada integralmente", FiscalDocumentItem::ICMS_CST["00"]
    assert_equal "Isenta", FiscalDocumentItem::ICMS_CST["40"]
    assert_equal "ICMS cobrado anteriormente por ST", FiscalDocumentItem::ICMS_CST["60"]
  end

  test "ICMS_CSOSN constant" do
    assert_equal "Tributada com permissao de credito", FiscalDocumentItem::ICMS_CSOSN["101"]
    assert_equal "Tributada sem permissao de credito", FiscalDocumentItem::ICMS_CSOSN["102"]
  end

  test "PIS_COFINS_CST constant" do
    assert_equal "Operacao Tributavel (BC = Valor Operacao Aliq Normal)", FiscalDocumentItem::PIS_COFINS_CST["01"]
    assert_equal "Operacao Isenta da Contribuicao", FiscalDocumentItem::PIS_COFINS_CST["07"]
  end

  test "UNITS_OF_MEASURE constant" do
    assert_equal "Unidade", FiscalDocumentItem::UNITS_OF_MEASURE["UN"]
    assert_equal "Quilograma", FiscalDocumentItem::UNITS_OF_MEASURE["KG"]
    assert_equal "Litro", FiscalDocumentItem::UNITS_OF_MEASURE["L"]
  end

  # Labels

  test "icms_origin_label" do
    item = FiscalDocumentItem.new(icms_origin: "0")
    assert_equal "Nacional", item.icms_origin_label

    item.icms_origin = "1"
    assert_equal "Estrangeira - Importacao Direta", item.icms_origin_label
  end

  test "icms_cst_label" do
    item = FiscalDocumentItem.new(icms_cst: "00")
    assert_equal "Tributada integralmente", item.icms_cst_label

    item.icms_cst = "40"
    assert_equal "Isenta", item.icms_cst_label
  end

  test "unit_of_measure_label" do
    item = FiscalDocumentItem.new(unit_of_measure: "UN")
    assert_equal "Unidade", item.unit_of_measure_label

    item.unit_of_measure = "KG"
    assert_equal "Quilograma", item.unit_of_measure_label
  end

  # Helper methods

  test "display_name" do
    item = FiscalDocumentItem.new(item_number: 1, product_description: "Produto Teste")
    assert_equal "1. Produto Teste", item.display_name
  end

  test "short_description" do
    item = FiscalDocumentItem.new(product_description: "A" * 100)
    assert_equal 50, item.short_description.length
  end

  test "formatted_ncm" do
    item = FiscalDocumentItem.new(ncm_code: "85171200")
    assert_equal "8517.12.00", item.formatted_ncm

    item.ncm_code = nil
    assert_equal "-", item.formatted_ncm
  end

  test "total_taxes" do
    item = FiscalDocumentItem.new(
      icms_amount: 90,
      icms_st_amount: 0,
      ipi_amount: 0,
      pis_amount: 8.25,
      cofins_amount: 38,
      iss_amount: 0,
      ii_amount: 0
    )
    assert_equal 136.25.to_d, item.total_taxes
  end

  test "service?" do
    item = FiscalDocumentItem.new(iss_amount: 50)
    assert item.service?

    # Items without ISS and with a product CFOP (1xxx) are not services
    item = FiscalDocumentItem.new(iss_amount: 0, cfop_code: "1102")
    assert_not item.service?
  end

  test "product?" do
    # Items without ISS and with entry CFOP (1xxx) are products
    item = FiscalDocumentItem.new(iss_amount: 0, cfop_code: "1102")
    assert item.product?

    item = FiscalDocumentItem.new(iss_amount: 50)
    assert_not item.product?
  end

  # Calculations

  test "calculate_total_value callback" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto",
      cfop_code: "5102",
      quantity: 5,
      unit_price: 100
    )
    item.valid? # Trigger callback

    assert_equal 500, item.total_value
  end

  test "set_defaults callback" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto",
      cfop_code: "5102",
      quantity: 10,
      unit_price: 50,
      total_value: 500
    )
    item.valid? # Trigger callback

    assert_equal "0", item.icms_origin
    assert_equal "UN", item.unit_of_measure
    assert_equal "UN", item.tax_unit_of_measure
    assert_equal 10, item.tax_quantity
    assert_equal 50, item.tax_unit_price
  end

  test "calculate ICMS for CST 00" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto",
      cfop_code: "5102",
      quantity: 10,
      unit_price: 100,
      total_value: 1000,
      icms_cst: "00",
      icms_rate: 18
    )
    item.save!

    assert_equal 1000, item.icms_base
    assert_equal 180, item.icms_amount
  end

  test "calculate ICMS for CST 20 with reduction" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto",
      cfop_code: "5102",
      quantity: 10,
      unit_price: 100,
      total_value: 1000,
      icms_cst: "20",
      icms_rate: 18,
      icms_reduction: 50 # 50% reduction
    )
    item.save!

    assert_equal 500, item.icms_base # 1000 * 0.5
    assert_equal 90, item.icms_amount # 500 * 0.18
  end

  test "calculate ICMS for CST 40 (exempt)" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto",
      cfop_code: "5102",
      quantity: 10,
      unit_price: 100,
      total_value: 1000,
      icms_cst: "40"
    )
    item.save!

    assert_equal 0, item.icms_base
    assert_equal 0, item.icms_amount
  end

  test "calculate PIS for CST 01" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto",
      cfop_code: "5102",
      quantity: 10,
      unit_price: 100,
      total_value: 1000,
      pis_cst: "01",
      pis_rate: 1.65
    )
    item.save!

    assert_equal 1000, item.pis_base
    assert_equal 16.50.to_d, item.pis_amount
  end

  test "calculate PIS for CST 07 (exempt)" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto",
      cfop_code: "5102",
      quantity: 10,
      unit_price: 100,
      total_value: 1000,
      pis_cst: "07"
    )
    item.save!

    assert_equal 0, item.pis_base
    assert_equal 0, item.pis_amount
  end

  test "calculate COFINS for CST 01" do
    item = FiscalDocumentItem.new(
      fiscal_document: @fiscal_document,
      company: @company,
      item_number: 99,
      product_description: "Produto",
      cfop_code: "5102",
      quantity: 10,
      unit_price: 100,
      total_value: 1000,
      cofins_cst: "01",
      cofins_rate: 7.6
    )
    item.save!

    assert_equal 1000, item.cofins_base
    assert_equal 76, item.cofins_amount
  end

  # Formatted amounts

  test "formatted_unit_price" do
    item = FiscalDocumentItem.new(unit_price: 1234.5678)
    assert_match(/R\$.*1\.234,5678/, item.formatted_unit_price)
  end

  test "formatted_total_value" do
    item = FiscalDocumentItem.new(total_value: 1234.56)
    assert_equal "R$ 1.234,56", item.formatted_total_value
  end

  test "formatted_total_taxes" do
    item = FiscalDocumentItem.new(
      icms_amount: 90,
      pis_amount: 8.25,
      cofins_amount: 38
    )
    assert_match(/R\$.*136,25/, item.formatted_total_taxes)
  end

  # Scopes

  test "scope ordered" do
    items = @fiscal_document.items.ordered
    numbers = items.map(&:item_number)
    assert_equal numbers.sort, numbers
  end
end
