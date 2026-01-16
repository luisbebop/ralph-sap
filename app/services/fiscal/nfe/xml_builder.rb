# frozen_string_literal: true

module Fiscal
  module Nfe
    # NfeXmlBuilder service
    # Generates NFe XML according to Brazilian layout 4.0 (NT 2019.001)
    # Reference: http://www.nfe.fazenda.gov.br/portal/principal.aspx
    #
    # Usage:
    #   result = Fiscal::Nfe::XmlBuilder.new(fiscal_document).call
    #   if result.success?
    #     xml = result.xml
    #   else
    #     errors = result.errors
    #   end
    #
    class XmlBuilder
      # NFe XML namespace
      NFE_NAMESPACE = "http://www.portalfiscal.inf.br/nfe"
      NFE_VERSION = "4.00"

      Result = Struct.new(:success?, :xml, :errors, keyword_init: true)

      def initialize(fiscal_document)
        @document = fiscal_document
        @company = fiscal_document.company
        @entity = fiscal_document.entity
        @errors = []
      end

      def call
        validate_document
        return failure_result if @errors.any?

        xml = build_nfe_xml
        @document.update(xml_content: xml)

        Result.new(success?: true, xml: xml, errors: [])
      rescue StandardError => e
        Result.new(success?: false, xml: nil, errors: [ "Erro ao gerar XML: #{e.message}" ])
      end

      private

      def validate_document
        @errors << "Documento deve ter pelo menos um item" if @document.items.empty?
        @errors << "Empresa deve ter CNPJ" if @company.cnpj.blank?
        @errors << "Empresa deve ter endereco completo" unless company_has_address?
        @errors << "Cliente/Fornecedor deve ter documento (CPF/CNPJ)" if @entity.document_number.blank?
        @errors << "Natureza da operacao e obrigatoria" if @document.nature_of_operation.blank?

        @document.items.each_with_index do |item, index|
          @errors << "Item #{index + 1}: CFOP e obrigatorio" if item.cfop_code.blank?
          @errors << "Item #{index + 1}: NCM e obrigatorio" if item.ncm_code.blank? && @document.nfe?
          @errors << "Item #{index + 1}: Quantidade deve ser maior que zero" if item.quantity.to_d <= 0
        end
      end

      def company_has_address?
        @company.street.present? && @company.city.present? && @company.state.present?
      end

      def failure_result
        Result.new(success?: false, xml: nil, errors: @errors)
      end

      def build_nfe_xml
        builder = Nokogiri::XML::Builder.new(encoding: "UTF-8") do |xml|
          xml.NFe(xmlns: NFE_NAMESPACE) do
            xml.infNFe(versao: NFE_VERSION, Id: "NFe#{@document.nfe_key || generate_temp_key}") do
              build_ide(xml)
              build_emit(xml)
              build_dest(xml)
              build_items(xml)
              build_total(xml)
              build_transp(xml)
              build_cobr(xml) if @document.payment_indicator == 1  # Pagamento a prazo
              build_pag(xml)
              build_infAdic(xml)
            end
          end
        end

        builder.to_xml
      end

      # identificacao da NF-e (ide)
      def build_ide(xml)
        xml.ide do
          xml.cUF state_code(@company.state)           # Codigo da UF do emitente
          xml.cNF random_code                          # Codigo numerico aleatorio
          xml.natOp @document.nature_of_operation      # Natureza da operacao
          xml.mod document_model                       # Modelo do documento (55=NFe, 65=NFCe)
          xml.serie @document.series                   # Serie do documento
          xml.nNF @document.document_number || "0"     # Numero da NF
          xml.dhEmi format_datetime(@document.issue_date) # Data/hora de emissao
          xml.dhSaiEnt format_datetime(@document.departure_date) if @document.departure_date.present?
          xml.tpNF @document.operation_outgoing? ? "1" : "0" # Tipo: 0=Entrada, 1=Saida
          xml.idDest destination_identifier           # Local de destino: 1=Interna, 2=Interestadual, 3=Exterior
          xml.cMunFG ibge_code(@company.city, @company.state) # Codigo municipio fato gerador
          xml.tpImp "1"                                # Formato impressao DANFE (1=Retrato)
          xml.tpEmis "1"                               # Tipo emissao (1=Normal)
          xml.cDV check_digit_from_key                 # Digito verificador da chave
          xml.tpAmb "2"                                # Ambiente: 1=Producao, 2=Homologacao
          xml.finNFe (@document.purpose.to_i + 1).to_s # Finalidade: 1=Normal, 2=Complementar, 3=Ajuste, 4=Devolucao
          xml.indFinal consumer_indicator             # Indica consumidor final: 0=Normal, 1=Consumidor final
          xml.indPres presence_indicator              # Indicador de presenca: 0=NA, 1=Presencial, etc.
          xml.procEmi "0"                              # Processo de emissao: 0=Aplicativo contribuinte
          xml.verProc "Ralph-SAP 1.0"                  # Versao do aplicativo
        end
      end

      # Emitente (emit)
      def build_emit(xml)
        xml.emit do
          xml.CNPJ clean_document(@company.cnpj)
          xml.xNome truncate_text(@company.name, 60)
          xml.xFant truncate_text(@company.trade_name, 60) if @company.trade_name.present?

          xml.enderEmit do
            xml.xLgr truncate_text(@company.street, 60)
            xml.nro @company.number.presence || "S/N"
            xml.xCpl truncate_text(@company.complement, 60) if @company.complement.present?
            xml.xBairro truncate_text(@company.neighborhood, 60)
            xml.cMun ibge_code(@company.city, @company.state)
            xml.xMun truncate_text(@company.city, 60)
            xml.UF @company.state
            xml.CEP clean_document(@company.zip_code)
            xml.cPais "1058"              # Codigo do Brasil
            xml.xPais "Brasil"
            xml.fone clean_document(@company.phone) if @company.phone.present?
          end

          xml.IE clean_document(@company.state_registration) if @company.state_registration.present?
          xml.IM @company.municipal_registration if @company.municipal_registration.present?
          xml.CNAE @company.cnae if @company.cnae.present?
          xml.CRT tax_regime_code         # Codigo de Regime Tributario
        end
      end

      # Destinatario (dest)
      def build_dest(xml)
        xml.dest do
          if @entity.cpf?
            xml.CPF clean_document(@entity.document_number)
          else
            xml.CNPJ clean_document(@entity.document_number)
          end

          xml.xNome truncate_text(@entity.name, 60)

          if entity_has_address?
            xml.enderDest do
              xml.xLgr truncate_text(@entity.street, 60)
              xml.nro @entity.number.presence || "S/N"
              xml.xCpl truncate_text(@entity.complement, 60) if @entity.complement.present?
              xml.xBairro truncate_text(@entity.neighborhood, 60)
              xml.cMun ibge_code(@entity.city, @entity.state)
              xml.xMun truncate_text(@entity.city, 60)
              xml.UF @entity.state
              xml.CEP clean_document(@entity.zip_code) if @entity.zip_code.present?
              xml.cPais "1058"
              xml.xPais "Brasil"
              xml.fone clean_document(@entity.phone) if @entity.phone.present?
            end
          end

          xml.indIEDest ie_indicator       # Indicador da IE do destinatario
          xml.IE clean_document(@entity.state_registration) if @entity.state_registration.present? && @entity.icms_contributor == 1
          xml.email @entity.email if @entity.email.present?
        end
      end

      # Itens (det)
      def build_items(xml)
        @document.items.each do |item|
          xml.det(nItem: item.item_number) do
            build_prod(xml, item)
            build_imposto(xml, item)
            xml.infAdProd item.additional_info if item.additional_info.present?
          end
        end
      end

      # Produto (prod)
      def build_prod(xml, item)
        xml.prod do
          xml.cProd item.product_code || item.item_number.to_s
          xml.cEAN item.ean_code.presence || "SEM GTIN"
          xml.xProd truncate_text(item.product_description, 120)
          xml.NCM item.ncm_code if item.ncm_code.present?
          xml.CEST item.cest_code if item.cest_code.present?
          xml.CFOP item.cfop_code
          xml.uCom item.unit_of_measure || "UN"
          xml.qCom format_quantity(item.quantity)
          xml.vUnCom format_unit_value(item.unit_price)
          xml.vProd format_value(item.total_value)
          xml.cEANTrib item.ean_tax_code.presence || "SEM GTIN"
          xml.uTrib item.tax_unit_of_measure || item.unit_of_measure || "UN"
          xml.qTrib format_quantity(item.tax_quantity || item.quantity)
          xml.vUnTrib format_unit_value(item.tax_unit_price || item.unit_price)
          xml.vDesc format_value(item.discount_value) if item.discount_value.to_d > 0
          xml.vFrete format_value(item.freight_value) if item.freight_value.to_d > 0
          xml.vSeg format_value(item.insurance_value) if item.insurance_value.to_d > 0
          xml.vOutro format_value(item.other_expenses) if item.other_expenses.to_d > 0
          xml.indTot "1"                   # Indica se compoe o total da NFe (1=Sim)

          # Order reference if available
          if item.order_number.present?
            xml.xPed item.order_number
            xml.nItemPed item.order_item_number.to_s if item.order_item_number.present?
          end
        end
      end

      # Impostos do item (imposto)
      def build_imposto(xml, item)
        xml.imposto do
          xml.vTotTrib format_value(item.total_taxes) if item.total_taxes > 0

          build_icms(xml, item)
          build_ipi(xml, item) if @document.nfe? && item.ipi_cst.present?
          build_pis(xml, item)
          build_cofins(xml, item)
        end
      end

      # ICMS
      def build_icms(xml, item)
        xml.ICMS do
          cst = item.icms_cst || item.icms_csosn

          case cst
          when "00"
            xml.ICMS00 do
              xml.orig item.icms_origin || "0"
              xml.CST cst
              xml.modBC item.icms_modality || "3"
              xml.vBC format_value(item.icms_base)
              xml.pICMS format_rate(item.icms_rate)
              xml.vICMS format_value(item.icms_amount)
            end
          when "10"
            xml.ICMS10 do
              xml.orig item.icms_origin || "0"
              xml.CST cst
              xml.modBC item.icms_modality || "3"
              xml.vBC format_value(item.icms_base)
              xml.pICMS format_rate(item.icms_rate)
              xml.vICMS format_value(item.icms_amount)
              xml.modBCST item.icms_st_modality || "4"
              xml.pMVAST format_rate(item.icms_st_mva) if item.icms_st_mva.to_d > 0
              xml.pRedBCST format_rate(item.icms_st_reduction) if item.icms_st_reduction.to_d > 0
              xml.vBCST format_value(item.icms_st_base)
              xml.pICMSST format_rate(item.icms_st_rate)
              xml.vICMSST format_value(item.icms_st_amount)
            end
          when "20"
            xml.ICMS20 do
              xml.orig item.icms_origin || "0"
              xml.CST cst
              xml.modBC item.icms_modality || "3"
              xml.pRedBC format_rate(item.icms_reduction)
              xml.vBC format_value(item.icms_base)
              xml.pICMS format_rate(item.icms_rate)
              xml.vICMS format_value(item.icms_amount)
            end
          when "40", "41", "50"
            xml.ICMS40 do
              xml.orig item.icms_origin || "0"
              xml.CST cst
            end
          when "51"
            xml.ICMS51 do
              xml.orig item.icms_origin || "0"
              xml.CST cst
              xml.modBC item.icms_modality || "3" if item.icms_base.to_d > 0
              xml.pRedBC format_rate(item.icms_reduction) if item.icms_reduction.to_d > 0
              xml.vBC format_value(item.icms_base) if item.icms_base.to_d > 0
              xml.pICMS format_rate(item.icms_rate) if item.icms_rate.to_d > 0
              xml.vICMS format_value(item.icms_amount) if item.icms_amount.to_d > 0
            end
          when "60"
            xml.ICMS60 do
              xml.orig item.icms_origin || "0"
              xml.CST cst
              xml.vBCSTRet format_value(item.icms_st_base) if item.icms_st_base.to_d > 0
              xml.vICMSSTRet format_value(item.icms_st_amount) if item.icms_st_amount.to_d > 0
            end
          when "90"
            xml.ICMS90 do
              xml.orig item.icms_origin || "0"
              xml.CST cst
              xml.modBC item.icms_modality || "3" if item.icms_base.to_d > 0
              xml.vBC format_value(item.icms_base) if item.icms_base.to_d > 0
              xml.pICMS format_rate(item.icms_rate) if item.icms_rate.to_d > 0
              xml.vICMS format_value(item.icms_amount) if item.icms_amount.to_d > 0
            end
          when "101"
            xml.ICMSSN101 do
              xml.orig item.icms_origin || "0"
              xml.CSOSN cst
              xml.pCredSN format_rate(item.icms_rate)
              xml.vCredICMSSN format_value(item.icms_amount)
            end
          when "102", "103", "300", "400"
            xml.ICMSSN102 do
              xml.orig item.icms_origin || "0"
              xml.CSOSN cst
            end
          when "201"
            xml.ICMSSN201 do
              xml.orig item.icms_origin || "0"
              xml.CSOSN cst
              xml.modBCST item.icms_st_modality || "4"
              xml.pMVAST format_rate(item.icms_st_mva) if item.icms_st_mva.to_d > 0
              xml.pRedBCST format_rate(item.icms_st_reduction) if item.icms_st_reduction.to_d > 0
              xml.vBCST format_value(item.icms_st_base)
              xml.pICMSST format_rate(item.icms_st_rate)
              xml.vICMSST format_value(item.icms_st_amount)
              xml.pCredSN format_rate(item.icms_rate)
              xml.vCredICMSSN format_value(item.icms_amount)
            end
          when "202", "203"
            xml.ICMSSN202 do
              xml.orig item.icms_origin || "0"
              xml.CSOSN cst
              xml.modBCST item.icms_st_modality || "4"
              xml.pMVAST format_rate(item.icms_st_mva) if item.icms_st_mva.to_d > 0
              xml.pRedBCST format_rate(item.icms_st_reduction) if item.icms_st_reduction.to_d > 0
              xml.vBCST format_value(item.icms_st_base)
              xml.pICMSST format_rate(item.icms_st_rate)
              xml.vICMSST format_value(item.icms_st_amount)
            end
          when "500"
            xml.ICMSSN500 do
              xml.orig item.icms_origin || "0"
              xml.CSOSN cst
              xml.vBCSTRet format_value(item.icms_st_base) if item.icms_st_base.to_d > 0
              xml.vICMSSTRet format_value(item.icms_st_amount) if item.icms_st_amount.to_d > 0
            end
          when "900"
            xml.ICMSSN900 do
              xml.orig item.icms_origin || "0"
              xml.CSOSN cst
              xml.modBC item.icms_modality || "3" if item.icms_base.to_d > 0
              xml.vBC format_value(item.icms_base) if item.icms_base.to_d > 0
              xml.pICMS format_rate(item.icms_rate) if item.icms_rate.to_d > 0
              xml.vICMS format_value(item.icms_amount) if item.icms_amount.to_d > 0
            end
          else
            # Default to ICMS40 (exempt)
            xml.ICMS40 do
              xml.orig item.icms_origin || "0"
              xml.CST "40"
            end
          end
        end
      end

      # IPI
      def build_ipi(xml, item)
        xml.IPI do
          xml.cEnq item.ipi_legal_framework || "999"

          case item.ipi_cst
          when "00", "49", "50", "99"
            xml.IPITrib do
              xml.CST item.ipi_cst
              xml.vBC format_value(item.ipi_base)
              xml.pIPI format_rate(item.ipi_rate)
              xml.vIPI format_value(item.ipi_amount)
            end
          else
            xml.IPINT do
              xml.CST item.ipi_cst
            end
          end
        end
      end

      # PIS
      def build_pis(xml, item)
        xml.PIS do
          case item.pis_cst
          when "01", "02"
            xml.PISAliq do
              xml.CST item.pis_cst
              xml.vBC format_value(item.pis_base)
              xml.pPIS format_rate(item.pis_rate, 4)
              xml.vPIS format_value(item.pis_amount)
            end
          when "03"
            xml.PISQtde do
              xml.CST item.pis_cst
              xml.qBCProd format_quantity(item.pis_quantity)
              xml.vAliqProd format_unit_value(item.pis_unit_value)
              xml.vPIS format_value(item.pis_amount)
            end
          when "04", "05", "06", "07", "08", "09"
            xml.PISNT do
              xml.CST item.pis_cst
            end
          else
            xml.PISOutr do
              xml.CST item.pis_cst || "99"
              xml.vBC format_value(item.pis_base)
              xml.pPIS format_rate(item.pis_rate, 4)
              xml.vPIS format_value(item.pis_amount)
            end
          end
        end
      end

      # COFINS
      def build_cofins(xml, item)
        xml.COFINS do
          case item.cofins_cst
          when "01", "02"
            xml.COFINSAliq do
              xml.CST item.cofins_cst
              xml.vBC format_value(item.cofins_base)
              xml.pCOFINS format_rate(item.cofins_rate, 4)
              xml.vCOFINS format_value(item.cofins_amount)
            end
          when "03"
            xml.COFINSQtde do
              xml.CST item.cofins_cst
              xml.qBCProd format_quantity(item.cofins_quantity)
              xml.vAliqProd format_unit_value(item.cofins_unit_value)
              xml.vCOFINS format_value(item.cofins_amount)
            end
          when "04", "05", "06", "07", "08", "09"
            xml.COFINSNT do
              xml.CST item.cofins_cst
            end
          else
            xml.COFINSOutr do
              xml.CST item.cofins_cst || "99"
              xml.vBC format_value(item.cofins_base)
              xml.pCOFINS format_rate(item.cofins_rate, 4)
              xml.vCOFINS format_value(item.cofins_amount)
            end
          end
        end
      end

      # Totais (total)
      def build_total(xml)
        xml.total do
          xml.ICMSTot do
            xml.vBC format_value(@document.icms_base)
            xml.vICMS format_value(@document.icms_amount)
            xml.vICMSDeson "0.00"
            xml.vFCPUFDest "0.00"
            xml.vICMSUFDest "0.00"
            xml.vICMSUFRemet "0.00"
            xml.vFCP "0.00"
            xml.vBCST format_value(@document.icms_st_base)
            xml.vST format_value(@document.icms_st_amount)
            xml.vFCPST "0.00"
            xml.vFCPSTRet "0.00"
            xml.vProd format_value(@document.total_products + @document.total_services)
            xml.vFrete format_value(@document.freight_amount)
            xml.vSeg format_value(@document.insurance_amount)
            xml.vDesc format_value(@document.total_discount)
            xml.vII format_value(@document.ii_amount)
            xml.vIPI format_value(@document.ipi_amount)
            xml.vIPIDevol "0.00"
            xml.vPIS format_value(@document.pis_amount)
            xml.vCOFINS format_value(@document.cofins_amount)
            xml.vOutro format_value(@document.other_expenses)
            xml.vNF format_value(@document.total_nfe)
            xml.vTotTrib format_value(@document.total_taxes) if @document.total_taxes > 0
          end
        end
      end

      # Transporte (transp)
      def build_transp(xml)
        xml.transp do
          xml.modFrete @document.freight_mode.to_s

          if @document.transporter_name.present?
            xml.transporta do
              if @document.transporter_document.present?
                if @document.transporter_document.gsub(/\D/, "").length == 14
                  xml.CNPJ clean_document(@document.transporter_document)
                else
                  xml.CPF clean_document(@document.transporter_document)
                end
              end
              xml.xNome truncate_text(@document.transporter_name, 60)
              xml.IE @document.transporter_state_registration if @document.transporter_state_registration.present?
            end
          end

          if @document.vehicle_plate.present?
            xml.veicTransp do
              xml.placa @document.vehicle_plate.gsub(/\W/, "").upcase
              xml.UF @document.vehicle_state || @company.state
            end
          end

          if @document.volume_quantity.to_i > 0
            xml.vol do
              xml.qVol @document.volume_quantity
              xml.esp truncate_text(@document.volume_species, 60) if @document.volume_species.present?
              xml.marca truncate_text(@document.volume_brand, 60) if @document.volume_brand.present?
              xml.nVol truncate_text(@document.volume_numbering, 60) if @document.volume_numbering.present?
              xml.pesoL format_weight(@document.net_weight) if @document.net_weight.to_d > 0
              xml.pesoB format_weight(@document.gross_weight) if @document.gross_weight.to_d > 0
            end
          end
        end
      end

      # Cobranca (cobr) - para pagamento a prazo
      def build_cobr(xml)
        xml.cobr do
          xml.fat do
            xml.nFat @document.document_number.to_s
            xml.vOrig format_value(@document.total_products + @document.total_services)
            xml.vDesc format_value(@document.total_discount)
            xml.vLiq format_value(@document.total_nfe)
          end

          # If there's a linked receivable with installments, use them
          if @document.receivable.present? && @document.receivable.installments.any?
            @document.receivable.installments.each do |installment|
              xml.dup do
                xml.nDup "#{@document.document_number}/#{installment.installment_number}"
                xml.dVenc installment.due_date.strftime("%Y-%m-%d")
                xml.vDup format_value(installment.net_amount)
              end
            end
          else
            # Single installment for the full value
            xml.dup do
              xml.nDup @document.document_number.to_s
              xml.dVenc (@document.issue_date + 30.days).strftime("%Y-%m-%d")
              xml.vDup format_value(@document.total_nfe)
            end
          end
        end
      end

      # Pagamento (pag)
      def build_pag(xml)
        xml.pag do
          xml.detPag do
            xml.indPag @document.payment_indicator.to_s
            xml.tPag payment_code(@document.payment_method).rjust(2, "0")
            xml.vPag format_value(@document.total_nfe)
          end
        end
      end

      # Informacoes adicionais (infAdic)
      def build_infAdic(xml)
        return unless @document.additional_info.present? || @document.fiscal_info.present?

        xml.infAdic do
          xml.infAdFisco truncate_text(@document.fiscal_info, 2000) if @document.fiscal_info.present?
          xml.infCpl truncate_text(@document.additional_info, 5000) if @document.additional_info.present?
        end
      end

      # Helper methods

      def state_code(state)
        codes = {
          "AC" => "12", "AL" => "27", "AM" => "13", "AP" => "16",
          "BA" => "29", "CE" => "23", "DF" => "53", "ES" => "32",
          "GO" => "52", "MA" => "21", "MG" => "31", "MS" => "50",
          "MT" => "51", "PA" => "15", "PB" => "25", "PE" => "26",
          "PI" => "22", "PR" => "41", "RJ" => "33", "RN" => "24",
          "RO" => "11", "RR" => "14", "RS" => "43", "SC" => "42",
          "SE" => "28", "SP" => "35", "TO" => "17"
        }
        codes[state] || "35"
      end

      def ibge_code(city, state)
        # In production, this should lookup the actual IBGE code from a table
        # For now, use state code + generic city code
        "#{state_code(state)}00000"
      end

      def document_model
        case @document.document_type
        when "nfe" then "55"
        when "nfce" then "65"
        else "55"
        end
      end

      def tax_regime_code
        case @company.tax_regime
        when "simples_nacional" then "1"
        when "lucro_presumido" then "3"
        when "lucro_real" then "3"
        else "3"
        end
      end

      def destination_identifier
        return "3" if @entity.country.present? && @entity.country != "BR"
        return "1" if @company.state == @entity.state
        "2" # Interestadual
      end

      def consumer_indicator
        @entity.cpf? ? "1" : "0"
      end

      def presence_indicator
        @document.nfce? ? "1" : "0"
      end

      def ie_indicator
        case @entity.icms_contributor
        when 1 then "1"  # Contribuinte ICMS
        when 2 then "2"  # Contribuinte isento
        else "9"         # Nao Contribuinte
        end
      end

      def payment_code(method)
        method.to_s.rjust(2, "0")
      end

      def random_code
        SecureRandom.random_number(99999999).to_s.rjust(8, "0")
      end

      def generate_temp_key
        @document.generate_nfe_key || ("0" * 44)
      end

      def check_digit_from_key
        key = @document.nfe_key || generate_temp_key
        key[-1]
      end

      def entity_has_address?
        @entity.street.present? && @entity.city.present? && @entity.state.present?
      end

      def clean_document(value)
        value.to_s.gsub(/\D/, "")
      end

      def truncate_text(text, length)
        text.to_s.truncate(length, omission: "")
      end

      def format_value(value)
        format("%.2f", value.to_d)
      end

      def format_rate(value, precision = 2)
        format("%.#{precision}f", value.to_d)
      end

      def format_quantity(value)
        format("%.4f", value.to_d)
      end

      def format_unit_value(value)
        format("%.10f", value.to_d)
      end

      def format_weight(value)
        format("%.3f", value.to_d)
      end

      def format_datetime(datetime)
        return nil if datetime.nil?
        datetime.strftime("%Y-%m-%dT%H:%M:%S-03:00")
      end
    end
  end
end
