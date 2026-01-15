# frozen_string_literal: true

# Brazilian CPC/IFRS Chart of Accounts Seed
# Based on SPED ECD/ECF referential structure
# This creates a comprehensive chart of accounts following Brazilian GAAP

module Seeds
  class ChartOfAccounts
    ACCOUNTS = [
      # ============================================
      # 1 - ATIVO (Assets)
      # ============================================
      {
        code: "1",
        name: "ATIVO",
        account_type: :asset,
        classification_level: :synthetic_group,
        sped_code: "1",
        sped_description: "Ativo Total",
        cpc_reference: "CPC 26"
      },

      # 1.01 - ATIVO CIRCULANTE (Current Assets)
      {
        code: "1.01",
        name: "ATIVO CIRCULANTE",
        account_type: :asset,
        classification_level: :synthetic_subgroup,
        parent_code: "1",
        sped_code: "1.01",
        sped_description: "Ativo Circulante",
        cpc_reference: "CPC 26"
      },

      # Disponibilidades (Cash and Cash Equivalents)
      {
        code: "1.01.01",
        name: "DISPONIBILIDADES",
        account_type: :asset,
        classification_level: :synthetic_subgroup,
        parent_code: "1.01",
        sped_code: "1.01.01",
        sped_description: "Caixa e Equivalentes de Caixa",
        cpc_reference: "CPC 03"
      },
      {
        code: "1.01.01.001",
        name: "Caixa Geral",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.01",
        sped_code: "1.01.01.01",
        sped_description: "Caixa"
      },
      {
        code: "1.01.01.002",
        name: "Caixa Pequeno (Fundo Fixo)",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.01",
        sped_code: "1.01.01.01",
        sped_description: "Caixa"
      },
      {
        code: "1.01.01.010",
        name: "Bancos Conta Movimento",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.01",
        sped_code: "1.01.01.02",
        sped_description: "Bancos"
      },
      {
        code: "1.01.01.020",
        name: "Aplicações de Liquidez Imediata",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.01",
        sped_code: "1.01.01.03",
        sped_description: "Aplicações Financeiras"
      },

      # Créditos (Receivables)
      {
        code: "1.01.02",
        name: "CRÉDITOS",
        account_type: :asset,
        classification_level: :synthetic_subgroup,
        parent_code: "1.01",
        sped_code: "1.01.02",
        sped_description: "Créditos"
      },
      {
        code: "1.01.02.001",
        name: "Clientes - Duplicatas a Receber",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.02",
        sped_code: "1.01.02.01",
        sped_description: "Clientes"
      },
      {
        code: "1.01.02.002",
        name: "(-) Provisão para Créditos de Liquidação Duvidosa",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.02",
        sped_code: "1.01.02.02",
        sped_description: "PCLD"
      },
      {
        code: "1.01.02.010",
        name: "Adiantamentos a Fornecedores",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.02",
        sped_code: "1.01.02.03",
        sped_description: "Adiantamentos"
      },
      {
        code: "1.01.02.011",
        name: "Adiantamentos a Funcionários",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.02",
        sped_code: "1.01.02.03",
        sped_description: "Adiantamentos"
      },
      {
        code: "1.01.02.020",
        name: "Impostos a Recuperar - ICMS",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.02",
        sped_code: "1.01.02.04",
        sped_description: "Tributos a Recuperar"
      },
      {
        code: "1.01.02.021",
        name: "Impostos a Recuperar - PIS",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.02",
        sped_code: "1.01.02.04",
        sped_description: "Tributos a Recuperar"
      },
      {
        code: "1.01.02.022",
        name: "Impostos a Recuperar - COFINS",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.02",
        sped_code: "1.01.02.04",
        sped_description: "Tributos a Recuperar"
      },
      {
        code: "1.01.02.023",
        name: "Impostos a Recuperar - IPI",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.02",
        sped_code: "1.01.02.04",
        sped_description: "Tributos a Recuperar"
      },
      {
        code: "1.01.02.024",
        name: "Impostos a Recuperar - IRRF",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.02",
        sped_code: "1.01.02.04",
        sped_description: "Tributos a Recuperar"
      },
      {
        code: "1.01.02.030",
        name: "Outros Créditos a Receber",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.02",
        sped_code: "1.01.02.09",
        sped_description: "Outros Créditos"
      },

      # Estoques (Inventory)
      {
        code: "1.01.03",
        name: "ESTOQUES",
        account_type: :asset,
        classification_level: :synthetic_subgroup,
        parent_code: "1.01",
        sped_code: "1.01.03",
        sped_description: "Estoques",
        cpc_reference: "CPC 16"
      },
      {
        code: "1.01.03.001",
        name: "Mercadorias para Revenda",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.03",
        sped_code: "1.01.03.01",
        sped_description: "Mercadorias"
      },
      {
        code: "1.01.03.002",
        name: "Produtos Acabados",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.03",
        sped_code: "1.01.03.02",
        sped_description: "Produtos Acabados"
      },
      {
        code: "1.01.03.003",
        name: "Produtos em Elaboração",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.03",
        sped_code: "1.01.03.03",
        sped_description: "Produtos em Processo"
      },
      {
        code: "1.01.03.004",
        name: "Matérias-Primas",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.03",
        sped_code: "1.01.03.04",
        sped_description: "Matérias-Primas"
      },
      {
        code: "1.01.03.005",
        name: "Material de Embalagem",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.03",
        sped_code: "1.01.03.05",
        sped_description: "Embalagens"
      },
      {
        code: "1.01.03.006",
        name: "Almoxarifado (Material de Uso e Consumo)",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.03",
        sped_code: "1.01.03.06",
        sped_description: "Almoxarifado"
      },
      {
        code: "1.01.03.007",
        name: "(-) Provisão para Perdas em Estoques",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.03",
        sped_code: "1.01.03.09",
        sped_description: "Provisão para Perdas"
      },

      # Despesas Antecipadas (Prepaid Expenses)
      {
        code: "1.01.04",
        name: "DESPESAS ANTECIPADAS",
        account_type: :asset,
        classification_level: :synthetic_subgroup,
        parent_code: "1.01",
        sped_code: "1.01.04",
        sped_description: "Despesas Antecipadas"
      },
      {
        code: "1.01.04.001",
        name: "Seguros a Apropriar",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.04",
        sped_code: "1.01.04.01",
        sped_description: "Seguros Antecipados"
      },
      {
        code: "1.01.04.002",
        name: "Aluguéis a Apropriar",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.04",
        sped_code: "1.01.04.02",
        sped_description: "Aluguéis Antecipados"
      },
      {
        code: "1.01.04.003",
        name: "Outras Despesas Antecipadas",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.01.04",
        sped_code: "1.01.04.09",
        sped_description: "Outras Despesas Antecipadas"
      },

      # 1.02 - ATIVO NÃO CIRCULANTE (Non-Current Assets)
      {
        code: "1.02",
        name: "ATIVO NÃO CIRCULANTE",
        account_type: :asset,
        classification_level: :synthetic_subgroup,
        parent_code: "1",
        sped_code: "1.02",
        sped_description: "Ativo Não Circulante",
        cpc_reference: "CPC 26"
      },

      # Realizável a Longo Prazo
      {
        code: "1.02.01",
        name: "REALIZÁVEL A LONGO PRAZO",
        account_type: :asset,
        classification_level: :synthetic_subgroup,
        parent_code: "1.02",
        sped_code: "1.02.01",
        sped_description: "Ativo Realizável a Longo Prazo"
      },
      {
        code: "1.02.01.001",
        name: "Créditos de Partes Relacionadas",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.01",
        sped_code: "1.02.01.01",
        sped_description: "Créditos com Partes Relacionadas"
      },
      {
        code: "1.02.01.002",
        name: "Depósitos Judiciais",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.01",
        sped_code: "1.02.01.02",
        sped_description: "Depósitos Judiciais"
      },
      {
        code: "1.02.01.003",
        name: "Impostos Diferidos Ativos",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.01",
        sped_code: "1.02.01.03",
        sped_description: "Tributos Diferidos"
      },

      # Investimentos
      {
        code: "1.02.02",
        name: "INVESTIMENTOS",
        account_type: :asset,
        classification_level: :synthetic_subgroup,
        parent_code: "1.02",
        sped_code: "1.02.02",
        sped_description: "Investimentos",
        cpc_reference: "CPC 18"
      },
      {
        code: "1.02.02.001",
        name: "Participações em Controladas",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.02",
        sped_code: "1.02.02.01",
        sped_description: "Participações em Controladas"
      },
      {
        code: "1.02.02.002",
        name: "Participações em Coligadas",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.02",
        sped_code: "1.02.02.02",
        sped_description: "Participações em Coligadas"
      },
      {
        code: "1.02.02.003",
        name: "Outros Investimentos",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.02",
        sped_code: "1.02.02.09",
        sped_description: "Outros Investimentos"
      },

      # Imobilizado
      {
        code: "1.02.03",
        name: "IMOBILIZADO",
        account_type: :asset,
        classification_level: :synthetic_subgroup,
        parent_code: "1.02",
        sped_code: "1.02.03",
        sped_description: "Imobilizado",
        cpc_reference: "CPC 27"
      },
      {
        code: "1.02.03.001",
        name: "Terrenos",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.03",
        sped_code: "1.02.03.01",
        sped_description: "Terrenos"
      },
      {
        code: "1.02.03.002",
        name: "Edificações",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.03",
        sped_code: "1.02.03.02",
        sped_description: "Edificações"
      },
      {
        code: "1.02.03.003",
        name: "(-) Depreciação Acumulada - Edificações",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.03",
        sped_code: "1.02.03.02",
        sped_description: "Edificações - Depreciação"
      },
      {
        code: "1.02.03.004",
        name: "Máquinas e Equipamentos",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.03",
        sped_code: "1.02.03.03",
        sped_description: "Máquinas e Equipamentos"
      },
      {
        code: "1.02.03.005",
        name: "(-) Depreciação Acumulada - Máquinas e Equipamentos",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.03",
        sped_code: "1.02.03.03",
        sped_description: "Máquinas e Equipamentos - Depreciação"
      },
      {
        code: "1.02.03.006",
        name: "Veículos",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.03",
        sped_code: "1.02.03.04",
        sped_description: "Veículos"
      },
      {
        code: "1.02.03.007",
        name: "(-) Depreciação Acumulada - Veículos",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.03",
        sped_code: "1.02.03.04",
        sped_description: "Veículos - Depreciação"
      },
      {
        code: "1.02.03.008",
        name: "Móveis e Utensílios",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.03",
        sped_code: "1.02.03.05",
        sped_description: "Móveis e Utensílios"
      },
      {
        code: "1.02.03.009",
        name: "(-) Depreciação Acumulada - Móveis e Utensílios",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.03",
        sped_code: "1.02.03.05",
        sped_description: "Móveis e Utensílios - Depreciação"
      },
      {
        code: "1.02.03.010",
        name: "Equipamentos de Informática",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.03",
        sped_code: "1.02.03.06",
        sped_description: "Equipamentos de Informática"
      },
      {
        code: "1.02.03.011",
        name: "(-) Depreciação Acumulada - Equipamentos de Informática",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.03",
        sped_code: "1.02.03.06",
        sped_description: "Equipamentos de Informática - Depreciação"
      },
      {
        code: "1.02.03.012",
        name: "Instalações",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.03",
        sped_code: "1.02.03.07",
        sped_description: "Instalações"
      },
      {
        code: "1.02.03.013",
        name: "(-) Depreciação Acumulada - Instalações",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.03",
        sped_code: "1.02.03.07",
        sped_description: "Instalações - Depreciação"
      },
      {
        code: "1.02.03.014",
        name: "Imobilizado em Andamento",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.03",
        sped_code: "1.02.03.08",
        sped_description: "Imobilizado em Andamento"
      },

      # Intangível
      {
        code: "1.02.04",
        name: "INTANGÍVEL",
        account_type: :asset,
        classification_level: :synthetic_subgroup,
        parent_code: "1.02",
        sped_code: "1.02.04",
        sped_description: "Intangível",
        cpc_reference: "CPC 04"
      },
      {
        code: "1.02.04.001",
        name: "Marcas e Patentes",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.04",
        sped_code: "1.02.04.01",
        sped_description: "Marcas e Patentes"
      },
      {
        code: "1.02.04.002",
        name: "Softwares",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.04",
        sped_code: "1.02.04.02",
        sped_description: "Softwares"
      },
      {
        code: "1.02.04.003",
        name: "(-) Amortização Acumulada - Intangível",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.04",
        sped_code: "1.02.04.03",
        sped_description: "Amortização Acumulada"
      },
      {
        code: "1.02.04.004",
        name: "Ágio por Expectativa de Rentabilidade Futura (Goodwill)",
        account_type: :asset,
        classification_level: :analytical,
        parent_code: "1.02.04",
        sped_code: "1.02.04.04",
        sped_description: "Goodwill"
      },

      # ============================================
      # 2 - PASSIVO (Liabilities)
      # ============================================
      {
        code: "2",
        name: "PASSIVO",
        account_type: :liability,
        classification_level: :synthetic_group,
        sped_code: "2",
        sped_description: "Passivo Total",
        cpc_reference: "CPC 26"
      },

      # 2.01 - PASSIVO CIRCULANTE (Current Liabilities)
      {
        code: "2.01",
        name: "PASSIVO CIRCULANTE",
        account_type: :liability,
        classification_level: :synthetic_subgroup,
        parent_code: "2",
        sped_code: "2.01",
        sped_description: "Passivo Circulante",
        cpc_reference: "CPC 26"
      },

      # Obrigações Trabalhistas
      {
        code: "2.01.01",
        name: "OBRIGAÇÕES TRABALHISTAS",
        account_type: :liability,
        classification_level: :synthetic_subgroup,
        parent_code: "2.01",
        sped_code: "2.01.01",
        sped_description: "Obrigações Trabalhistas"
      },
      {
        code: "2.01.01.001",
        name: "Salários a Pagar",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.01",
        sped_code: "2.01.01.01",
        sped_description: "Salários a Pagar"
      },
      {
        code: "2.01.01.002",
        name: "Férias a Pagar",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.01",
        sped_code: "2.01.01.02",
        sped_description: "Férias a Pagar"
      },
      {
        code: "2.01.01.003",
        name: "13º Salário a Pagar",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.01",
        sped_code: "2.01.01.03",
        sped_description: "13º Salário a Pagar"
      },
      {
        code: "2.01.01.004",
        name: "FGTS a Recolher",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.01",
        sped_code: "2.01.01.04",
        sped_description: "FGTS a Recolher"
      },
      {
        code: "2.01.01.005",
        name: "INSS a Recolher",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.01",
        sped_code: "2.01.01.05",
        sped_description: "INSS a Recolher"
      },
      {
        code: "2.01.01.006",
        name: "IRRF sobre Folha a Recolher",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.01",
        sped_code: "2.01.01.06",
        sped_description: "IRRF Folha a Recolher"
      },
      {
        code: "2.01.01.007",
        name: "Contribuição Sindical a Recolher",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.01",
        sped_code: "2.01.01.07",
        sped_description: "Contribuição Sindical"
      },
      {
        code: "2.01.01.008",
        name: "Provisão para Férias",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.01",
        sped_code: "2.01.01.08",
        sped_description: "Provisão para Férias"
      },
      {
        code: "2.01.01.009",
        name: "Provisão para 13º Salário",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.01",
        sped_code: "2.01.01.09",
        sped_description: "Provisão para 13º Salário"
      },

      # Fornecedores
      {
        code: "2.01.02",
        name: "FORNECEDORES",
        account_type: :liability,
        classification_level: :synthetic_subgroup,
        parent_code: "2.01",
        sped_code: "2.01.02",
        sped_description: "Fornecedores"
      },
      {
        code: "2.01.02.001",
        name: "Fornecedores Nacionais",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.02",
        sped_code: "2.01.02.01",
        sped_description: "Fornecedores Nacionais"
      },
      {
        code: "2.01.02.002",
        name: "Fornecedores Estrangeiros",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.02",
        sped_code: "2.01.02.02",
        sped_description: "Fornecedores Estrangeiros"
      },

      # Obrigações Fiscais
      {
        code: "2.01.03",
        name: "OBRIGAÇÕES FISCAIS",
        account_type: :liability,
        classification_level: :synthetic_subgroup,
        parent_code: "2.01",
        sped_code: "2.01.03",
        sped_description: "Obrigações Fiscais"
      },
      {
        code: "2.01.03.001",
        name: "ICMS a Recolher",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.03",
        sped_code: "2.01.03.01",
        sped_description: "ICMS a Recolher"
      },
      {
        code: "2.01.03.002",
        name: "IPI a Recolher",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.03",
        sped_code: "2.01.03.02",
        sped_description: "IPI a Recolher"
      },
      {
        code: "2.01.03.003",
        name: "PIS a Recolher",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.03",
        sped_code: "2.01.03.03",
        sped_description: "PIS a Recolher"
      },
      {
        code: "2.01.03.004",
        name: "COFINS a Recolher",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.03",
        sped_code: "2.01.03.04",
        sped_description: "COFINS a Recolher"
      },
      {
        code: "2.01.03.005",
        name: "ISS a Recolher",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.03",
        sped_code: "2.01.03.05",
        sped_description: "ISS a Recolher"
      },
      {
        code: "2.01.03.006",
        name: "IRPJ a Recolher",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.03",
        sped_code: "2.01.03.06",
        sped_description: "IRPJ a Recolher"
      },
      {
        code: "2.01.03.007",
        name: "CSLL a Recolher",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.03",
        sped_code: "2.01.03.07",
        sped_description: "CSLL a Recolher"
      },
      {
        code: "2.01.03.008",
        name: "IRRF a Recolher (Terceiros)",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.03",
        sped_code: "2.01.03.08",
        sped_description: "IRRF Terceiros a Recolher"
      },
      {
        code: "2.01.03.009",
        name: "Simples Nacional a Recolher",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.03",
        sped_code: "2.01.03.09",
        sped_description: "Simples Nacional"
      },
      {
        code: "2.01.03.010",
        name: "Parcelamentos Fiscais - Curto Prazo",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.03",
        sped_code: "2.01.03.10",
        sped_description: "Parcelamentos Fiscais CP"
      },

      # Empréstimos e Financiamentos - CP
      {
        code: "2.01.04",
        name: "EMPRÉSTIMOS E FINANCIAMENTOS - CURTO PRAZO",
        account_type: :liability,
        classification_level: :synthetic_subgroup,
        parent_code: "2.01",
        sped_code: "2.01.04",
        sped_description: "Empréstimos e Financiamentos CP"
      },
      {
        code: "2.01.04.001",
        name: "Empréstimos Bancários - Curto Prazo",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.04",
        sped_code: "2.01.04.01",
        sped_description: "Empréstimos Bancários CP"
      },
      {
        code: "2.01.04.002",
        name: "Financiamentos - Curto Prazo",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.04",
        sped_code: "2.01.04.02",
        sped_description: "Financiamentos CP"
      },
      {
        code: "2.01.04.003",
        name: "Juros a Pagar",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.04",
        sped_code: "2.01.04.03",
        sped_description: "Juros a Pagar"
      },

      # Outras Obrigações - CP
      {
        code: "2.01.05",
        name: "OUTRAS OBRIGAÇÕES - CURTO PRAZO",
        account_type: :liability,
        classification_level: :synthetic_subgroup,
        parent_code: "2.01",
        sped_code: "2.01.05",
        sped_description: "Outras Obrigações CP"
      },
      {
        code: "2.01.05.001",
        name: "Adiantamentos de Clientes",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.05",
        sped_code: "2.01.05.01",
        sped_description: "Adiantamentos de Clientes"
      },
      {
        code: "2.01.05.002",
        name: "Aluguéis a Pagar",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.05",
        sped_code: "2.01.05.02",
        sped_description: "Aluguéis a Pagar"
      },
      {
        code: "2.01.05.003",
        name: "Contas a Pagar Diversas",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.05",
        sped_code: "2.01.05.03",
        sped_description: "Contas a Pagar Diversas"
      },
      {
        code: "2.01.05.004",
        name: "Dividendos a Pagar",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.01.05",
        sped_code: "2.01.05.04",
        sped_description: "Dividendos a Pagar"
      },

      # 2.02 - PASSIVO NÃO CIRCULANTE (Non-Current Liabilities)
      {
        code: "2.02",
        name: "PASSIVO NÃO CIRCULANTE",
        account_type: :liability,
        classification_level: :synthetic_subgroup,
        parent_code: "2",
        sped_code: "2.02",
        sped_description: "Passivo Não Circulante",
        cpc_reference: "CPC 26"
      },

      # Empréstimos e Financiamentos - LP
      {
        code: "2.02.01",
        name: "EMPRÉSTIMOS E FINANCIAMENTOS - LONGO PRAZO",
        account_type: :liability,
        classification_level: :synthetic_subgroup,
        parent_code: "2.02",
        sped_code: "2.02.01",
        sped_description: "Empréstimos e Financiamentos LP"
      },
      {
        code: "2.02.01.001",
        name: "Empréstimos Bancários - Longo Prazo",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.02.01",
        sped_code: "2.02.01.01",
        sped_description: "Empréstimos Bancários LP"
      },
      {
        code: "2.02.01.002",
        name: "Financiamentos - Longo Prazo",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.02.01",
        sped_code: "2.02.01.02",
        sped_description: "Financiamentos LP"
      },
      {
        code: "2.02.01.003",
        name: "Debêntures",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.02.01",
        sped_code: "2.02.01.03",
        sped_description: "Debêntures"
      },

      # Provisões - LP
      {
        code: "2.02.02",
        name: "PROVISÕES - LONGO PRAZO",
        account_type: :liability,
        classification_level: :synthetic_subgroup,
        parent_code: "2.02",
        sped_code: "2.02.02",
        sped_description: "Provisões LP",
        cpc_reference: "CPC 25"
      },
      {
        code: "2.02.02.001",
        name: "Provisões para Contingências Trabalhistas",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.02.02",
        sped_code: "2.02.02.01",
        sped_description: "Provisões Trabalhistas"
      },
      {
        code: "2.02.02.002",
        name: "Provisões para Contingências Fiscais",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.02.02",
        sped_code: "2.02.02.02",
        sped_description: "Provisões Fiscais"
      },
      {
        code: "2.02.02.003",
        name: "Provisões para Contingências Cíveis",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.02.02",
        sped_code: "2.02.02.03",
        sped_description: "Provisões Cíveis"
      },

      # Outras Obrigações - LP
      {
        code: "2.02.03",
        name: "OUTRAS OBRIGAÇÕES - LONGO PRAZO",
        account_type: :liability,
        classification_level: :synthetic_subgroup,
        parent_code: "2.02",
        sped_code: "2.02.03",
        sped_description: "Outras Obrigações LP"
      },
      {
        code: "2.02.03.001",
        name: "Parcelamentos Fiscais - Longo Prazo",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.02.03",
        sped_code: "2.02.03.01",
        sped_description: "Parcelamentos Fiscais LP"
      },
      {
        code: "2.02.03.002",
        name: "Tributos Diferidos Passivos",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.02.03",
        sped_code: "2.02.03.02",
        sped_description: "Tributos Diferidos"
      },
      {
        code: "2.02.03.003",
        name: "Receitas Diferidas",
        account_type: :liability,
        classification_level: :analytical,
        parent_code: "2.02.03",
        sped_code: "2.02.03.03",
        sped_description: "Receitas Diferidas"
      },

      # 2.03 - PATRIMÔNIO LÍQUIDO (Equity)
      {
        code: "2.03",
        name: "PATRIMÔNIO LÍQUIDO",
        account_type: :equity,
        classification_level: :synthetic_subgroup,
        parent_code: "2",
        sped_code: "2.03",
        sped_description: "Patrimônio Líquido",
        cpc_reference: "CPC 26"
      },

      # Capital Social
      {
        code: "2.03.01",
        name: "CAPITAL SOCIAL",
        account_type: :equity,
        classification_level: :synthetic_subgroup,
        parent_code: "2.03",
        sped_code: "2.03.01",
        sped_description: "Capital Social"
      },
      {
        code: "2.03.01.001",
        name: "Capital Social Subscrito",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.01",
        sped_code: "2.03.01.01",
        sped_description: "Capital Subscrito"
      },
      {
        code: "2.03.01.002",
        name: "(-) Capital Social a Integralizar",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.01",
        sped_code: "2.03.01.02",
        sped_description: "Capital a Integralizar"
      },
      {
        code: "2.03.01.003",
        name: "(-) Gastos com Emissão de Ações",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.01",
        sped_code: "2.03.01.03",
        sped_description: "Gastos com Emissão"
      },

      # Reservas de Capital
      {
        code: "2.03.02",
        name: "RESERVAS DE CAPITAL",
        account_type: :equity,
        classification_level: :synthetic_subgroup,
        parent_code: "2.03",
        sped_code: "2.03.02",
        sped_description: "Reservas de Capital"
      },
      {
        code: "2.03.02.001",
        name: "Ágio na Emissão de Ações",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.02",
        sped_code: "2.03.02.01",
        sped_description: "Ágio na Emissão"
      },
      {
        code: "2.03.02.002",
        name: "Reserva de Correção Monetária do Capital",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.02",
        sped_code: "2.03.02.02",
        sped_description: "Correção Monetária Capital"
      },

      # Reservas de Lucros
      {
        code: "2.03.03",
        name: "RESERVAS DE LUCROS",
        account_type: :equity,
        classification_level: :synthetic_subgroup,
        parent_code: "2.03",
        sped_code: "2.03.03",
        sped_description: "Reservas de Lucros"
      },
      {
        code: "2.03.03.001",
        name: "Reserva Legal",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.03",
        sped_code: "2.03.03.01",
        sped_description: "Reserva Legal"
      },
      {
        code: "2.03.03.002",
        name: "Reserva Estatutária",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.03",
        sped_code: "2.03.03.02",
        sped_description: "Reserva Estatutária"
      },
      {
        code: "2.03.03.003",
        name: "Reserva para Contingências",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.03",
        sped_code: "2.03.03.03",
        sped_description: "Reserva para Contingências"
      },
      {
        code: "2.03.03.004",
        name: "Reserva de Lucros a Realizar",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.03",
        sped_code: "2.03.03.04",
        sped_description: "Reserva Lucros a Realizar"
      },
      {
        code: "2.03.03.005",
        name: "Reserva de Retenção de Lucros",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.03",
        sped_code: "2.03.03.05",
        sped_description: "Reserva Retenção"
      },
      {
        code: "2.03.03.006",
        name: "Reserva Especial para Dividendos Não Distribuídos",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.03",
        sped_code: "2.03.03.06",
        sped_description: "Reserva Dividendos"
      },

      # Ajustes de Avaliação Patrimonial
      {
        code: "2.03.04",
        name: "AJUSTES DE AVALIAÇÃO PATRIMONIAL",
        account_type: :equity,
        classification_level: :synthetic_subgroup,
        parent_code: "2.03",
        sped_code: "2.03.04",
        sped_description: "Ajustes Avaliação Patrimonial"
      },
      {
        code: "2.03.04.001",
        name: "Ajustes de Avaliação Patrimonial",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.04",
        sped_code: "2.03.04.01",
        sped_description: "Ajustes Avaliação"
      },

      # Lucros ou Prejuízos Acumulados
      {
        code: "2.03.05",
        name: "LUCROS OU PREJUÍZOS ACUMULADOS",
        account_type: :equity,
        classification_level: :synthetic_subgroup,
        parent_code: "2.03",
        sped_code: "2.03.05",
        sped_description: "Lucros/Prejuízos Acumulados"
      },
      {
        code: "2.03.05.001",
        name: "Lucros Acumulados",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.05",
        sped_code: "2.03.05.01",
        sped_description: "Lucros Acumulados"
      },
      {
        code: "2.03.05.002",
        name: "(-) Prejuízos Acumulados",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.05",
        sped_code: "2.03.05.02",
        sped_description: "Prejuízos Acumulados"
      },
      {
        code: "2.03.05.003",
        name: "Resultado do Exercício",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.05",
        sped_code: "2.03.05.03",
        sped_description: "Resultado do Exercício",
        system_account: true
      },

      # Ações em Tesouraria
      {
        code: "2.03.06",
        name: "AÇÕES EM TESOURARIA",
        account_type: :equity,
        classification_level: :synthetic_subgroup,
        parent_code: "2.03",
        sped_code: "2.03.06",
        sped_description: "Ações em Tesouraria"
      },
      {
        code: "2.03.06.001",
        name: "(-) Ações em Tesouraria",
        account_type: :equity,
        classification_level: :analytical,
        parent_code: "2.03.06",
        sped_code: "2.03.06.01",
        sped_description: "Ações em Tesouraria"
      },

      # ============================================
      # 3 - RECEITAS (Revenue)
      # ============================================
      {
        code: "3",
        name: "RECEITAS",
        account_type: :revenue,
        classification_level: :synthetic_group,
        sped_code: "3",
        sped_description: "Receitas",
        cpc_reference: "CPC 47"
      },

      # Receita Operacional Bruta
      {
        code: "3.01",
        name: "RECEITA OPERACIONAL BRUTA",
        account_type: :revenue,
        classification_level: :synthetic_subgroup,
        parent_code: "3",
        sped_code: "3.01",
        sped_description: "Receita Operacional Bruta"
      },

      # Receita de Vendas
      {
        code: "3.01.01",
        name: "RECEITA DE VENDAS DE PRODUTOS",
        account_type: :revenue,
        classification_level: :synthetic_subgroup,
        parent_code: "3.01",
        sped_code: "3.01.01",
        sped_description: "Receita de Vendas de Produtos"
      },
      {
        code: "3.01.01.001",
        name: "Vendas de Produtos - Mercado Interno",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.01.01",
        sped_code: "3.01.01.01",
        sped_description: "Vendas Produtos MI"
      },
      {
        code: "3.01.01.002",
        name: "Vendas de Produtos - Mercado Externo",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.01.01",
        sped_code: "3.01.01.02",
        sped_description: "Vendas Produtos ME"
      },

      # Receita de Mercadorias
      {
        code: "3.01.02",
        name: "RECEITA DE VENDAS DE MERCADORIAS",
        account_type: :revenue,
        classification_level: :synthetic_subgroup,
        parent_code: "3.01",
        sped_code: "3.01.02",
        sped_description: "Receita de Vendas de Mercadorias"
      },
      {
        code: "3.01.02.001",
        name: "Vendas de Mercadorias - Mercado Interno",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.01.02",
        sped_code: "3.01.02.01",
        sped_description: "Vendas Mercadorias MI"
      },
      {
        code: "3.01.02.002",
        name: "Vendas de Mercadorias - Mercado Externo",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.01.02",
        sped_code: "3.01.02.02",
        sped_description: "Vendas Mercadorias ME"
      },

      # Receita de Serviços
      {
        code: "3.01.03",
        name: "RECEITA DE PRESTAÇÃO DE SERVIÇOS",
        account_type: :revenue,
        classification_level: :synthetic_subgroup,
        parent_code: "3.01",
        sped_code: "3.01.03",
        sped_description: "Receita de Serviços"
      },
      {
        code: "3.01.03.001",
        name: "Receita de Prestação de Serviços",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.01.03",
        sped_code: "3.01.03.01",
        sped_description: "Receita de Serviços"
      },

      # Deduções da Receita
      {
        code: "3.02",
        name: "DEDUÇÕES DA RECEITA BRUTA",
        account_type: :revenue,
        classification_level: :synthetic_subgroup,
        parent_code: "3",
        sped_code: "3.02",
        sped_description: "Deduções da Receita Bruta"
      },
      {
        code: "3.02.01",
        name: "(-) Devoluções de Vendas",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.02",
        sped_code: "3.02.01",
        sped_description: "Devoluções de Vendas"
      },
      {
        code: "3.02.02",
        name: "(-) Abatimentos sobre Vendas",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.02",
        sped_code: "3.02.02",
        sped_description: "Abatimentos"
      },
      {
        code: "3.02.03",
        name: "(-) Descontos Incondicionais Concedidos",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.02",
        sped_code: "3.02.03",
        sped_description: "Descontos Incondicionais"
      },
      {
        code: "3.02.04",
        name: "(-) ICMS sobre Vendas",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.02",
        sped_code: "3.02.04",
        sped_description: "ICMS sobre Vendas"
      },
      {
        code: "3.02.05",
        name: "(-) IPI sobre Vendas",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.02",
        sped_code: "3.02.05",
        sped_description: "IPI sobre Vendas"
      },
      {
        code: "3.02.06",
        name: "(-) PIS sobre Vendas",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.02",
        sped_code: "3.02.06",
        sped_description: "PIS sobre Vendas"
      },
      {
        code: "3.02.07",
        name: "(-) COFINS sobre Vendas",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.02",
        sped_code: "3.02.07",
        sped_description: "COFINS sobre Vendas"
      },
      {
        code: "3.02.08",
        name: "(-) ISS sobre Serviços",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.02",
        sped_code: "3.02.08",
        sped_description: "ISS sobre Serviços"
      },

      # Outras Receitas Operacionais
      {
        code: "3.03",
        name: "OUTRAS RECEITAS OPERACIONAIS",
        account_type: :revenue,
        classification_level: :synthetic_subgroup,
        parent_code: "3",
        sped_code: "3.03",
        sped_description: "Outras Receitas Operacionais"
      },
      {
        code: "3.03.01",
        name: "Receitas Financeiras",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.03",
        sped_code: "3.03.01",
        sped_description: "Receitas Financeiras"
      },
      {
        code: "3.03.02",
        name: "Juros Ativos",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.03",
        sped_code: "3.03.02",
        sped_description: "Juros Ativos"
      },
      {
        code: "3.03.03",
        name: "Descontos Obtidos",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.03",
        sped_code: "3.03.03",
        sped_description: "Descontos Obtidos"
      },
      {
        code: "3.03.04",
        name: "Variações Monetárias Ativas",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.03",
        sped_code: "3.03.04",
        sped_description: "Variações Monetárias Ativas"
      },
      {
        code: "3.03.05",
        name: "Variações Cambiais Ativas",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.03",
        sped_code: "3.03.05",
        sped_description: "Variações Cambiais Ativas"
      },
      {
        code: "3.03.06",
        name: "Receita de Equivalência Patrimonial",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.03",
        sped_code: "3.03.06",
        sped_description: "Equivalência Patrimonial"
      },
      {
        code: "3.03.07",
        name: "Outras Receitas Operacionais",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.03",
        sped_code: "3.03.07",
        sped_description: "Outras Receitas"
      },

      # Receitas Não Operacionais
      {
        code: "3.04",
        name: "RECEITAS NÃO OPERACIONAIS",
        account_type: :revenue,
        classification_level: :synthetic_subgroup,
        parent_code: "3",
        sped_code: "3.04",
        sped_description: "Receitas Não Operacionais"
      },
      {
        code: "3.04.01",
        name: "Ganhos de Capital na Alienação de Ativos",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.04",
        sped_code: "3.04.01",
        sped_description: "Ganhos de Capital"
      },
      {
        code: "3.04.02",
        name: "Outras Receitas Não Operacionais",
        account_type: :revenue,
        classification_level: :analytical,
        parent_code: "3.04",
        sped_code: "3.04.02",
        sped_description: "Outras Receitas Não Operacionais"
      },

      # ============================================
      # 4 - CUSTOS (Costs)
      # ============================================
      {
        code: "4",
        name: "CUSTOS",
        account_type: :cost,
        classification_level: :synthetic_group,
        sped_code: "4",
        sped_description: "Custos",
        cpc_reference: "CPC 16"
      },

      # Custo dos Produtos Vendidos
      {
        code: "4.01",
        name: "CUSTO DOS PRODUTOS VENDIDOS (CPV)",
        account_type: :cost,
        classification_level: :synthetic_subgroup,
        parent_code: "4",
        sped_code: "4.01",
        sped_description: "CPV"
      },
      {
        code: "4.01.01",
        name: "Custo dos Produtos Vendidos",
        account_type: :cost,
        classification_level: :analytical,
        parent_code: "4.01",
        sped_code: "4.01.01",
        sped_description: "CPV"
      },
      {
        code: "4.01.02",
        name: "Matérias-Primas Aplicadas",
        account_type: :cost,
        classification_level: :analytical,
        parent_code: "4.01",
        sped_code: "4.01.02",
        sped_description: "Matérias-Primas"
      },
      {
        code: "4.01.03",
        name: "Mão de Obra Direta",
        account_type: :cost,
        classification_level: :analytical,
        parent_code: "4.01",
        sped_code: "4.01.03",
        sped_description: "MOD"
      },
      {
        code: "4.01.04",
        name: "Custos Indiretos de Fabricação",
        account_type: :cost,
        classification_level: :analytical,
        parent_code: "4.01",
        sped_code: "4.01.04",
        sped_description: "CIF"
      },
      {
        code: "4.01.05",
        name: "Depreciação - Área de Produção",
        account_type: :cost,
        classification_level: :analytical,
        parent_code: "4.01",
        sped_code: "4.01.05",
        sped_description: "Depreciação Produção"
      },

      # Custo das Mercadorias Vendidas
      {
        code: "4.02",
        name: "CUSTO DAS MERCADORIAS VENDIDAS (CMV)",
        account_type: :cost,
        classification_level: :synthetic_subgroup,
        parent_code: "4",
        sped_code: "4.02",
        sped_description: "CMV"
      },
      {
        code: "4.02.01",
        name: "Custo das Mercadorias Vendidas",
        account_type: :cost,
        classification_level: :analytical,
        parent_code: "4.02",
        sped_code: "4.02.01",
        sped_description: "CMV"
      },

      # Custo dos Serviços Prestados
      {
        code: "4.03",
        name: "CUSTO DOS SERVIÇOS PRESTADOS (CSP)",
        account_type: :cost,
        classification_level: :synthetic_subgroup,
        parent_code: "4",
        sped_code: "4.03",
        sped_description: "CSP"
      },
      {
        code: "4.03.01",
        name: "Custo dos Serviços Prestados",
        account_type: :cost,
        classification_level: :analytical,
        parent_code: "4.03",
        sped_code: "4.03.01",
        sped_description: "CSP"
      },
      {
        code: "4.03.02",
        name: "Mão de Obra - Serviços",
        account_type: :cost,
        classification_level: :analytical,
        parent_code: "4.03",
        sped_code: "4.03.02",
        sped_description: "MOD Serviços"
      },
      {
        code: "4.03.03",
        name: "Materiais Aplicados - Serviços",
        account_type: :cost,
        classification_level: :analytical,
        parent_code: "4.03",
        sped_code: "4.03.03",
        sped_description: "Materiais Serviços"
      },

      # ============================================
      # 5 - DESPESAS (Expenses)
      # ============================================
      {
        code: "5",
        name: "DESPESAS",
        account_type: :expense,
        classification_level: :synthetic_group,
        sped_code: "5",
        sped_description: "Despesas",
        cpc_reference: "CPC 26"
      },

      # Despesas Operacionais
      {
        code: "5.01",
        name: "DESPESAS OPERACIONAIS",
        account_type: :expense,
        classification_level: :synthetic_subgroup,
        parent_code: "5",
        sped_code: "5.01",
        sped_description: "Despesas Operacionais"
      },

      # Despesas Administrativas
      {
        code: "5.01.01",
        name: "DESPESAS ADMINISTRATIVAS",
        account_type: :expense,
        classification_level: :synthetic_subgroup,
        parent_code: "5.01",
        sped_code: "5.01.01",
        sped_description: "Despesas Administrativas"
      },
      {
        code: "5.01.01.001",
        name: "Salários e Ordenados - Administrativo",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.01",
        sped_description: "Salários Admin"
      },
      {
        code: "5.01.01.002",
        name: "Encargos Sociais - Administrativo",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.02",
        sped_description: "Encargos Admin"
      },
      {
        code: "5.01.01.003",
        name: "Férias e 13º Salário - Administrativo",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.03",
        sped_description: "Férias 13º Admin"
      },
      {
        code: "5.01.01.004",
        name: "Benefícios a Empregados - Administrativo",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.04",
        sped_description: "Benefícios Admin"
      },
      {
        code: "5.01.01.005",
        name: "Pró-Labore",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.05",
        sped_description: "Pró-Labore"
      },
      {
        code: "5.01.01.006",
        name: "Aluguéis e Condomínios",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.06",
        sped_description: "Aluguéis"
      },
      {
        code: "5.01.01.007",
        name: "Energia Elétrica",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.07",
        sped_description: "Energia"
      },
      {
        code: "5.01.01.008",
        name: "Água e Esgoto",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.08",
        sped_description: "Água"
      },
      {
        code: "5.01.01.009",
        name: "Telefone e Internet",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.09",
        sped_description: "Telefone Internet"
      },
      {
        code: "5.01.01.010",
        name: "Material de Escritório",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.10",
        sped_description: "Material Escritório"
      },
      {
        code: "5.01.01.011",
        name: "Material de Limpeza e Higiene",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.11",
        sped_description: "Material Limpeza"
      },
      {
        code: "5.01.01.012",
        name: "Serviços de Terceiros - PJ",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.12",
        sped_description: "Serviços PJ"
      },
      {
        code: "5.01.01.013",
        name: "Serviços de Terceiros - PF",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.13",
        sped_description: "Serviços PF"
      },
      {
        code: "5.01.01.014",
        name: "Honorários Contábeis",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.14",
        sped_description: "Honorários Contábeis"
      },
      {
        code: "5.01.01.015",
        name: "Honorários Advocatícios",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.15",
        sped_description: "Honorários Advocatícios"
      },
      {
        code: "5.01.01.016",
        name: "Seguros",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.16",
        sped_description: "Seguros"
      },
      {
        code: "5.01.01.017",
        name: "Depreciação - Administrativo",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.17",
        sped_description: "Depreciação Admin"
      },
      {
        code: "5.01.01.018",
        name: "Amortização - Administrativo",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.18",
        sped_description: "Amortização Admin"
      },
      {
        code: "5.01.01.019",
        name: "Manutenção e Reparos",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.19",
        sped_description: "Manutenção"
      },
      {
        code: "5.01.01.020",
        name: "Despesas com Viagens",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.20",
        sped_description: "Viagens"
      },
      {
        code: "5.01.01.021",
        name: "Despesas com Veículos",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.21",
        sped_description: "Veículos"
      },
      {
        code: "5.01.01.022",
        name: "Despesas Bancárias",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.22",
        sped_description: "Despesas Bancárias"
      },
      {
        code: "5.01.01.023",
        name: "Taxas e Emolumentos",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.23",
        sped_description: "Taxas"
      },
      {
        code: "5.01.01.024",
        name: "Contribuições e Doações",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.24",
        sped_description: "Contribuições"
      },
      {
        code: "5.01.01.025",
        name: "Treinamento e Capacitação",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.25",
        sped_description: "Treinamento"
      },
      {
        code: "5.01.01.099",
        name: "Outras Despesas Administrativas",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.01",
        sped_code: "5.01.01.99",
        sped_description: "Outras Admin"
      },

      # Despesas Comerciais
      {
        code: "5.01.02",
        name: "DESPESAS COMERCIAIS",
        account_type: :expense,
        classification_level: :synthetic_subgroup,
        parent_code: "5.01",
        sped_code: "5.01.02",
        sped_description: "Despesas Comerciais"
      },
      {
        code: "5.01.02.001",
        name: "Salários e Ordenados - Comercial",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.02",
        sped_code: "5.01.02.01",
        sped_description: "Salários Comercial"
      },
      {
        code: "5.01.02.002",
        name: "Encargos Sociais - Comercial",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.02",
        sped_code: "5.01.02.02",
        sped_description: "Encargos Comercial"
      },
      {
        code: "5.01.02.003",
        name: "Comissões sobre Vendas",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.02",
        sped_code: "5.01.02.03",
        sped_description: "Comissões"
      },
      {
        code: "5.01.02.004",
        name: "Propaganda e Publicidade",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.02",
        sped_code: "5.01.02.04",
        sped_description: "Propaganda"
      },
      {
        code: "5.01.02.005",
        name: "Fretes sobre Vendas",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.02",
        sped_code: "5.01.02.05",
        sped_description: "Fretes Vendas"
      },
      {
        code: "5.01.02.006",
        name: "Despesas com Cobrança",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.02",
        sped_code: "5.01.02.06",
        sped_description: "Cobrança"
      },
      {
        code: "5.01.02.007",
        name: "Provisão para Créditos de Liquidação Duvidosa",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.02",
        sped_code: "5.01.02.07",
        sped_description: "PCLD"
      },
      {
        code: "5.01.02.008",
        name: "Brindes e Amostras",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.02",
        sped_code: "5.01.02.08",
        sped_description: "Brindes"
      },
      {
        code: "5.01.02.099",
        name: "Outras Despesas Comerciais",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.01.02",
        sped_code: "5.01.02.99",
        sped_description: "Outras Comerciais"
      },

      # Despesas Financeiras
      {
        code: "5.02",
        name: "DESPESAS FINANCEIRAS",
        account_type: :expense,
        classification_level: :synthetic_subgroup,
        parent_code: "5",
        sped_code: "5.02",
        sped_description: "Despesas Financeiras"
      },
      {
        code: "5.02.01",
        name: "Juros Passivos",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.02",
        sped_code: "5.02.01",
        sped_description: "Juros Passivos"
      },
      {
        code: "5.02.02",
        name: "Descontos Concedidos",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.02",
        sped_code: "5.02.02",
        sped_description: "Descontos Concedidos"
      },
      {
        code: "5.02.03",
        name: "Variações Monetárias Passivas",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.02",
        sped_code: "5.02.03",
        sped_description: "Variações Monetárias"
      },
      {
        code: "5.02.04",
        name: "Variações Cambiais Passivas",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.02",
        sped_code: "5.02.04",
        sped_description: "Variações Cambiais"
      },
      {
        code: "5.02.05",
        name: "IOF",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.02",
        sped_code: "5.02.05",
        sped_description: "IOF"
      },
      {
        code: "5.02.06",
        name: "Tarifas Bancárias",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.02",
        sped_code: "5.02.06",
        sped_description: "Tarifas Bancárias"
      },
      {
        code: "5.02.07",
        name: "Multas e Juros de Mora",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.02",
        sped_code: "5.02.07",
        sped_description: "Multas Juros"
      },
      {
        code: "5.02.99",
        name: "Outras Despesas Financeiras",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.02",
        sped_code: "5.02.99",
        sped_description: "Outras Financeiras"
      },

      # Despesas Tributárias
      {
        code: "5.03",
        name: "DESPESAS TRIBUTÁRIAS",
        account_type: :expense,
        classification_level: :synthetic_subgroup,
        parent_code: "5",
        sped_code: "5.03",
        sped_description: "Despesas Tributárias"
      },
      {
        code: "5.03.01",
        name: "IPTU",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.03",
        sped_code: "5.03.01",
        sped_description: "IPTU"
      },
      {
        code: "5.03.02",
        name: "IPVA",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.03",
        sped_code: "5.03.02",
        sped_description: "IPVA"
      },
      {
        code: "5.03.03",
        name: "Taxa de Licenciamento",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.03",
        sped_code: "5.03.03",
        sped_description: "Taxa Licenciamento"
      },
      {
        code: "5.03.04",
        name: "Multas Fiscais Dedutíveis",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.03",
        sped_code: "5.03.04",
        sped_description: "Multas Fiscais"
      },
      {
        code: "5.03.05",
        name: "Outras Taxas e Contribuições",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.03",
        sped_code: "5.03.05",
        sped_description: "Outras Taxas"
      },

      # Outras Despesas Operacionais
      {
        code: "5.04",
        name: "OUTRAS DESPESAS OPERACIONAIS",
        account_type: :expense,
        classification_level: :synthetic_subgroup,
        parent_code: "5",
        sped_code: "5.04",
        sped_description: "Outras Despesas Operacionais"
      },
      {
        code: "5.04.01",
        name: "Despesa de Equivalência Patrimonial",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.04",
        sped_code: "5.04.01",
        sped_description: "Equivalência Patrimonial"
      },
      {
        code: "5.04.02",
        name: "Perdas em Investimentos",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.04",
        sped_code: "5.04.02",
        sped_description: "Perdas Investimentos"
      },
      {
        code: "5.04.03",
        name: "Perdas por Impairment",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.04",
        sped_code: "5.04.03",
        sped_description: "Impairment"
      },
      {
        code: "5.04.99",
        name: "Outras Despesas Operacionais",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.04",
        sped_code: "5.04.99",
        sped_description: "Outras Operacionais"
      },

      # Despesas Não Operacionais
      {
        code: "5.05",
        name: "DESPESAS NÃO OPERACIONAIS",
        account_type: :expense,
        classification_level: :synthetic_subgroup,
        parent_code: "5",
        sped_code: "5.05",
        sped_description: "Despesas Não Operacionais"
      },
      {
        code: "5.05.01",
        name: "Perdas de Capital na Alienação de Ativos",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.05",
        sped_code: "5.05.01",
        sped_description: "Perdas de Capital"
      },
      {
        code: "5.05.02",
        name: "Outras Despesas Não Operacionais",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.05",
        sped_code: "5.05.02",
        sped_description: "Outras Não Operacionais"
      },

      # Provisão para IRPJ/CSLL
      {
        code: "5.06",
        name: "PROVISÃO PARA IRPJ E CSLL",
        account_type: :expense,
        classification_level: :synthetic_subgroup,
        parent_code: "5",
        sped_code: "5.06",
        sped_description: "Provisão IRPJ/CSLL"
      },
      {
        code: "5.06.01",
        name: "Provisão para IRPJ",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.06",
        sped_code: "5.06.01",
        sped_description: "Provisão IRPJ"
      },
      {
        code: "5.06.02",
        name: "Provisão para CSLL",
        account_type: :expense,
        classification_level: :analytical,
        parent_code: "5.06",
        sped_code: "5.06.02",
        sped_description: "Provisão CSLL"
      }
    ].freeze

    class << self
      def seed_for_company(company)
        puts "  Seeding chart of accounts for company: #{company.name}"

        account_cache = {}

        ACCOUNTS.each do |account_data|
          parent = account_data[:parent_code] ? account_cache[account_data[:parent_code]] : nil

          account = company.accounts.find_or_initialize_by(code: account_data[:code])
          account.assign_attributes(
            name: account_data[:name],
            account_type: account_data[:account_type],
            classification_level: account_data[:classification_level],
            parent: parent,
            sped_code: account_data[:sped_code],
            sped_description: account_data[:sped_description],
            cpc_reference: account_data[:cpc_reference],
            system_account: account_data[:system_account] || false,
            active: true
          )

          if account.save
            account_cache[account.code] = account
          else
            puts "    ERROR: Could not create account #{account.code} - #{account.name}: #{account.errors.full_messages.join(', ')}"
          end
        end

        puts "  Created #{company.accounts.count} accounts"
      end

      def seed_all
        Company.find_each do |company|
          seed_for_company(company)
        end
      end
    end
  end
end
