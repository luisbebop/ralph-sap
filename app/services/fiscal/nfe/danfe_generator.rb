# frozen_string_literal: true

require "prawn"
require "prawn/table"

module Fiscal
  module Nfe
    # Generates DANFE (Documento Auxiliar da Nota Fiscal Eletronica) in PDF format
    # following the Brazilian SEFAZ layout specifications
    class DanfeGenerator
      Result = Struct.new(:success?, :pdf, :errors, keyword_init: true)

      # Page dimensions (A4 portrait)
      PAGE_WIDTH = 595.28
      PAGE_HEIGHT = 841.89
      MARGIN = 10
      CONTENT_WIDTH = PAGE_WIDTH - (MARGIN * 2)

      # Colors
      HEADER_COLOR = "E0E0E0"
      BORDER_COLOR = "000000"

      def initialize(fiscal_document)
        @document = fiscal_document
        @company = fiscal_document&.company
        @entity = fiscal_document&.entity
        @errors = []
      end

      def call
        validate!
        return failure_result if @errors.any?

        pdf = generate_pdf
        Result.new(success?: true, pdf: pdf, errors: [])
      rescue StandardError => e
        Result.new(success?: false, pdf: nil, errors: [e.message])
      end

      private

      def validate!
        @errors << "Documento fiscal obrigatorio" unless @document.present?
        @errors << "Empresa obrigatoria" unless @company.present?
        @errors << "Destinatario/Remetente obrigatorio" unless @entity.present?
        @errors << "Documento deve ter ao menos um item" if @document.items.empty?
      end

      def failure_result
        Result.new(success?: false, pdf: nil, errors: @errors)
      end

      def generate_pdf
        Prawn::Document.new(
          page_size: "A4",
          margin: MARGIN,
          info: pdf_metadata
        ) do |pdf|
          @pdf = pdf
          setup_fonts

          draw_header_block
          draw_recipient_block
          draw_transport_block
          draw_items_block
          draw_tax_totals_block
          draw_additional_info_block
        end.render
      end

      def pdf_metadata
        {
          Title: "DANFE - #{@document.full_document_number}",
          Author: @company.display_name,
          Subject: "Documento Auxiliar da Nota Fiscal Eletronica",
          Keywords: "NFe, DANFE, #{@document.nfe_key}",
          Creator: "Sistema SAP-Ralph",
          Producer: "Prawn PDF",
          CreationDate: Time.current
        }
      end

      def setup_fonts
        @pdf.font_families.update(
          "Helvetica" => {
            normal: "Helvetica",
            bold: "Helvetica-Bold"
          }
        )
        @pdf.font "Helvetica"
      end

      # ============================================================
      # HEADER BLOCK (Identification + Emitter + NFe Key + Barcode)
      # ============================================================
      def draw_header_block
        start_y = @pdf.cursor

        # Main header box
        @pdf.stroke_rectangle [0, start_y], CONTENT_WIDTH, 120

        # Left section: DANFE identification (col 1)
        draw_danfe_identification(start_y)

        # Center section: Emitter info (col 2)
        draw_emitter_info(start_y)

        # Right section: NFe info + barcode (col 3)
        draw_nfe_info(start_y)

        @pdf.move_down 5
      end

      def draw_danfe_identification(start_y)
        col_width = 60
        @pdf.stroke_line [col_width, start_y], [col_width, start_y - 120]

        @pdf.bounding_box([2, start_y - 2], width: col_width - 4, height: 116) do
          @pdf.font_size(7) do
            @pdf.text "DANFE", style: :bold, align: :center
            @pdf.move_down 2
            @pdf.text "Documento", size: 5, align: :center
            @pdf.text "Auxiliar da", size: 5, align: :center
            @pdf.text "Nota Fiscal", size: 5, align: :center
            @pdf.text "Eletronica", size: 5, align: :center
            @pdf.move_down 5
            @pdf.text "0 - Entrada", size: 6, align: :center
            @pdf.text "1 - Saida", size: 6, align: :center
            @pdf.move_down 5

            # Operation type box
            op_type = @document.operation_outgoing? ? "1" : "0"
            @pdf.stroke_rectangle [15, @pdf.cursor], 25, 18
            @pdf.draw_text op_type, at: [24, @pdf.cursor - 13], size: 12, style: :bold
          end
        end
      end

      def draw_emitter_info(start_y)
        col_start = 60
        col_width = 300
        @pdf.stroke_line [col_start + col_width, start_y], [col_start + col_width, start_y - 120]

        @pdf.bounding_box([col_start + 3, start_y - 3], width: col_width - 6, height: 114) do
          # Company name
          @pdf.font_size(10) do
            @pdf.text @company.name.to_s.upcase, style: :bold, align: :center
          end

          @pdf.move_down 3

          # Trade name if different
          if @company.trade_name.present? && @company.trade_name != @company.name
            @pdf.font_size(8) { @pdf.text @company.trade_name, align: :center }
          end

          @pdf.move_down 3

          # Address
          @pdf.font_size(7) do
            address = build_address(@company)
            @pdf.text address, align: :center

            @pdf.move_down 2

            # City, State, CEP
            city_state = "#{@company.city} - #{@company.state}    CEP: #{format_zip(@company.zip_code)}"
            @pdf.text city_state, align: :center

            @pdf.move_down 2

            # Phone and CNPJ
            @pdf.text "Fone: #{@company.phone || '-'}    CNPJ: #{@company.formatted_cnpj}", align: :center

            @pdf.move_down 2

            # State and Municipal registration
            ie_im = "IE: #{@company.state_registration || 'ISENTO'}    IM: #{@company.municipal_registration || '-'}"
            @pdf.text ie_im, align: :center
          end
        end
      end

      def draw_nfe_info(start_y)
        col_start = 360
        col_width = CONTENT_WIDTH - col_start

        @pdf.bounding_box([col_start + 3, start_y - 3], width: col_width - 6, height: 114) do
          # NFe Key label
          @pdf.font_size(6) do
            @pdf.text "CHAVE DE ACESSO", style: :bold
          end

          @pdf.move_down 2

          # NFe Key (formatted with spaces every 4 digits)
          @pdf.font_size(7) do
            key = @document.nfe_key || "CHAVE NAO GERADA"
            formatted_key = key.scan(/.{4}/).join(" ")
            @pdf.text formatted_key, align: :center
          end

          @pdf.move_down 3

          # Barcode placeholder (Code128 representation of NFe key)
          draw_barcode_placeholder

          @pdf.move_down 3

          # Protocol info
          @pdf.font_size(6) do
            @pdf.text "PROTOCOLO DE AUTORIZACAO", style: :bold
            protocol = @document.protocol_number || "-"
            auth_date = @document.authorization_date&.strftime("%d/%m/%Y %H:%M:%S") || "-"
            @pdf.text "#{protocol} - #{auth_date}", size: 7
          end

          @pdf.move_down 3

          # Nature of operation
          @pdf.font_size(6) do
            @pdf.text "NATUREZA DA OPERACAO", style: :bold
            @pdf.text @document.nature_of_operation.to_s, size: 7
          end
        end

        # Document number and series below
        @pdf.move_cursor_to start_y - 90
        @pdf.bounding_box([col_start + 3, @pdf.cursor], width: col_width - 6, height: 28) do
          @pdf.stroke_horizontal_line 0, col_width - 6
          @pdf.move_down 3
          @pdf.font_size(9) do
            @pdf.text "N. #{@document.formatted_document_number}", style: :bold, align: :center
            @pdf.text "Serie: #{@document.series}    Folha 1/1", size: 7, align: :center
          end
        end
      end

      def draw_barcode_placeholder
        # Draw a simplified barcode representation
        # In production, you would use a barcode gem like barby
        barcode_width = 190
        barcode_height = 25

        @pdf.stroke_rectangle [5, @pdf.cursor], barcode_width, barcode_height

        if @document.nfe_key.present?
          # Draw simplified bars pattern
          x_offset = 7
          @document.nfe_key.chars.each_with_index do |char, i|
            bar_width = char.to_i.even? ? 2 : 3
            @pdf.fill_rectangle [x_offset + (i * 4), @pdf.cursor - 2], bar_width, barcode_height - 4
          end
        else
          @pdf.draw_text "CODIGO DE BARRAS", at: [50, @pdf.cursor - 15], size: 8
        end
      end

      # ============================================================
      # RECIPIENT/SENDER BLOCK (Destinatario/Remetente)
      # ============================================================
      def draw_recipient_block
        start_y = @pdf.cursor
        block_height = 55

        # Block header
        @pdf.fill_color HEADER_COLOR
        @pdf.fill_rectangle [0, start_y], CONTENT_WIDTH, 10
        @pdf.fill_color "000000"
        @pdf.stroke_rectangle [0, start_y], CONTENT_WIDTH, block_height

        @pdf.draw_text "DESTINATARIO/REMETENTE", at: [3, start_y - 8], size: 7, style: :bold

        # Content area
        content_start = start_y - 12

        # Row 1: Name, CNPJ/CPF, Issue Date
        draw_field_box(0, content_start, 340, 20, "NOME/RAZAO SOCIAL", @entity.name)
        draw_field_box(340, content_start, 140, 20, "CNPJ/CPF", @entity.formatted_document)
        draw_field_box(480, content_start, 95, 20, "DATA EMISSAO", format_date(@document.issue_date))

        # Row 2: Address, Neighborhood, CEP, Issue Time
        row2_y = content_start - 20
        draw_field_box(0, row2_y, 255, 20, "ENDERECO", build_address(@entity))
        draw_field_box(255, row2_y, 130, 20, "BAIRRO", @entity.neighborhood)
        draw_field_box(385, row2_y, 95, 20, "CEP", format_zip(@entity.zip_code))
        draw_field_box(480, row2_y, 95, 20, "HORA SAIDA", format_time(@document.departure_date))

        # Row 3: City, Phone, State, IE
        row3_y = row2_y - 20
        draw_field_box(0, row3_y, 255, 20, "MUNICIPIO", @entity.city)
        draw_field_box(255, row3_y, 130, 20, "FONE/FAX", @entity.phone || @entity.mobile_phone)
        draw_field_box(385, row3_y, 50, 20, "UF", @entity.state)
        draw_field_box(435, row3_y, 140, 20, "INSCRICAO ESTADUAL", @entity.state_registration || "ISENTO")

        @pdf.move_down block_height + 5
      end

      # ============================================================
      # TRANSPORT BLOCK (Fatura/Duplicata + Transportadora)
      # ============================================================
      def draw_transport_block
        start_y = @pdf.cursor
        block_height = 60

        # Block header
        @pdf.fill_color HEADER_COLOR
        @pdf.fill_rectangle [0, start_y], CONTENT_WIDTH, 10
        @pdf.fill_color "000000"
        @pdf.stroke_rectangle [0, start_y], CONTENT_WIDTH, block_height

        @pdf.draw_text "TRANSPORTADOR/VOLUMES TRANSPORTADOS", at: [3, start_y - 8], size: 7, style: :bold

        content_start = start_y - 12

        # Row 1: Freight mode, Transporter name, IE, City/State
        freight_label = FiscalDocument::FREIGHT_MODES[@document.freight_mode] || "Nao informado"
        draw_field_box(0, content_start, 75, 22, "FRETE", freight_label)
        draw_field_box(75, content_start, 230, 22, "NOME/RAZAO SOCIAL", @document.transporter_name)
        draw_field_box(305, content_start, 100, 22, "CNPJ/CPF", @document.transporter_document)
        draw_field_box(405, content_start, 100, 22, "INSCRICAO ESTADUAL", @document.transporter_state_registration)
        draw_field_box(505, content_start, 70, 22, "UF", "")

        # Row 2: Address, City, UF, Vehicle plate
        row2_y = content_start - 22
        draw_field_box(0, row2_y, 230, 22, "ENDERECO", "")
        draw_field_box(230, row2_y, 175, 22, "MUNICIPIO", "")
        draw_field_box(405, row2_y, 30, 22, "UF", @document.vehicle_state)
        draw_field_box(435, row2_y, 70, 22, "PLACA", @document.vehicle_plate)
        draw_field_box(505, row2_y, 70, 22, "RNTC", "")

        # Row 3: Volumes info
        row3_y = row2_y - 22
        draw_field_box(0, row3_y, 95, 22, "QTD. VOLUMES", @document.volume_quantity&.to_s)
        draw_field_box(95, row3_y, 100, 22, "ESPECIE", @document.volume_species)
        draw_field_box(195, row3_y, 100, 22, "MARCA", @document.volume_brand)
        draw_field_box(295, row3_y, 110, 22, "NUMERACAO", @document.volume_numbering)
        draw_field_box(405, row3_y, 85, 22, "PESO BRUTO", format_weight(@document.gross_weight))
        draw_field_box(490, row3_y, 85, 22, "PESO LIQUIDO", format_weight(@document.net_weight))

        @pdf.move_down block_height + 5
      end

      # ============================================================
      # ITEMS BLOCK (Produtos/Servicos)
      # ============================================================
      def draw_items_block
        start_y = @pdf.cursor

        # Block header
        @pdf.fill_color HEADER_COLOR
        @pdf.fill_rectangle [0, start_y], CONTENT_WIDTH, 10
        @pdf.fill_color "000000"
        @pdf.draw_text "DADOS DOS PRODUTOS/SERVICOS", at: [3, start_y - 8], size: 7, style: :bold

        @pdf.move_down 12

        # Items table
        items_data = build_items_table_data

        table_width = CONTENT_WIDTH.floor
        @pdf.table(items_data, width: table_width, cell_style: { size: 5, padding: 1 }) do |t|
          t.row(0).font_style = :bold
          t.row(0).background_color = HEADER_COLOR
          t.row(0).align = :center

          # Column widths - total should match table_width (575)
          t.column(0).width = 35   # Codigo
          t.column(1).width = 130  # Descricao
          t.column(2).width = 40   # NCM
          t.column(3).width = 25   # CST
          t.column(4).width = 30   # CFOP
          t.column(5).width = 20   # UN
          t.column(6).width = 40   # QTD
          t.column(7).width = 45   # V.UNIT
          t.column(8).width = 50   # V.TOTAL
          t.column(9).width = 45   # BC ICMS
          t.column(10).width = 40  # V.ICMS
          t.column(11).width = 25  # %ICMS
          t.column(12).width = 30  # V.IPI
          t.column(13).width = 20  # %IPI

          # Alignment
          t.columns(6..13).align = :right
        end

        @pdf.move_down 5
      end

      def build_items_table_data
        header = [
          "CODIGO", "DESCRICAO", "NCM", "CST", "CFOP", "UN",
          "QTD", "V.UNIT", "V.TOTAL", "BC ICMS", "V.ICMS", "%ICMS", "V.IPI", "%IPI"
        ]

        rows = @document.items.ordered.map do |item|
          [
            item.product_code.to_s.truncate(10),
            item.product_description.to_s.truncate(40),
            item.ncm_code,
            item.icms_cst || item.icms_csosn,
            item.cfop_code,
            item.unit_of_measure,
            format_quantity(item.quantity),
            format_currency_short(item.unit_price),
            format_currency_short(item.total_value),
            format_currency_short(item.icms_base),
            format_currency_short(item.icms_amount),
            format_rate(item.icms_rate),
            format_currency_short(item.ipi_amount),
            format_rate(item.ipi_rate)
          ]
        end

        [header] + rows
      end

      # ============================================================
      # TAX TOTALS BLOCK
      # ============================================================
      def draw_tax_totals_block
        start_y = @pdf.cursor
        block_height = 30

        # Block header
        @pdf.fill_color HEADER_COLOR
        @pdf.fill_rectangle [0, start_y], CONTENT_WIDTH, 10
        @pdf.fill_color "000000"
        @pdf.stroke_rectangle [0, start_y], CONTENT_WIDTH, block_height

        @pdf.draw_text "CALCULO DO IMPOSTO", at: [3, start_y - 8], size: 7, style: :bold

        content_start = start_y - 12

        # Tax totals row
        col_width = CONTENT_WIDTH / 8

        draw_field_box(0, content_start, col_width, 18, "BC ICMS", format_currency_short(@document.icms_base))
        draw_field_box(col_width, content_start, col_width, 18, "V. ICMS", format_currency_short(@document.icms_amount))
        draw_field_box(col_width * 2, content_start, col_width, 18, "BC ICMS ST", format_currency_short(@document.icms_st_base))
        draw_field_box(col_width * 3, content_start, col_width, 18, "V. ICMS ST", format_currency_short(@document.icms_st_amount))
        draw_field_box(col_width * 4, content_start, col_width, 18, "V. IPI", format_currency_short(@document.ipi_amount))
        draw_field_box(col_width * 5, content_start, col_width, 18, "V. FRETE", format_currency_short(@document.freight_amount))
        draw_field_box(col_width * 6, content_start, col_width, 18, "V. SEGURO", format_currency_short(@document.insurance_amount))
        draw_field_box(col_width * 7, content_start, col_width, 18, "V. TOTAL NFE", format_currency_short(@document.total_nfe))

        @pdf.move_down block_height + 5

        # Products/Services total
        @pdf.stroke_rectangle [0, @pdf.cursor], CONTENT_WIDTH, 15
        @pdf.fill_color HEADER_COLOR
        @pdf.fill_rectangle [0, @pdf.cursor], CONTENT_WIDTH / 2, 15
        @pdf.fill_color "000000"

        @pdf.font_size(8) do
          @pdf.draw_text "VALOR TOTAL DOS PRODUTOS", at: [5, @pdf.cursor - 10], style: :bold
          @pdf.draw_text format_currency(@document.total_products), at: [CONTENT_WIDTH / 2 + 5, @pdf.cursor - 10]
        end

        @pdf.move_down 20
      end

      # ============================================================
      # ADDITIONAL INFO BLOCK
      # ============================================================
      def draw_additional_info_block
        start_y = @pdf.cursor
        remaining_height = start_y - MARGIN

        # Ensure minimum height
        block_height = [remaining_height, 80].min

        # Block header
        @pdf.fill_color HEADER_COLOR
        @pdf.fill_rectangle [0, start_y], CONTENT_WIDTH, 10
        @pdf.fill_color "000000"
        @pdf.stroke_rectangle [0, start_y], CONTENT_WIDTH, block_height

        @pdf.draw_text "DADOS ADICIONAIS", at: [3, start_y - 8], size: 7, style: :bold

        # Content
        @pdf.bounding_box([3, start_y - 12], width: CONTENT_WIDTH - 6, height: block_height - 15) do
          @pdf.font_size(6) do
            info_parts = []
            info_parts << @document.additional_info if @document.additional_info.present?
            info_parts << "Informacoes Fiscais: #{@document.fiscal_info}" if @document.fiscal_info.present?

            # Add environment warning if homologation
            if @company.nfe_homologacao?
              info_parts << "EMITIDA EM AMBIENTE DE HOMOLOGACAO - SEM VALOR FISCAL"
            end

            @pdf.text info_parts.join("\n\n")
          end
        end
      end

      # ============================================================
      # HELPER METHODS
      # ============================================================
      def draw_field_box(x, y, width, height, label, value)
        @pdf.stroke_rectangle [x, y], width, height

        @pdf.bounding_box([x + 2, y - 2], width: width - 4, height: height - 4) do
          @pdf.font_size(5) { @pdf.text label, style: :bold }
          @pdf.font_size(7) { @pdf.text value.to_s.truncate(width / 4) }
        end
      end

      def build_address(addressable)
        parts = []
        parts << addressable.street if addressable.street.present?
        parts << addressable.number if addressable.number.present?
        parts << addressable.complement if addressable.complement.present?
        parts.join(", ")
      end

      def format_date(date)
        return "-" unless date.present?
        date.strftime("%d/%m/%Y")
      end

      def format_time(datetime)
        return "-" unless datetime.present?
        datetime.strftime("%H:%M:%S")
      end

      def format_zip(zip)
        return "-" unless zip.present?
        cleaned = zip.to_s.gsub(/\D/, "")
        return zip unless cleaned.length == 8
        "#{cleaned[0..4]}-#{cleaned[5..7]}"
      end

      def format_weight(weight)
        return "-" unless weight.present? && weight > 0
        format("%.3f", weight)
      end

      def format_quantity(qty)
        return "0" unless qty.present?
        format("%.4f", qty).sub(/\.?0+$/, "")
      end

      def format_currency(value)
        return "0,00" unless value.present?
        parts = format("%.2f", value).split(".")
        integer_part = parts[0].reverse.gsub(/(\d{3})(?=\d)/, '\\1.').reverse
        "#{integer_part},#{parts[1]}"
      end

      def format_currency_short(value)
        return "-" unless value.present? && value > 0
        format_currency(value)
      end

      def format_rate(rate)
        return "-" unless rate.present? && rate > 0
        format("%.2f", rate).sub(/\.?0+$/, "")
      end
    end
  end
end
