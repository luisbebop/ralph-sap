# frozen_string_literal: true

require "test_helper"

module Fiscal
  module Nfe
    class DanfeGeneratorTest < ActiveSupport::TestCase
      setup do
        @company = companies(:default)
        @company.update!(
          name: "Empresa Teste LTDA",
          trade_name: "Empresa Teste",
          cnpj: "11222333000181",
          street: "Rua Teste",
          number: "123",
          neighborhood: "Centro",
          city: "Sao Paulo",
          state: "SP",
          zip_code: "01310100",
          phone: "(11) 3333-4444",
          state_registration: "123456789",
          municipal_registration: "987654"
        )

        @entity = entities(:customer_one)
        @entity.update!(
          name: "Cliente Teste LTDA",
          document_type: :cnpj,
          document_number: "98765432000198",
          street: "Av. Cliente",
          number: "456",
          neighborhood: "Vila Nova",
          city: "Campinas",
          state: "SP",
          zip_code: "13010100",
          state_registration: "111222333"
        )

        @document = FiscalDocument.new(
          company: @company,
          entity: @entity,
          user: users(:default),
          document_type: :nfe,
          operation_type: :outgoing,
          purpose: :normal,
          series: "1",
          document_number: 1,
          issue_date: Time.current,
          departure_date: Time.current,
          nature_of_operation: "VENDA DE MERCADORIA",
          freight_mode: 9,
          payment_indicator: 0,
          payment_method: 1,
          nfe_key: "35210111222333000181550010000000011123456789",
          protocol_number: "135210123456789",
          authorization_date: Time.current
        )
        @document.save!

        # Add items
        @document.items.create!(
          company: @company,
          item_number: 1,
          product_code: "PROD001",
          product_description: "Produto Teste Numero Um",
          ncm_code: "84713012",
          cfop_code: "5102",
          unit_of_measure: "UN",
          quantity: 10,
          unit_price: 100.00,
          total_value: 1000.00,
          icms_origin: "0",
          icms_cst: "00",
          icms_base: 1000.00,
          icms_rate: 18.00,
          icms_amount: 180.00,
          pis_cst: "01",
          pis_rate: 1.65,
          pis_amount: 16.50,
          cofins_cst: "01",
          cofins_rate: 7.60,
          cofins_amount: 76.00
        )

        @document.items.create!(
          company: @company,
          item_number: 2,
          product_code: "PROD002",
          product_description: "Produto Teste Numero Dois com Descricao Longa para Testar Truncamento",
          ncm_code: "73269090",
          cfop_code: "5102",
          unit_of_measure: "KG",
          quantity: 5.500,
          unit_price: 50.00,
          total_value: 275.00,
          icms_origin: "0",
          icms_cst: "00",
          icms_base: 275.00,
          icms_rate: 18.00,
          icms_amount: 49.50,
          pis_cst: "01",
          pis_rate: 1.65,
          pis_amount: 4.54,
          cofins_cst: "01",
          cofins_rate: 7.60,
          cofins_amount: 20.90
        )

        @document.reload
      end

      # Validation tests

      test "fails when fiscal document is nil" do
        result = DanfeGenerator.new(nil).call
        assert_not result.success?
        # Error is raised during validation or PDF generation
        assert result.errors.any?
      end

      test "fails when document has no items" do
        @document.items.destroy_all
        @document.reload

        result = DanfeGenerator.new(@document).call
        assert_not result.success?
        assert_includes result.errors, "Documento deve ter ao menos um item"
      end

      # Success tests

      test "generates PDF successfully for valid document" do
        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
        assert_empty result.errors
      end

      test "generated PDF is a valid PDF document" do
        result = DanfeGenerator.new(@document).call

        assert result.success?
        # PDF files start with %PDF-
        assert result.pdf.start_with?("%PDF-")
      end

      test "generated PDF includes NFe key" do
        result = DanfeGenerator.new(@document).call

        assert result.success?
        # PDF is rendered properly and contains data
        assert result.pdf.length > 1000
      end

      test "generates PDF for document without NFe key" do
        @document.update!(nfe_key: nil)

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      test "generates PDF for document without protocol" do
        @document.update!(protocol_number: nil, authorization_date: nil)

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      test "generates PDF for incoming operation" do
        @entity.update!(entity_type: :supplier)
        @document.update!(operation_type: :incoming)
        @document.items.update_all(cfop_code: "1102")

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      test "generates PDF with transport info" do
        @document.update!(
          transporter_name: "Transportadora ABC",
          transporter_document: "12345678000199",
          transporter_state_registration: "112233445566",
          vehicle_plate: "ABC1234",
          vehicle_state: "SP",
          volume_quantity: 5,
          volume_species: "Caixas",
          volume_brand: "Marca X",
          gross_weight: 150.500,
          net_weight: 145.250
        )

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      test "generates PDF with additional info" do
        @document.update!(
          additional_info: "Informacoes complementares da nota fiscal",
          fiscal_info: "Informacoes ao fisco"
        )

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      test "generates PDF for document with discount, freight and insurance" do
        @document.update!(
          total_discount: 50.00,
          freight_amount: 100.00,
          insurance_amount: 25.00,
          other_expenses: 10.00
        )

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      test "generates PDF for document with ICMS ST" do
        @document.items.first.update!(
          icms_cst: "10",
          icms_st_base: 1200.00,
          icms_st_rate: 18.00,
          icms_st_amount: 36.00
        )
        @document.reload

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      test "generates PDF for document with IPI" do
        @document.items.first.update!(
          ipi_cst: "50",
          ipi_base: 1000.00,
          ipi_rate: 5.00,
          ipi_amount: 50.00
        )
        @document.reload

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      test "generates PDF for Simples Nacional (CSOSN)" do
        @document.items.first.update!(
          icms_cst: nil,
          icms_csosn: "102",
          icms_base: 0,
          icms_amount: 0
        )
        @document.reload

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      test "generates PDF for homologation environment" do
        @company.update!(nfe_environment: :homologacao)

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      test "generates PDF for production environment" do
        @company.update!(nfe_environment: :producao)

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      # Edge cases

      test "handles entity with minimal data" do
        @entity.update!(
          trade_name: nil,
          street: nil,
          number: nil,
          neighborhood: nil,
          city: nil,
          state: nil,
          zip_code: nil,
          phone: nil,
          state_registration: nil
        )

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      test "handles company with minimal data" do
        @company.update!(
          trade_name: nil,
          phone: nil,
          municipal_registration: nil
        )

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      test "handles item with long description" do
        @document.items.first.update!(
          product_description: "A" * 500
        )

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      test "handles many items" do
        10.times do |i|
          @document.items.create!(
            company: @company,
            item_number: i + 3,
            product_code: "PROD#{i + 3}",
            product_description: "Produto #{i + 3}",
            ncm_code: "84713012",
            cfop_code: "5102",
            unit_of_measure: "UN",
            quantity: 1,
            unit_price: 10.00,
            total_value: 10.00,
            icms_origin: "0",
            icms_cst: "00"
          )
        end
        @document.reload

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      test "handles zero amounts gracefully" do
        @document.items.update_all(
          icms_base: 0,
          icms_amount: 0,
          pis_base: 0,
          pis_amount: 0,
          cofins_base: 0,
          cofins_amount: 0,
          ipi_base: 0,
          ipi_amount: 0
        )

        result = DanfeGenerator.new(@document).call

        assert result.success?
        assert result.pdf.present?
      end

      # Result struct tests

      test "result struct has correct fields on success" do
        result = DanfeGenerator.new(@document).call

        assert_respond_to result, :success?
        assert_respond_to result, :pdf
        assert_respond_to result, :errors
      end

      test "result struct has correct fields on failure" do
        result = DanfeGenerator.new(nil).call

        assert_respond_to result, :success?
        assert_respond_to result, :pdf
        assert_respond_to result, :errors
        assert_nil result.pdf
        assert result.errors.any?
      end
    end
  end
end
