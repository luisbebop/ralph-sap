Rails.application.routes.draw do
  devise_for :users

  # Company management
  resources :companies do
    member do
      post :switch
    end
  end

  # Accounting module (Contabilidade)
  namespace :accounting do
    resources :accounts do
      collection do
        get :tree  # Hierarchical view
      end
    end

    resources :cost_centers do
      collection do
        get :tree  # Hierarchical view
      end
    end

    resources :journal_entries do
      member do
        post :post      # Contabilizar
        post :reverse   # Estornar
      end
    end

    # Ledger (Razao)
    resources :ledger, only: [:index]

    # Trial Balance (Balancete)
    resources :trial_balance, only: [:index]
  end

  # Financial module (Financeiro)
  namespace :financial do
    resources :entities
    resources :receivables do
      member do
        post :receive   # Baixar parcela
        post :cancel    # Cancelar conta a receber
      end
    end
    resources :payables do
      member do
        post :pay       # Baixar parcela
        post :cancel    # Cancelar conta a pagar
      end
    end
    resources :bank_accounts do
      member do
        post :set_main  # Definir como conta principal
      end
    end
    resources :bank_transactions do
      member do
        post :confirm   # Confirmar transacao
        post :cancel    # Cancelar transacao
        post :reconcile # Conciliar transacao
      end
    end
    resources :bank_statements, only: [:index, :show, :new, :create, :destroy]
    resources :bank_reconciliations do
      member do
        get :worksheet       # Worksheet de conciliacao
        post :complete       # Finalizar conciliacao
        post :cancel         # Cancelar conciliacao
        post :auto_match     # Auto-conciliar transacoes
        post :reconcile_transaction    # Conciliar transacao individual
        post :unreconcile_transaction  # Desconciliar transacao
        post :mark_divergent           # Marcar como divergente
      end
    end
  end

  # Budget module (Orcamento)
  namespace :budgets do
    resources :budgets do
      member do
        post :submit      # Enviar para aprovacao
        post :approve     # Aprovar orcamento
        post :reject      # Rejeitar orcamento
        post :lock        # Bloquear orcamento
        post :unlock      # Desbloquear orcamento
        post :add_item    # Adicionar item (AJAX)
      end

      resources :budget_items do
        member do
          post :distribute  # Distribuir valores
        end
      end
    end
  end

  # Fiscal module (Documentos Fiscais)
  namespace :fiscal do
    # SPED ECD (Escrituracao Contabil Digital)
    resources :sped_ecd, only: [:index] do
      collection do
        post :generate   # Gerar arquivo SPED ECD
        post :preview    # Visualizar arquivo antes de gerar
      end
    end

    # SPED ECF (Escrituracao Contabil Fiscal)
    resources :sped_ecf, only: [:index] do
      collection do
        post :generate   # Gerar arquivo SPED ECF
        post :preview    # Visualizar arquivo antes de gerar
      end
    end

    resources :fiscal_documents do
      member do
        post :validate_document  # Validar documento
        post :generate_xml       # Gerar XML
        post :sign_xml           # Assinar XML com certificado A1
        get :download_xml        # Download do XML
        get :download_danfe      # Download do DANFE (PDF)
        post :send_to_sefaz      # Enviar para SEFAZ
        post :query_sefaz        # Consultar status no SEFAZ
        post :cancel_nfe         # Cancelar NFe autorizada
        post :authorize_full     # Autorizar completo (validar, gerar, assinar, enviar)
        post :retry_authorization # Retentar autorizacao
        post :prepare_submission  # Preparar para envio (sem enviar)
      end
      collection do
        get :sefaz_status        # Verificar status do servico SEFAZ
      end
    end
  end

  # Reports module (Relatorios)
  namespace :reports do
    # Balance Sheet (Balanco Patrimonial)
    resources :balance_sheet, only: [:index]

    # Income Statement (DRE - Demonstracao do Resultado do Exercicio)
    resources :income_statement, only: [:index]

    # Cash Flow Statement (DFC - Demonstracao do Fluxo de Caixa)
    resources :cash_flow, only: [:index]

    # Budget Variance (Orcado x Realizado)
    resources :budget_variance, only: [:index]
  end

  # Audit Trail (Trilha de Auditoria)
  resources :audit_logs, only: [:index, :show]

  # Settings (Configuracoes)
  get "settings", to: "settings#index", as: :settings
  patch "settings", to: "settings#update"

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  root "home#index"
end
