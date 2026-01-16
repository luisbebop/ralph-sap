# frozen_string_literal: true

module Fiscal
  class FiscalDocumentsController < ApplicationController
    before_action :authenticate_user!
    before_action :require_company!
    before_action :set_fiscal_document, only: %i[show edit update destroy validate_document generate_xml sign_xml download_xml download_danfe send_to_sefaz query_sefaz cancel_nfe authorize_full retry_authorization prepare_submission]

    def index
      @fiscal_documents = current_company.fiscal_documents.includes(:entity, :items).ordered

      # Filter by status
      if params[:status].present?
        @fiscal_documents = @fiscal_documents.by_status(params[:status])
      end

      # Filter by document type
      if params[:document_type].present?
        @fiscal_documents = @fiscal_documents.by_type(params[:document_type])
      end

      # Filter by operation type
      if params[:operation_type].present?
        @fiscal_documents = @fiscal_documents.by_operation(params[:operation_type])
      end

      # Filter by entity
      if params[:entity_id].present?
        @fiscal_documents = @fiscal_documents.by_entity(params[:entity_id])
      end

      # Filter by date range
      if params[:start_date].present? && params[:end_date].present?
        start_date = Date.parse(params[:start_date])
        end_date = Date.parse(params[:end_date])
        @fiscal_documents = @fiscal_documents.by_date_range(start_date, end_date)
      elsif params[:period].present?
        case params[:period]
        when "today"
          @fiscal_documents = @fiscal_documents.by_date_range(Date.current, Date.current)
        when "this_week"
          @fiscal_documents = @fiscal_documents.by_date_range(Date.current.beginning_of_week, Date.current.end_of_week)
        when "this_month"
          @fiscal_documents = @fiscal_documents.by_date_range(Date.current.beginning_of_month, Date.current.end_of_month)
        end
      end

      # Search
      if params[:search].present?
        term = "%#{params[:search]}%"
        @fiscal_documents = @fiscal_documents.joins(:entity).where(
          "fiscal_documents.document_number::text LIKE ? OR fiscal_documents.nfe_key LIKE ? OR entities.name LIKE ?",
          term, term, term
        )
      end

      @status_filter = params[:status]
      @document_type_filter = params[:document_type]
      @operation_type_filter = params[:operation_type]
      @entity_filter = params[:entity_id]
      @period_filter = params[:period]
      @search_term = params[:search]

      # Summary stats
      @summary = {
        total_authorized: current_company.fiscal_documents.authorized.count,
        total_pending: current_company.fiscal_documents.pending_authorization.count,
        total_cancelled: current_company.fiscal_documents.cancelled.count,
        total_value_month: current_company.fiscal_documents.authorized
                            .by_date_range(Date.current.beginning_of_month, Date.current.end_of_month)
                            .sum(:total_nfe)
      }
    end

    def show
      @items = @fiscal_document.items.ordered
    end

    def new
      @fiscal_document = current_company.fiscal_documents.build(
        issue_date: Time.current,
        departure_date: Time.current,
        competence_date: Date.current,
        operation_type: :outgoing,
        document_type: :nfe,
        purpose: :normal,
        series: "1"
      )
      @fiscal_document.items.build(item_number: 1)
      load_form_data
    end

    def edit
      unless @fiscal_document.editable?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Documento ja autorizado ou cancelado nao pode ser editado."
        return
      end
      load_form_data
    end

    def create
      @fiscal_document = current_company.fiscal_documents.build(fiscal_document_params)
      @fiscal_document.user = current_user

      if @fiscal_document.save
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          notice: "Documento fiscal criado com sucesso."
      else
        load_form_data
        render :new, status: :unprocessable_entity
      end
    end

    def update
      unless @fiscal_document.editable?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Documento ja autorizado ou cancelado nao pode ser editado."
        return
      end

      if @fiscal_document.update(fiscal_document_params)
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          notice: "Documento fiscal atualizado com sucesso."
      else
        load_form_data
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      unless @fiscal_document.draft?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Somente documentos em rascunho podem ser excluidos."
        return
      end

      @fiscal_document.destroy
      redirect_to fiscal_fiscal_documents_path, notice: "Documento fiscal excluido com sucesso."
    end

    # POST /fiscal/fiscal_documents/:id/validate
    def validate_document
      if @fiscal_document.validate!
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          notice: "Documento validado com sucesso. Pronto para gerar XML."
      else
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Nao foi possivel validar o documento. Verifique os dados."
      end
    end

    # POST /fiscal/fiscal_documents/:id/generate_xml
    def generate_xml
      unless @fiscal_document.can_send_to_sefaz?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Documento nao pode ter XML gerado no status atual."
        return
      end

      # Generate NFe key if not present
      @fiscal_document.generate_nfe_key unless @fiscal_document.nfe_key.present?
      @fiscal_document.save!

      result = Fiscal::Nfe::XmlBuilder.new(@fiscal_document).call

      if result.success?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          notice: "XML gerado com sucesso. Chave NFe: #{@fiscal_document.formatted_nfe_key}"
      else
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Erro ao gerar XML: #{result.errors.join(', ')}"
      end
    end

    # POST /fiscal/fiscal_documents/:id/sign_xml
    def sign_xml
      unless @fiscal_document.xml_content.present?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "XML deve ser gerado antes de assinar."
        return
      end

      unless current_company.certificate_valid?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Certificado digital invalido ou expirado. Configure o certificado A1 nas configuracoes da empresa."
        return
      end

      result = Fiscal::Nfe::XmlSigner.new(@fiscal_document).call

      if result.success?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          notice: "XML assinado com sucesso."
      else
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Erro ao assinar XML: #{result.errors.join(', ')}"
      end
    end

    # GET /fiscal/fiscal_documents/:id/download_xml
    def download_xml
      xml = @fiscal_document.xml_authorized.presence ||
            @fiscal_document.xml_signed.presence ||
            @fiscal_document.xml_content

      if xml.blank?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Nenhum XML disponivel para download."
        return
      end

      filename = "NFe_#{@fiscal_document.nfe_key || @fiscal_document.id}.xml"
      send_data xml, filename: filename, type: "application/xml", disposition: "attachment"
    end

    # GET /fiscal/fiscal_documents/:id/download_danfe
    def download_danfe
      if @fiscal_document.items.empty?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Documento deve ter ao menos um item para gerar DANFE."
        return
      end

      result = Fiscal::Nfe::DanfeGenerator.new(@fiscal_document).call

      if result.success?
        nfe_key = @fiscal_document.nfe_key || @fiscal_document.id
        filename = "DANFE_#{nfe_key}.pdf"
        send_data result.pdf, filename: filename, type: "application/pdf", disposition: "inline"
      else
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Erro ao gerar DANFE: #{result.errors.join(', ')}"
      end
    end

    # POST /fiscal/fiscal_documents/:id/send_to_sefaz
    def send_to_sefaz
      unless @fiscal_document.xml_signed.present?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "XML deve ser assinado antes de enviar para SEFAZ."
        return
      end

      unless @fiscal_document.validated? || @fiscal_document.rejected?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Documento deve estar validado para enviar ao SEFAZ."
        return
      end

      unless current_company.certificate_valid?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Certificado digital invalido ou expirado."
        return
      end

      # Determine environment (homologacao by default, can be configured per company)
      environment = current_company.nfe_production? ? :producao : :homologacao

      client = Fiscal::Nfe::SefazClient.new(@fiscal_document, environment: environment)
      result = client.authorize

      if result.success?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          notice: "NFe autorizada com sucesso! Protocolo: #{result.protocol}"
      else
        if result.receipt_number.present?
          # Asynchronous processing - batch received
          @fiscal_document.mark_as_sent!
          redirect_to fiscal_fiscal_document_path(@fiscal_document),
            notice: "Lote enviado para SEFAZ. Recibo: #{result.receipt_number}. Consulte o resultado."
        else
          redirect_to fiscal_fiscal_document_path(@fiscal_document),
            alert: "Erro SEFAZ: #{result.errors.join(', ')}"
        end
      end
    end

    # POST /fiscal/fiscal_documents/:id/query_sefaz
    def query_sefaz
      unless @fiscal_document.nfe_key.present?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Chave NFe e obrigatoria para consulta."
        return
      end

      environment = current_company.nfe_production? ? :producao : :homologacao
      client = Fiscal::Nfe::SefazClient.new(@fiscal_document, environment: environment)
      result = client.query_by_key

      if result.success?
        # Update document status if authorized
        if result.status_code == 100 && !@fiscal_document.authorized?
          @fiscal_document.authorize!(
            protocol: result.protocol,
            authorization_date: result.authorization_date,
            status_code: result.status_code,
            status_message: result.status_message
          )
          redirect_to fiscal_fiscal_document_path(@fiscal_document),
            notice: "NFe autorizada! Protocolo: #{result.protocol}"
        else
          redirect_to fiscal_fiscal_document_path(@fiscal_document),
            notice: "Status: #{result.status_code} - #{result.status_message}"
        end
      else
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Resultado da consulta: #{result.errors.join(', ')}"
      end
    end

    # POST /fiscal/fiscal_documents/:id/cancel_nfe
    def cancel_nfe
      unless @fiscal_document.can_cancel?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "NFe nao pode ser cancelada no status atual."
        return
      end

      reason = params[:cancellation_reason]
      if reason.blank? || reason.length < 15
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Motivo do cancelamento deve ter no minimo 15 caracteres."
        return
      end

      environment = current_company.nfe_production? ? :producao : :homologacao
      client = Fiscal::Nfe::SefazClient.new(@fiscal_document, environment: environment)
      result = client.cancel(reason)

      if result.success?
        @fiscal_document.cancel!(
          user: current_user,
          reason: reason,
          protocol: result.protocol
        )
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          notice: "NFe cancelada com sucesso! Protocolo: #{result.protocol}"
      else
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Erro ao cancelar: #{result.errors.join(', ')}"
      end
    end

    # POST /fiscal/fiscal_documents/:id/authorize_full
    # Complete authorization workflow: validate, generate, sign, and send
    def authorize_full
      service = Fiscal::Nfe::AuthorizationWorkflowService.new(
        @fiscal_document,
        environment: current_company.nfe_production? ? :producao : :homologacao
      )
      result = service.authorize

      if result.success?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          notice: "NFe autorizada com sucesso! Protocolo: #{result.protocol}"
      elsif result.respond_to?(:batch_received?) && result.batch_received?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          notice: "Lote enviado para SEFAZ. Recibo: #{result.receipt_number}. Consulte o resultado."
      else
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Erro na autorizacao: #{result.errors.join(', ')}"
      end
    end

    # POST /fiscal/fiscal_documents/:id/retry_authorization
    def retry_authorization
      service = Fiscal::Nfe::AuthorizationWorkflowService.new(
        @fiscal_document,
        environment: current_company.nfe_production? ? :producao : :homologacao
      )
      result = service.retry_authorization

      if result.success?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          notice: "NFe autorizada! Protocolo: #{result.protocol}"
      else
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Erro: #{result.errors.join(', ')}"
      end
    end

    # POST /fiscal/fiscal_documents/:id/prepare_submission
    def prepare_submission
      service = Fiscal::Nfe::AuthorizationWorkflowService.new(@fiscal_document)
      result = service.prepare_for_submission

      if result.success?
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          notice: "Documento preparado para envio. Chave: #{result.nfe_key}"
      else
        redirect_to fiscal_fiscal_document_path(@fiscal_document),
          alert: "Erro na preparacao: #{result.errors.join(', ')}"
      end
    end

    # GET /fiscal/fiscal_documents/sefaz_status
    def sefaz_status
      unless current_company.certificate_valid?
        @status_result = Fiscal::Nfe::SefazClient::StatusResult.new(
          success?: false,
          errors: ["Certificado digital invalido ou expirado"]
        )
        return
      end

      # Create a dummy document to use the client
      dummy_doc = current_company.fiscal_documents.new
      environment = current_company.nfe_production? ? :producao : :homologacao
      client = Fiscal::Nfe::SefazClient.new(dummy_doc, environment: environment)
      @status_result = client.check_status
      @environment = environment
    end

    private

    def set_fiscal_document
      @fiscal_document = current_company.fiscal_documents.find(params[:id])
    end

    def load_form_data
      @entities = current_company.entities.active.ordered
      @customers = current_company.entities.customers.active.ordered
      @suppliers = current_company.entities.suppliers.active.ordered
    end

    def fiscal_document_params
      params.require(:fiscal_document).permit(
        :entity_id,
        :document_number, :series, :nfe_key,
        :document_type, :operation_type, :purpose,
        :issue_date, :departure_date, :competence_date,
        :nature_of_operation, :cfop_code,
        :total_discount, :freight_amount, :insurance_amount, :other_expenses,
        :freight_mode, :transporter_name, :transporter_document,
        :transporter_state_registration, :vehicle_plate, :vehicle_state,
        :gross_weight, :net_weight, :volume_quantity, :volume_species,
        :volume_brand, :volume_numbering,
        :payment_indicator, :payment_method,
        :additional_info, :fiscal_info, :notes,
        items_attributes: [
          :id, :_destroy, :item_number,
          :product_code, :product_description, :ean_code, :ean_tax_code,
          :ncm_code, :cest_code, :cfop_code, :unit_of_measure, :tax_unit_of_measure,
          :quantity, :unit_price, :total_value, :tax_quantity, :tax_unit_price,
          :discount_value, :freight_value, :insurance_value, :other_expenses,
          :icms_origin, :icms_cst, :icms_csosn, :icms_modality,
          :icms_reduction, :icms_base, :icms_rate, :icms_amount,
          :icms_st_modality, :icms_st_mva, :icms_st_reduction,
          :icms_st_base, :icms_st_rate, :icms_st_amount,
          :ipi_cst, :ipi_legal_framework, :ipi_base, :ipi_rate, :ipi_amount,
          :pis_cst, :pis_base, :pis_rate, :pis_amount,
          :cofins_cst, :cofins_base, :cofins_rate, :cofins_amount,
          :additional_info, :order_number, :order_item_number
        ]
      )
    end
  end
end
