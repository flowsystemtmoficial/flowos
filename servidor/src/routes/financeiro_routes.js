// ============================================================
// financeiro_routes.js — Financeiro APP (organização financeira: saídas)
// Emulação estilo Convex (path-based) sobre PostgreSQL (tabelas fin_*)
// Tenant = usuário logado (e-mail do JWT compartilhado do FlowOS).
// ============================================================
import { financeiroPool } from '../db_financeiro.js';
import { toConvex, getUserEmailFromRequest } from './convex_emu_core.js';
import { gerarWidgetKey, validarWidgetKey } from './alinhamento_identidade_routes.js';

// ── Bootstrap de schema (idempotente, mesmo padrão do auto_*/fit_*) ───────────
const schemaReady = (async () => {
  try {
    await financeiroPool.query(`
      CREATE TABLE IF NOT EXISTS fin_expenses (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        descricao VARCHAR(255) NOT NULL,
        categoria VARCHAR(100) NOT NULL DEFAULT 'Outros',
        tipo_valor VARCHAR(20) NOT NULL DEFAULT 'fixo',
        valor_mensal NUMERIC(12,2) NOT NULL DEFAULT 0,
        valor_status VARCHAR(20) NOT NULL DEFAULT 'confirmado',
        recorrencia VARCHAR(20) NOT NULL DEFAULT 'mensal',
        frequencia INTEGER NOT NULL DEFAULT 1,
        parcelado BOOLEAN NOT NULL DEFAULT FALSE,
        total_parcelas INTEGER,
        parcelas_pagas_iniciais INTEGER NOT NULL DEFAULT 0,
        data_vencimento DATE NOT NULL,
        proximo_vencimento DATE,
        incluso_cartao BOOLEAN NOT NULL DEFAULT FALSE,
        cartao_nome VARCHAR(100),
        boleto_storage_id VARCHAR(255),
        boleto_nome VARCHAR(255),
        observacoes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_fin_expenses_owner ON fin_expenses(owner_email);

      CREATE TABLE IF NOT EXISTS fin_expense_payments (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        expense_id UUID NOT NULL REFERENCES fin_expenses(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        valor NUMERIC(12,2) NOT NULL,
        pago_em DATE NOT NULL,
        competencia DATE NOT NULL,
        parcela_numero INTEGER,
        observacao TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_fin_payments_expense ON fin_expense_payments(expense_id);
      CREATE INDEX IF NOT EXISTS idx_fin_payments_owner ON fin_expense_payments(owner_email, pago_em);

      CREATE TABLE IF NOT EXISTS fin_expense_events (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        expense_id UUID NOT NULL REFERENCES fin_expenses(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        tipo VARCHAR(30) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        detalhe TEXT,
        valor NUMERIC(12,2),
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_fin_events_expense ON fin_expense_events(expense_id, created_at);

      CREATE TABLE IF NOT EXISTS fin_incomes (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        descricao VARCHAR(255) NOT NULL,
        categoria VARCHAR(100) NOT NULL DEFAULT 'Outros',
        valor NUMERIC(12,2) NOT NULL DEFAULT 0,
        data DATE NOT NULL DEFAULT CURRENT_DATE,
        recebido BOOLEAN NOT NULL DEFAULT TRUE,
        recorrencia VARCHAR(20) NOT NULL DEFAULT 'unica',
        observacoes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_fin_incomes_owner ON fin_incomes(owner_email, data);

      -- Categorias Principais com Felicidade, Significado, Tipo e Orçamentos
      CREATE TABLE IF NOT EXISTS fin_categorias (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(100) NOT NULL,
        icone VARCHAR(50) DEFAULT 'category',
        cor VARCHAR(50) DEFAULT '#8B5CF6',
        tipo VARCHAR(50) NOT NULL DEFAULT 'variavel',
        felicidade INTEGER NOT NULL DEFAULT 8,
        significado INTEGER NOT NULL DEFAULT 8,
        orcamento_mensal NUMERIC(12,2) NOT NULL DEFAULT 0,
        orcamento_maximo NUMERIC(12,2) NOT NULL DEFAULT 0,
        ordem INTEGER NOT NULL DEFAULT 0,
        ativo BOOLEAN NOT NULL DEFAULT TRUE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_fin_cat_owner ON fin_categorias(owner_email, ordem);

      -- Subcategorias filhas com métricas independentes
      CREATE TABLE IF NOT EXISTS fin_subcategorias (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        categoria_id UUID NOT NULL REFERENCES fin_categorias(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(100) NOT NULL,
        tipo VARCHAR(50) NOT NULL DEFAULT 'variavel',
        felicidade INTEGER NOT NULL DEFAULT 8,
        significado INTEGER NOT NULL DEFAULT 8,
        orcamento_mensal NUMERIC(12,2) NOT NULL DEFAULT 0,
        orcamento_maximo NUMERIC(12,2) NOT NULL DEFAULT 0,
        ordem INTEGER NOT NULL DEFAULT 0,
        ativo BOOLEAN NOT NULL DEFAULT TRUE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_fin_subcat_parent ON fin_subcategorias(categoria_id, ordem);
      CREATE INDEX IF NOT EXISTS idx_fin_subcat_owner ON fin_subcategorias(owner_email);

      -- Enriquecimento de fin_expenses com subcategoria e campos Notion DB
      ALTER TABLE fin_expenses ADD COLUMN IF NOT EXISTS categoria_id UUID;
      ALTER TABLE fin_expenses ADD COLUMN IF NOT EXISTS subcategoria_id UUID;
      ALTER TABLE fin_expenses ADD COLUMN IF NOT EXISTS subcategoria VARCHAR(100);
      ALTER TABLE fin_expenses ADD COLUMN IF NOT EXISTS gasto_investimento VARCHAR(20) DEFAULT 'gasto';
      ALTER TABLE fin_expenses ADD COLUMN IF NOT EXISTS forma_pagamento VARCHAR(50) DEFAULT 'pix';
      ALTER TABLE fin_expenses ADD COLUMN IF NOT EXISTS saiu_da_conta BOOLEAN DEFAULT FALSE;
      ALTER TABLE fin_expenses ADD COLUMN IF NOT EXISTS lifestyle_atual VARCHAR(50) DEFAULT 'essencial';
      ALTER TABLE fin_expenses ADD COLUMN IF NOT EXISTS planejamento_id UUID;
      ALTER TABLE fin_expenses ADD COLUMN IF NOT EXISTS planejamento_tipo VARCHAR(20);
      ALTER TABLE fin_expenses ADD COLUMN IF NOT EXISTS planejamento_titulo VARCHAR(255);
      ALTER TABLE fin_expenses ADD COLUMN IF NOT EXISTS significado INTEGER DEFAULT 8;
      ALTER TABLE fin_expenses ADD COLUMN IF NOT EXISTS docs_storage_id VARCHAR(255);
      ALTER TABLE fin_expenses ADD COLUMN IF NOT EXISTS docs_nome VARCHAR(255);
      ALTER TABLE fin_expenses ADD COLUMN IF NOT EXISTS valor_parcela NUMERIC(12,2);

      -- Enriquecimento de fin_incomes com campos Notion DB
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS categoria_id UUID;
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS subcategoria_id UUID;
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS subcategoria VARCHAR(100);
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS tipo VARCHAR(50) DEFAULT 'fixo';
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS entrou_na_conta BOOLEAN DEFAULT FALSE;
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS forma_pagamento VARCHAR(50) DEFAULT 'pix';
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS lifestyle_atual VARCHAR(50) DEFAULT 'estrategico';
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS planejamento_id UUID;
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS planejamento_tipo VARCHAR(20);
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS planejamento_titulo VARCHAR(255);
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS significado INTEGER DEFAULT 8;
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS docs_storage_id VARCHAR(255);
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS docs_nome VARCHAR(255);
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS conta_id UUID;
      ALTER TABLE fin_incomes ADD COLUMN IF NOT EXISTS conta_nome VARCHAR(150);

      -- Tabela fin_investments dedicada para aportes e patrimônio
      CREATE TABLE IF NOT EXISTS fin_investments (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        descricao VARCHAR(255) NOT NULL,
        categoria VARCHAR(100) NOT NULL DEFAULT 'Investimentos',
        categoria_id UUID,
        subcategoria VARCHAR(100) NOT NULL DEFAULT 'Meta',
        subcategoria_id UUID,
        tipo VARCHAR(50) NOT NULL DEFAULT 'investimento',
        valor NUMERIC(12,2) NOT NULL DEFAULT 0,
        data DATE NOT NULL DEFAULT CURRENT_DATE,
        data_vencimento DATE,
        investido_na_conta BOOLEAN NOT NULL DEFAULT FALSE,
        saiu_da_conta BOOLEAN NOT NULL DEFAULT FALSE,
        forma_pagamento VARCHAR(50) NOT NULL DEFAULT 'pix',
        lifestyle_atual VARCHAR(50) NOT NULL DEFAULT 'estrategico',
        instituicao VARCHAR(100),
        planejamento_id UUID,
        planejamento_tipo VARCHAR(20),
        planejamento_titulo VARCHAR(255),
        significado INTEGER NOT NULL DEFAULT 10,
        recorrencia VARCHAR(20) NOT NULL DEFAULT 'mensal',
        docs_storage_id VARCHAR(255),
        docs_nome VARCHAR(255),
        observacoes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_fin_investments_owner ON fin_investments(owner_email, data);

      -- Tabela fin_planejamentos dedicada para Planejamento Financeiro / Desejos & Metas (Notion DB)
      CREATE TABLE IF NOT EXISTS fin_planejamentos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        desejo_principal VARCHAR(255) NOT NULL,
        tipo VARCHAR(50) NOT NULL DEFAULT 'compra',
        prioridade VARCHAR(30) NOT NULL DEFAULT 'media',
        expectativa DATE,
        janela_oportunidade VARCHAR(150),
        valor NUMERIC(12,2) NOT NULL DEFAULT 0,
        total_economizado NUMERIC(12,2) NOT NULL DEFAULT 0,
        investimento NUMERIC(12,2) NOT NULL DEFAULT 0,
        total_parcelas INTEGER NOT NULL DEFAULT 1,
        significado INTEGER NOT NULL DEFAULT 8,
        objetivo VARCHAR(255),
        opcoes TEXT,
        observacoes TEXT,
        url TEXT,
        link TEXT,
        concluido BOOLEAN NOT NULL DEFAULT FALSE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_fin_planejamentos_owner ON fin_planejamentos(owner_email, concluido, prioridade);

      -- Tabela fin_contas dedicada para Contas Bancárias (Notion DB)
      CREATE TABLE IF NOT EXISTS fin_contas (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(100) NOT NULL,
        ativa BOOLEAN NOT NULL DEFAULT TRUE,
        saldo_atual NUMERIC(12,2) NOT NULL DEFAULT 0,
        credito_disponivel NUMERIC(12,2) NOT NULL DEFAULT 0,
        investido_na_conta NUMERIC(12,2) NOT NULL DEFAULT 0,
        icone VARCHAR(50) DEFAULT 'account_balance',
        cor VARCHAR(30) DEFAULT '#8B5CF6',
        instituicao VARCHAR(100),
        tipo_conta VARCHAR(50) DEFAULT 'corrente',
        observacoes TEXT,
        ordem INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_fin_contas_owner ON fin_contas(owner_email, ativa, ordem);

      -- Ativos Geradores de Caixa (FIIs, Dividendos, Renda Fixa/Tesouro, Royalties, Negócios Automatizados)
      CREATE TABLE IF NOT EXISTS fin_ativos_caixa (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(255) NOT NULL,
        categoria VARCHAR(60) NOT NULL DEFAULT 'fundos_imobiliarios',
        valor_investido NUMERIC(14,2) NOT NULL DEFAULT 0,
        renda_mensal NUMERIC(14,2) NOT NULL DEFAULT 0,
        taxa_anual_pct NUMERIC(7,2) NOT NULL DEFAULT 0,
        instituicao VARCHAR(120),
        observacoes TEXT,
        ativo BOOLEAN NOT NULL DEFAULT TRUE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_fin_ativos_caixa_owner ON fin_ativos_caixa(owner_email, categoria);

      -- Rendimentos Ativos (Receitas: Big Money R$ 100k+ / Good Money R$ 10k+)
      CREATE TABLE IF NOT EXISTS fin_rendimentos_ativos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(255) NOT NULL,
        faixa VARCHAR(30) NOT NULL DEFAULT 'good_money',
        valor_mensal NUMERIC(14,2) NOT NULL DEFAULT 0,
        potencial_mensal NUMERIC(14,2) NOT NULL DEFAULT 0,
        categoria VARCHAR(100) NOT NULL DEFAULT 'Serviço / Consultoria',
        habilidade_chave VARCHAR(255),
        status VARCHAR(30) NOT NULL DEFAULT 'ativo',
        observacoes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_fin_rendimentos_ativos_owner ON fin_rendimentos_ativos(owner_email, faixa);
    `);
    console.log('[Financeiro] Schema fin_* pronto (incluindo categorias, investimentos, planejamentos e contas bancárias).');
  } catch (err) {
    console.error('[Financeiro] Erro ao criar schema:', err.message);
  }
})();

// ── Constantes ────────────────────────────────────────────────────────────────

const RECORRENCIAS = ['unica', 'diaria', 'semanal', 'mensal', 'anual'];
const TIPOS_VALOR = ['fixo', 'variavel'];
const VALOR_STATUS = ['confirmado', 'estimado'];

// DATE vira texto 'YYYY-MM-DD' no SELECT para não sofrer conversão de fuso no pg/toConvex.
const EXPENSE_COLS = `
  id, descricao, categoria, categoria_id, subcategoria, subcategoria_id, tipo_valor, valor_mensal::float8 AS valor_mensal, valor_status,
  recorrencia, frequencia, parcelado, total_parcelas, parcelas_pagas_iniciais,
  data_vencimento::text AS data_vencimento, proximo_vencimento::text AS proximo_vencimento,
  incluso_cartao, cartao_nome, boleto_storage_id, boleto_nome, observacoes,
  gasto_investimento, forma_pagamento, saiu_da_conta, lifestyle_atual, planejamento_id, planejamento_tipo, planejamento_titulo,
  significado, docs_storage_id, docs_nome, valor_parcela::float8 AS valor_parcela,
  created_at, updated_at`;

export const DEFAULT_CATEGORIAS = [
  {
    nome: 'Lar',
    icone: 'home',
    cor: '#3B82F6',
    tipo: 'fixo',
    felicidade: 8,
    significado: 9,
    orcamentoMensal: 0,
    orcamentoMaximo: 0,
    subcategorias: ['Aluguel', 'Condomínio', 'IPTU', 'Itens de Casa', 'Manutenção de Casa']
  },
  {
    nome: 'Alimentação',
    icone: 'restaurant',
    cor: '#10B981',
    tipo: 'fixo',
    felicidade: 8,
    significado: 8,
    orcamentoMensal: 0,
    orcamentoMaximo: 0,
    subcategorias: ['Mercado', 'Suplementos', 'iFood']
  },
  {
    nome: 'Investimentos',
    icone: 'trending_up',
    cor: '#8B5CF6',
    tipo: 'investimento',
    felicidade: 9,
    significado: 10,
    orcamentoMensal: 0,
    orcamentoMaximo: 0,
    subcategorias: ['Meta', 'Reserva de Emergência', 'Independência Financeira']
  },
  {
    nome: 'Contas e Assinaturas',
    icone: 'receipt_long',
    cor: '#F59E0B',
    tipo: 'fixo',
    felicidade: 6,
    significado: 7,
    orcamentoMensal: 0,
    orcamentoMaximo: 0,
    subcategorias: ['Internet', 'Luz', 'Água', 'Crédito Smartphone', 'Manutenção Equipamentos', 'Outros']
  },
  {
    nome: 'Bem-estar',
    icone: 'spa',
    cor: '#EC4899',
    tipo: 'desejo',
    felicidade: 9,
    significado: 8,
    orcamentoMensal: 0,
    orcamentoMaximo: 0,
    subcategorias: ['Academia', 'Cortar o cabelo', 'Cuidados Pessoais', 'Outros']
  },
  {
    nome: 'Momentos Significativos',
    icone: 'celebration',
    cor: '#EF4444',
    tipo: 'desejo',
    felicidade: 10,
    significado: 9,
    orcamentoMensal: 0,
    orcamentoMaximo: 0,
    subcategorias: ['Restaurantes', 'Viagens', 'Experiências', 'Item Significativo']
  },
  {
    nome: 'Transportes',
    icone: 'directions_car',
    cor: '#06B6D4',
    tipo: 'variavel',
    felicidade: 7,
    significado: 7,
    orcamentoMensal: 0,
    orcamentoMaximo: 0,
    subcategorias: ['Uber', 'Combustível', 'Lavagem', 'Manutenção Carro', 'IPVA', 'Multas', 'Outros']
  },
  {
    nome: 'Educação',
    icone: 'school',
    cor: '#6366F1',
    tipo: 'investimento',
    felicidade: 9,
    significado: 10,
    orcamentoMensal: 0,
    orcamentoMaximo: 0,
    subcategorias: ['Livros', 'Materiais de estudo', 'Cursos']
  }
];

async function ensureDefaultCategorias(owner) {
  const check = await financeiroPool.query(
    'SELECT COUNT(*)::int AS n FROM fin_categorias WHERE owner_email = $1',
    [owner]
  );
  if (check.rows[0].n === 0) {
    for (let i = 0; i < DEFAULT_CATEGORIAS.length; i++) {
      const c = DEFAULT_CATEGORIAS[i];
      const catRes = await financeiroPool.query(
        `INSERT INTO fin_categorias (owner_email, nome, icone, cor, tipo, felicidade, significado, orcamento_mensal, orcamento_maximo, ordem)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10) RETURNING id`,
        [owner, c.nome, c.icone, c.cor, c.tipo, c.felicidade, c.significado, c.orcamentoMensal, c.orcamentoMaximo, i]
      );
      const catId = catRes.rows[0].id;
      for (let j = 0; j < c.subcategorias.length; j++) {
        const subNome = c.subcategorias[j];
        await financeiroPool.query(
          `INSERT INTO fin_subcategorias (categoria_id, owner_email, nome, tipo, felicidade, significado, orcamento_mensal, orcamento_maximo, ordem)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
          [catId, owner, subNome, c.tipo, c.felicidade, c.significado, 0, 0, j]
        );
      }
    }
  }
}

const PAYMENT_COLS = `
  id, expense_id, valor::float8 AS valor, pago_em::text AS pago_em,
  competencia::text AS competencia, parcela_numero, observacao, created_at`;

const INCOME_COLS = `
  id, descricao, categoria, categoria_id, subcategoria, subcategoria_id, tipo,
  valor::float8 AS valor, data::text AS data, recebido, entrou_na_conta, forma_pagamento, lifestyle_atual,
  recorrencia, planejamento_id, planejamento_tipo, planejamento_titulo, significado,
  docs_storage_id, docs_nome, conta_id, conta_nome, observacoes, created_at, updated_at`;

const INVESTMENT_COLS = `
  id, descricao, categoria, categoria_id, subcategoria, subcategoria_id, tipo,
  valor::float8 AS valor, data::text AS data, data_vencimento::text AS data_vencimento,
  investido_na_conta, saiu_da_conta, forma_pagamento, lifestyle_atual, instituicao,
  planejamento_id, planejamento_tipo, planejamento_titulo, significado, recorrencia,
  docs_storage_id, docs_nome, observacoes, created_at, updated_at`;

const PLANEJAMENTO_COLS = `
  id, owner_email, desejo_principal, tipo, prioridade,
  expectativa::text AS expectativa, janela_oportunidade,
  valor::float8 AS valor, total_economizado::float8 AS total_economizado,
  investimento::float8 AS investimento, total_parcelas, significado,
  objetivo, opcoes, observacoes, url, link, concluido,
  created_at, updated_at`;

function decoratePlanejamento(row, today) {
  const c = toConvex(row);
  const valor = Number(c.valor) || 0;
  const economias = Number(c.totalEconomizado) || 0;
  const investimento = Number(c.investimento) || 0;
  const totalGuardado = round2(economias + investimento);
  const falta = Math.max(0, round2(valor - totalGuardado));
  const progresso = valor > 0 ? round2(Math.min(100, Math.max(0, (totalGuardado / valor) * 100))) : 0;
  const totalParcelas = Math.max(1, Number(c.totalParcelas) || 1);
  const valorDaParcela = round2(valor / totalParcelas);

  let mesesRestantes = 0;
  if (c.expectativa && /^\d{4}-\d{2}-\d{2}$/.test(c.expectativa)) {
    const [yExp, mExp] = c.expectativa.split('-').map(Number);
    const [yHoje, mHoje] = today.split('-').map(Number);
    mesesRestantes = Math.max(0, (yExp - yHoje) * 12 + (mExp - mHoje));
  }

  const mesesDiv = Math.max(1, mesesRestantes);
  const reservaMensalNecessaria = falta > 0 ? round2(falta / mesesDiv) : 0;

  let infoEconomias = '';
  if (c.concluido) {
    infoEconomias = '✅ Meta Conquistada!';
  } else if (falta <= 0) {
    infoEconomias = '🎉 100% Economizado! Pronto para compra.';
  } else if (mesesRestantes > 0) {
    infoEconomias = `🎯 Falta R$ ${falta.toFixed(2)} (${progresso}% • Guarde R$ ${reservaMensalNecessaria.toFixed(2)}/mês por ${mesesRestantes} meses)`;
  } else {
    infoEconomias = `🎯 Falta R$ ${falta.toFixed(2)} (${progresso}% atingido)`;
  }

  return {
    ...c,
    economias,
    totalEconomizado: economias,
    investimento,
    progresso,
    mesesRestantes,
    reservaMensalNecessaria,
    valorDaParcela,
    infoEconomias,
    falta,
  };
}

const CONTA_COLS = `
  id, owner_email, nome, ativa, saldo_atual::float8 AS saldo_atual,
  credito_disponivel::float8 AS credito_disponivel,
  investido_na_conta::float8 AS investido_na_conta,
  icone, cor, instituicao, tipo_conta, observacoes, ordem,
  created_at, updated_at`;

export const DEFAULT_CONTAS = [
  { nome: 'Nubank', cor: '#8B5CF6', icone: 'credit_card', saldoAtual: 0, creditoDisponivel: 0, investidoNaConta: 0 },
  { nome: 'Banco Inter', cor: '#F97316', icone: 'account_balance', saldoAtual: 0, creditoDisponivel: 0, investidoNaConta: 0 },
];

async function ensureDefaultContas(owner) {
  const check = await financeiroPool.query(
    'SELECT COUNT(*)::int AS n FROM fin_contas WHERE owner_email = $1',
    [owner]
  );
  if (check.rows[0].n === 0) {
    for (let i = 0; i < DEFAULT_CONTAS.length; i++) {
      const c = DEFAULT_CONTAS[i];
      await financeiroPool.query(
        `INSERT INTO fin_contas (owner_email, nome, cor, icone, saldo_atual, credito_disponivel, investido_na_conta, ordem)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
        [owner, c.nome, c.cor, c.icone, c.saldoAtual, c.creditoDisponivel, c.investidoNaConta, i]
      );
    }
  }
}

function decorateConta(row, entradasMesMap = new Map(), saidasMesMap = new Map(), investMesMap = new Map()) {
  const c = toConvex(row);
  const key = (c.nome || '').trim().toLowerCase();
  const saldoDaConta = Number(c.saldoAtual) || 0;
  const creditoDisponivel = Number(c.creditoDisponivel) || 0;
  const investidoNaConta = Number(c.investidoNaConta) || 0;

  const entrada = entradasMesMap.get(key) || 0;
  const saidas = saidasMesMap.get(key) || 0;
  const investimento = investMesMap.get(key) || 0;

  // Info Conta (Notion DB format: resumo inteligente da conta)
  const infoConta = `💳 Saldo: R$ ${saldoDaConta.toFixed(2)} • 🟢 Entradas: R$ ${entrada.toFixed(2)} • ⛔ Saídas: R$ ${saidas.toFixed(2)} • 🔒 Investido: R$ ${investidoNaConta.toFixed(2)}`;

  return {
    ...c,
    saldoDaConta,
    creditoDisponivel,
    investidoNaConta,
    entrada,
    saidas,
    investimento,
    infoConta,
  };
}

// ── Helpers de data (strings YYYY-MM-DD, calendário em America/Sao_Paulo) ─────

function todayStr() {
  return new Date().toLocaleDateString('en-CA', { timeZone: 'America/Sao_Paulo' });
}

function parseDate(str) {
  const [y, m, d] = str.split('-').map(Number);
  return { y, m, d };
}

function fmtDate(y, m, d) {
  return `${y}-${String(m).padStart(2, '0')}-${String(d).padStart(2, '0')}`;
}

function daysInMonth(y, m) {
  return new Date(Date.UTC(y, m, 0)).getUTCDate();
}

function addDays(str, days) {
  const { y, m, d } = parseDate(str);
  const dt = new Date(Date.UTC(y, m - 1, d + days));
  return dt.toISOString().slice(0, 10);
}

// Soma meses mantendo o dia âncora (ex.: vencimento dia 31 → 28/29 em fevereiro → volta a 31 em março).
function addMonths(str, months, anchorDay) {
  const { y, m } = parseDate(str);
  const total = (y * 12 + (m - 1)) + months;
  const ny = Math.floor(total / 12);
  const nm = (total % 12) + 1;
  return fmtDate(ny, nm, Math.min(anchorDay, daysInMonth(ny, nm)));
}

// Avança (direction = 1) ou recua (direction = -1) um ciclo da recorrência.
function shiftPeriod(str, recorrencia, frequencia, anchorDay, direction = 1) {
  const f = Math.max(1, frequencia || 1) * direction;
  switch (recorrencia) {
    case 'diaria': return addDays(str, f);
    case 'semanal': return addDays(str, 7 * f);
    case 'anual': return addMonths(str, 12 * f, anchorDay);
    case 'mensal': return addMonths(str, f, anchorDay);
    default: return null;
  }
}

function diffDays(fromStr, toStr) {
  const a = parseDate(fromStr);
  const b = parseDate(toStr);
  return Math.round((Date.UTC(b.y, b.m - 1, b.d) - Date.UTC(a.y, a.m - 1, a.d)) / 86400000);
}

function sameMonth(a, b) {
  return !!a && !!b && a.slice(0, 7) === b.slice(0, 7);
}

function endOfMonth(str) {
  const { y, m } = parseDate(str);
  return fmtDate(y, m, daysInMonth(y, m));
}

function round2(n) {
  return Math.round((Number(n) || 0) * 100) / 100;
}

// Valor equivalente mensal de uma saída recorrente ou avulsa (para o "compromisso do mês").
function monthlyEquivalent(row) {
  const f = Math.max(1, row.frequencia || 1);
  const valor = Number(row.valor_mensal) || 0;
  switch (row.recorrencia) {
    case 'diaria': return (valor * 30) / f;
    case 'semanal': return (valor * 52) / 12 / f;
    case 'mensal': return valor / f;
    case 'anual': return valor / (12 * f);
    case 'unica': return valor;
    default: return valor;
  }
}

function httpError(message, statusCode = 400) {
  const err = new Error(message);
  err.statusCode = statusCode;
  return err;
}

async function requireOwner(req) {
  await schemaReady;
  const email = await getUserEmailFromRequest(req);
  if (!email) throw httpError('Não autorizado.', 401);
  return email.toLowerCase();
}

// ── Campos derivados (itens 2, 7, 10, 11, 15–19 da especificação) ─────────────

function decorate(row, stats, today) {
  const pagamentos = stats?.pagamentos || 0;
  const valor = Number(row.valor_mensal) || 0;
  const totalParcelas = row.parcelado ? (row.total_parcelas || 0) : null;
  const parcelasPagas = row.parcelado ? (row.parcelas_pagas_iniciais || 0) + pagamentos : null;
  const pagoEsteMes = !!stats?.pago_este_mes;

  const quitado =
    (row.parcelado && totalParcelas > 0 && parcelasPagas >= totalParcelas) ||
    (!row.parcelado && row.recorrencia === 'unica' && pagamentos > 0);

  const proximo = quitado ? null : row.proximo_vencimento;
  const diasParaVencimento = proximo ? diffDays(today, proximo) : null;

  let statusPagamento;
  if (quitado) statusPagamento = 'quitado';
  else if (proximo && diasParaVencimento < 0) statusPagamento = 'atrasado';
  else if (pagoEsteMes) statusPagamento = 'pago';
  else if (diasParaVencimento === 0) statusPagamento = 'vence_hoje';
  else statusPagamento = 'pendente';

  let progressoStatus = null;
  let parcelasPagasPct = null;
  let valorTotal = null;
  let totalAPagar;
  if (row.parcelado) {
    parcelasPagasPct = totalParcelas > 0 ? round2((Math.min(parcelasPagas, totalParcelas) / totalParcelas) * 100) : 0;
    valorTotal = round2(totalParcelas * valor);
    totalAPagar = round2(Math.max(totalParcelas - parcelasPagas, 0) * valor);
    if (quitado) progressoStatus = 'quitado';
    else if (parcelasPagas === 0) progressoStatus = 'nao_iniciado';
    else if (parcelasPagasPct >= 75) progressoStatus = 'reta_final';
    else progressoStatus = 'em_andamento';
  } else {
    totalAPagar = quitado || pagoEsteMes ? 0 : round2(valor);
  }

  const dueThisMonth = !quitado && !!proximo && proximo <= endOfMonth(today);

  return {
    ...toConvex({ ...row, proximo_vencimento: proximo }),
    parcelasPagas,
    totalParcelas,
    parcelasRestantes: row.parcelado ? Math.max(totalParcelas - parcelasPagas, 0) : null,
    parcelasPagasPct,
    progressoStatus,
    valorTotal,
    totalAPagar,
    totalPago: round2(stats?.total_pago || 0),
    ultimoPagamento: stats?.ultimo_pagamento || null,
    pagoEsteMes,
    statusPagamento,
    diasParaVencimento,
    venceEsteMes: dueThisMonth,
    valorMensalEquivalente: quitado ? 0 : round2(monthlyEquivalent(row)),
    custoAnual: row.recorrencia === 'unica' || row.parcelado ? null : round2(monthlyEquivalent(row) * 12),
    quitado,
  };
}

async function loadStats(owner, today, expenseId = null) {
  const params = [owner, today];
  let filter = '';
  if (expenseId) {
    params.push(expenseId);
    filter = 'AND expense_id = $3';
  }
  const res = await financeiroPool.query(
    `SELECT expense_id,
            COUNT(*)::int AS pagamentos,
            MAX(pago_em)::text AS ultimo_pagamento,
            SUM(valor)::float8 AS total_pago,
            BOOL_OR(date_trunc('month', competencia) = date_trunc('month', $2::date)) AS pago_este_mes
       FROM fin_expense_payments
      WHERE owner_email = $1 ${filter}
      GROUP BY expense_id`,
    params
  );
  const map = new Map();
  for (const r of res.rows) map.set(r.expense_id, r);
  return map;
}

async function loadExpense(owner, id, client = financeiroPool) {
  if (!id) throw httpError('Saída não informada.');
  const res = await client.query(
    `SELECT ${EXPENSE_COLS} FROM fin_expenses WHERE id = $1 AND owner_email = $2 LIMIT 1`,
    [id, owner]
  );
  if (!res.rows[0]) throw httpError('Saída não encontrada.', 404);
  return res.rows[0];
}

async function logEvent(client, owner, expenseId, tipo, titulo, detalhe = null, valor = null) {
  await client.query(
    `INSERT INTO fin_expense_events (expense_id, owner_email, tipo, titulo, detalhe, valor)
     VALUES ($1, $2, $3, $4, $5, $6)`,
    [expenseId, owner, tipo, titulo, detalhe, valor]
  );
}

function normalizeCatKey(raw) {
  const s = String(raw || '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .trim()
    .toLowerCase();
  if (!s) return '';
  if (s === 'emprestimo' || s === 'emprestimos' || s.startsWith('emprestimo')) return 'emprestimos';
  if (s === 'transporte' || s === 'transportes') return 'transportes';
  return s;
}

function brl(n) {
  return `R$ ${round2(n).toFixed(2).replace('.', ',')}`;
}

async function adjustContaSaldo(owner, contaId, contaNome, delta) {
  if (!delta || (!contaId && !contaNome)) return;
  if (contaId) {
    await financeiroPool.query(
      'UPDATE fin_contas SET saldo_atual = saldo_atual + $1, updated_at = NOW() WHERE id = $2 AND owner_email = $3',
      [delta, contaId, owner]
    );
  } else if (contaNome) {
    await financeiroPool.query(
      'UPDATE fin_contas SET saldo_atual = saldo_atual + $1, updated_at = NOW() WHERE LOWER(TRIM(nome)) = LOWER(TRIM($2)) AND owner_email = $3',
      [delta, contaNome, owner]
    );
  }
}

// Normaliza e valida o payload de criação/edição de uma saída.
function normalizeInput(args, current = null) {
  const pick = (key, fallback) => (args[key] !== undefined ? args[key] : fallback);

  const descricao = String(pick('descricao', current?.descricao) || '').trim();
  if (!descricao) throw httpError('Informe a descrição da saída.');

  const valor = Number(pick('valorMensal', current?.valor_mensal));
  if (!Number.isFinite(valor) || valor <= 0) throw httpError('Informe um valor maior que zero.');

  const tipoValor = pick('tipoValor', current?.tipo_valor) || 'fixo';
  if (!TIPOS_VALOR.includes(tipoValor)) throw httpError('Tipo de valor inválido.');

  const valorStatus = pick('valorStatus', current?.valor_status) || (tipoValor === 'variavel' ? 'estimado' : 'confirmado');
  if (!VALOR_STATUS.includes(valorStatus)) throw httpError('Status do valor inválido.');

  const parcelado = !!pick('parcelado', current?.parcelado);
  let recorrencia = pick('recorrencia', current?.recorrencia) || 'mensal';
  if (!RECORRENCIAS.includes(recorrencia)) throw httpError('Tipo de recorrência inválido.');
  if (parcelado && recorrencia === 'unica') recorrencia = 'mensal';

  const frequencia = Math.max(1, parseInt(pick('frequencia', current?.frequencia), 10) || 1);

  let totalParcelas = null;
  let parcelasIniciais = 0;
  if (parcelado) {
    totalParcelas = parseInt(pick('totalParcelas', current?.total_parcelas), 10);
    if (!Number.isFinite(totalParcelas) || totalParcelas < 1) throw httpError('Informe o total de parcelas.');
    parcelasIniciais = Math.max(0, parseInt(pick('parcelasPagasIniciais', current?.parcelas_pagas_iniciais), 10) || 0);
    if (parcelasIniciais >= totalParcelas && !current) {
      throw httpError('Parcelas já pagas deve ser menor que o total de parcelas.');
    }
  }

  const dataVencimento = pick('dataVencimento', current?.data_vencimento);
  if (!dataVencimento || !/^\d{4}-\d{2}-\d{2}$/.test(dataVencimento)) {
    throw httpError('Informe a data de vencimento (AAAA-MM-DD).');
  }

  const inclusoCartao = !!pick('inclusoCartao', current?.incluso_cartao);
  const categoriaId = pick('categoriaId', current?.categoria_id) || null;
  const subcategoriaId = pick('subcategoriaId', current?.subcategoria_id) || null;
  const subcategoria = pick('subcategoria', current?.subcategoria) ? String(pick('subcategoria', current?.subcategoria)).trim() : null;

  const gastoInvestimento = pick('gastoInvestimento', current?.gasto_investimento) || 'gasto';
  const formaPagamento = pick('formaPagamento', current?.forma_pagamento) || 'pix';
  const saiuDaConta = pick('saiuDaConta', current?.saiu_da_conta) !== undefined ? !!pick('saiuDaConta', current?.saiu_da_conta) : false;
  const lifestyleAtual = pick('lifestyleAtual', current?.lifestyle_atual) || 'essencial';
  const planejamentoId = pick('planejamentoId', current?.planejamento_id) || null;
  const planejamentoTipo = pick('planejamentoTipo', current?.planejamento_tipo) || null;
  const planejamentoTitulo = pick('planejamentoTitulo', current?.planejamento_titulo) ? String(pick('planejamentoTitulo', current?.planejamento_titulo)).trim() : null;
  const significado = Math.min(10, Math.max(1, parseInt(pick('significado', current?.significado), 10) || 8));
  const docsStorageId = pick('docsStorageId', pick('boletoStorageId', current?.docs_storage_id || current?.boleto_storage_id)) || null;
  const docsNome = pick('docsNome', pick('boletoNome', current?.docs_nome || current?.boleto_nome)) || null;
  const valorParcela = pick('valorParcela', current?.valor_parcela) !== undefined ? round2(Number(pick('valorParcela', current?.valor_parcela))) : (parcelado && totalParcelas ? round2(valor) : null);

  return {
    descricao,
    categoria: String(pick('categoria', current?.categoria) || 'Outros').trim() || 'Outros',
    categoriaId,
    subcategoria,
    subcategoriaId,
    tipoValor,
    valor: round2(valor),
    valorStatus,
    recorrencia,
    frequencia,
    parcelado,
    totalParcelas,
    parcelasIniciais,
    dataVencimento,
    inclusoCartao,
    cartaoNome: String(pick('cartaoNome', current?.cartao_nome) || pick('contaNome', current?.cartao_nome) || '').trim() || null,
    boletoStorageId: docsStorageId,
    boletoNome: docsNome,
    docsStorageId,
    docsNome,
    gastoInvestimento,
    formaPagamento,
    saiuDaConta,
    lifestyleAtual,
    planejamentoId,
    planejamentoTipo,
    planejamentoTitulo,
    significado,
    valorParcela,
    observacoes: String(pick('observacoes', current?.observacoes) || '').trim() || null,
  };
}

// Registra um pagamento dentro de uma transação já aberta.
async function registerPayment(client, owner, expense, { valor, pagoEm, observacao, contaId, contaNome, formaPagamento }, today) {
  const statsRes = await client.query(
    'SELECT COUNT(*)::int AS n FROM fin_expense_payments WHERE expense_id = $1',
    [expense.id]
  );
  const pagamentos = statsRes.rows[0].n;
  const parcelasPagas = (expense.parcelas_pagas_iniciais || 0) + pagamentos;

  if (expense.parcelado && parcelasPagas >= expense.total_parcelas) {
    throw httpError('Este parcelamento já está quitado.');
  }
  if (!expense.parcelado && expense.recorrencia === 'unica' && pagamentos > 0) {
    throw httpError('Esta saída única já foi paga.');
  }

  const valorPago = round2(valor ?? expense.valor_mensal);
  if (!(valorPago > 0)) throw httpError('Informe um valor de pagamento válido.');
  const dataPagamento = pagoEm || today;
  const competencia = expense.proximo_vencimento || expense.data_vencimento;
  const parcelaNumero = expense.parcelado ? parcelasPagas + 1 : null;

  const payRes = await client.query(
    `INSERT INTO fin_expense_payments (expense_id, owner_email, valor, pago_em, competencia, parcela_numero, observacao)
     VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING ${PAYMENT_COLS}`,
    [expense.id, owner, valorPago, dataPagamento, competencia, parcelaNumero, observacao || null]
  );

  const anchorDay = parseDate(expense.data_vencimento).d;
  const terminou =
    expense.recorrencia === 'unica' ||
    (expense.parcelado && parcelaNumero >= expense.total_parcelas);
  const proximo = terminou ? null : shiftPeriod(competencia, expense.recorrencia, expense.frequencia, anchorDay, 1);

  const contaNomeStr = (contaNome || '').trim() || null;
  const debitouConta = Boolean(contaId || contaNomeStr);
  const formaEfetiva = (formaPagamento || expense.forma_pagamento || '').trim() || null;

  // Saída variável: o valor pago vira a nova estimativa do próximo ciclo.
  if (expense.tipo_valor === 'variavel') {
    await client.query(
      `UPDATE fin_expenses
          SET proximo_vencimento = $1, valor_mensal = $2, valor_status = 'estimado',
              saiu_da_conta = CASE WHEN $3 THEN true ELSE saiu_da_conta END,
              forma_pagamento = COALESCE($4, forma_pagamento),
              cartao_nome = COALESCE($5, cartao_nome),
              updated_at = NOW()
        WHERE id = $6`,
      [proximo, valorPago, debitouConta, formaEfetiva, contaNomeStr, expense.id]
    );
  } else {
    await client.query(
      `UPDATE fin_expenses
          SET proximo_vencimento = $1,
              saiu_da_conta = CASE WHEN $2 THEN true ELSE saiu_da_conta END,
              forma_pagamento = COALESCE($3, forma_pagamento),
              cartao_nome = COALESCE($4, cartao_nome),
              updated_at = NOW()
        WHERE id = $5`,
      [proximo, debitouConta, formaEfetiva, contaNomeStr, expense.id]
    );
  }

  // Deduz o valor pago do saldo da conta/carteira selecionada
  if (contaId) {
    await client.query(
      'UPDATE fin_contas SET saldo_atual = saldo_atual - $1, updated_at = NOW() WHERE id = $2 AND owner_email = $3',
      [valorPago, contaId, owner]
    );
  } else if (contaNomeStr) {
    await client.query(
      'UPDATE fin_contas SET saldo_atual = saldo_atual - $1, updated_at = NOW() WHERE LOWER(TRIM(nome)) = LOWER(TRIM($2)) AND owner_email = $3',
      [valorPago, contaNomeStr, owner]
    );
  }

  const titulo = parcelaNumero
    ? `Parcela ${parcelaNumero}/${expense.total_parcelas} paga`
    : 'Pagamento registrado';
  await logEvent(client, owner, expense.id, 'pagamento', titulo,
    `Competência ${competencia.split('-').reverse().join('/')} · pago em ${dataPagamento.split('-').reverse().join('/')}`,
    valorPago);

  return payRes.rows[0];
}

async function withTransaction(fn) {
  const client = await financeiroPool.connect();
  try {
    await client.query('BEGIN');
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}

// ── Queries ──────────────────────────────────────────────────────────────────

export const financeiroQueries = {
  'financeiro:getUserContext': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) return { isAuthenticated: false };
    return {
      isAuthenticated: true,
      user: { _id: email, email, name: email.split('@')[0], role: 'financeiro_admin' },
    };
  },

  // Lista todas as saídas + resumo do mês corrente ou do mês especificado em args.mes (YYYY-MM).
  'financeiro:listSaidas': async (req, args) => {
    const owner = await requireOwner(req);
    const today = (args?.mes && /^\d{4}-\d{2}$/.test(args.mes)) ? `${args.mes}-01` : todayStr();

    const [expensesRes, stats, paidMonthRes] = await Promise.all([
      financeiroPool.query(
        `SELECT ${EXPENSE_COLS} FROM fin_expenses WHERE owner_email = $1 ORDER BY proximo_vencimento ASC NULLS LAST, descricao ASC`,
        [owner]
      ),
      loadStats(owner, today),
      financeiroPool.query(
        `SELECT COALESCE(SUM(valor), 0)::float8 AS total, COUNT(*)::int AS n
           FROM fin_expense_payments
          WHERE owner_email = $1 AND date_trunc('month', pago_em) = date_trunc('month', $2::date)`,
        [owner, today]
      ),
    ]);

    const saidas = expensesRes.rows.map((row) => decorate(row, stats.get(row.id), today));

    const ativos = saidas.filter((s) => !s.quitado);
    const pendentesMes = saidas.filter((s) => !s.quitado && (s.venceEsteMes || s.statusPagamento === 'atrasado') && !s.pagoEsteMes);
    const atrasadas = saidas.filter((s) => !s.quitado && s.statusPagamento === 'atrasado');

    // Categorias do mês: inclui todas as saídas que movimentaram o mês (pagas este mês ou pendentes para este mês)
    const porCategoriaMap = new Map();
    for (const s of saidas) {
      let v = 0;
      if (s.pagoEsteMes) {
        v = s.valorMensal;
      } else if (!s.quitado && (s.venceEsteMes || s.statusPagamento === 'atrasado')) {
        v = s.valorMensal;
      } else if (!s.quitado && s.recorrencia !== 'unica') {
        v = s.parcelado ? s.valorMensal : s.valorMensalEquivalente;
      }
      if (v > 0) {
        porCategoriaMap.set(s.categoria, round2((porCategoriaMap.get(s.categoria) || 0) + v));
      }
    }

    const pagoNoMesTotal = round2(paidMonthRes.rows[0].total);
    const aPagarNoMesTotal = round2(pendentesMes.reduce((acc, s) => acc + s.valorMensal, 0));
    const somaCategorias = round2([...porCategoriaMap.values()].reduce((acc, val) => acc + val, 0));
    const compromissoCalc = Math.max(somaCategorias, round2(pagoNoMesTotal + aPagarNoMesTotal));

    const resumo = {
      mesReferencia: today.slice(0, 7),
      compromissoMensal: compromissoCalc,
      pagoNoMes: pagoNoMesTotal,
      pagamentosNoMes: paidMonthRes.rows[0].n,
      aPagarNoMes: aPagarNoMesTotal,
      contasAPagarNoMes: pendentesMes.length,
      atrasadoTotal: round2(atrasadas.reduce((acc, s) => acc + s.valorMensal, 0)),
      atrasadas: atrasadas.length,
      dividaParcelada: round2(ativos.filter((s) => s.parcelado).reduce((acc, s) => acc + s.totalAPagar, 0)),
      parcelamentosAtivos: ativos.filter((s) => s.parcelado).length,
      noCartaoMes: round2(
        saidas
          .filter((s) => s.inclusoCartao && (s.pagoEsteMes || (!s.quitado && (s.venceEsteMes || s.statusPagamento === 'atrasado'))))
          .reduce((acc, s) => acc + s.valorMensal, 0)
      ),
      porCategoria: [...porCategoriaMap.entries()]
        .map(([categoria, total]) => ({ categoria, total }))
        .sort((a, b) => b.total - a.total),
      widgetOwner: owner,
      widgetKey: gerarWidgetKey(owner),
    };

    return { saidas, resumo, hoje: today };
  },

  'financeiro:getSaida': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const row = await loadExpense(owner, args.id);
    const stats = await loadStats(owner, today, row.id);

    const [paymentsRes, eventsRes] = await Promise.all([
      financeiroPool.query(
        `SELECT ${PAYMENT_COLS} FROM fin_expense_payments WHERE expense_id = $1 ORDER BY competencia DESC, created_at DESC`,
        [row.id]
      ),
      financeiroPool.query(
        `SELECT id, tipo, titulo, detalhe, valor::float8 AS valor, created_at
           FROM fin_expense_events WHERE expense_id = $1 ORDER BY created_at DESC`,
        [row.id]
      ),
    ]);

    return {
      saida: decorate(row, stats.get(row.id), today),
      pagamentos: paymentsRes.rows.map(toConvex),
      historico: eventsRes.rows.map(toConvex),
      hoje: today,
    };
  },

  // Lista entradas/receitas do mês corrente (ou do mês especificado em args.mes: 'YYYY-MM').
  'financeiro:listEntradas': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const mes = (args?.mes && /^\d{4}-\d{2}$/.test(args.mes)) ? args.mes : today.slice(0, 7);
    const res = await financeiroPool.query(
      `SELECT ${INCOME_COLS}
         FROM fin_incomes
        WHERE owner_email = $1
          AND to_char(data, 'YYYY-MM') = $2
        ORDER BY data DESC, created_at DESC`,
      [owner, mes]
    );
    const itens = res.rows.map(toConvex);
    const totalMes = round2(itens.reduce((acc, x) => acc + (Number(x.valor) || 0), 0));
    const totalRecebido = round2(itens.filter((x) => x.recebido).reduce((acc, x) => acc + (Number(x.valor) || 0), 0));
    const totalPrevisto = round2(itens.filter((x) => !x.recebido).reduce((acc, x) => acc + (Number(x.valor) || 0), 0));
    return {
      mesReferencia: mes,
      itens,
      totalMes,
      totalRecebido,
      totalPrevisto,
    };
  },

  // Lista categorias e subcategorias do usuário com métricas avançadas (Felicidade, Significado, Orçamentos, Saúde e % de Gasto)
  'financeiro:listCategorias': async (req, args) => {
    const owner = await requireOwner(req);
    await ensureDefaultCategorias(owner);
    const today = (args?.mes && /^\d{4}-\d{2}$/.test(args.mes)) ? `${args.mes}-01` : todayStr();
    const mes = today.slice(0, 7);

    // 1. Busca categorias e subcategorias
    const [catsRes, subsRes, saidasData] = await Promise.all([
      financeiroPool.query(
        `SELECT id, nome, icone, cor, tipo, felicidade, significado,
                orcamento_mensal::float8 AS orcamento_mensal,
                orcamento_maximo::float8 AS orcamento_maximo,
                ordem, ativo, created_at, updated_at
           FROM fin_categorias
          WHERE owner_email = $1 AND ativo = true
          ORDER BY ordem ASC, created_at ASC`,
        [owner]
      ),
      financeiroPool.query(
        `SELECT id, categoria_id, nome, tipo, felicidade, significado,
                orcamento_mensal::float8 AS orcamento_mensal,
                orcamento_maximo::float8 AS orcamento_maximo,
                ordem, ativo, created_at, updated_at
           FROM fin_subcategorias
          WHERE owner_email = $1 AND ativo = true
          ORDER BY ordem ASC, created_at ASC`,
        [owner]
      ),
      financeiroQueries['financeiro:listSaidas'](req, { mes }),
    ]);

    const saidas = saidasData?.saidas || [];

    // Mapeamento de gastos do mês por categoria e por subcategoria
    const gastosPorCatId = new Map();
    const gastosPorCatNome = new Map();
    const gastosPorSubId = new Map();
    const gastosPorSubNome = new Map();

    for (const s of saidas) {
      let v = 0;
      if (s.pagoEsteMes) {
        v = s.valorMensal;
      } else if (!s.quitado && (s.venceEsteMes || s.statusPagamento === 'atrasado')) {
        v = s.valorMensal;
      } else if (!s.quitado && s.recorrencia !== 'unica') {
        v = s.parcelado ? s.valorMensal : s.valorMensalEquivalente;
      }

      if (v > 0) {
        if (s.categoriaId) {
          gastosPorCatId.set(s.categoriaId, round2((gastosPorCatId.get(s.categoriaId) || 0) + v));
        } else if (s.categoria) {
          const catKey = normalizeCatKey(s.categoria);
          gastosPorCatNome.set(catKey, round2((gastosPorCatNome.get(catKey) || 0) + v));
        }

        if (s.subcategoriaId) {
          gastosPorSubId.set(s.subcategoriaId, round2((gastosPorSubId.get(s.subcategoriaId) || 0) + v));
        } else if (s.subcategoria) {
          const subKey = s.subcategoria.trim().toLowerCase();
          gastosPorSubNome.set(subKey, round2((gastosPorSubNome.get(subKey) || 0) + v));
        }
      }
    }

    const subMapByCatId = new Map();
    for (const sub of subsRes.rows) {
      if (!subMapByCatId.has(sub.categoria_id)) {
        subMapByCatId.set(sub.categoria_id, []);
      }
      subMapByCatId.get(sub.categoria_id).push(sub);
    }

    // Calcula total de orçamento geral planejado
    const helperSaude = (totalGasto, orcMensal, orcMax) => {
      if (orcMax > 0 && totalGasto > orcMax) return 'vermelho';
      if (orcMensal > 0 && totalGasto > orcMensal) return 'vermelho';
      if (orcMensal > 0 && (totalGasto / orcMensal) >= 0.8) return 'amarelo';
      return 'verde';
    };

    const helperStatus = (totalGasto, orcMensal, orcMax) => {
      if (totalGasto === 0) return 'Sem Gastos';
      if (orcMax > 0 && totalGasto > orcMax) return 'Teto Excedido';
      if (orcMensal > 0 && totalGasto > orcMensal) return 'Orçamento Estourado';
      if (orcMensal > 0 && (totalGasto / orcMensal) >= 0.8) return 'Próximo do Teto';
      return 'No Planejado';
    };

    const categoriasBase = catsRes.rows.map((cat) => {
      const subs = subMapByCatId.get(cat.id) || [];

      // Subcategorias decoradas com orçamento automático a partir dos gastos vinculados e teto +25%
      const subcategoriasRaw = subs.map((sub) => {
        const totalGastoSub = round2(
          (gastosPorSubId.get(sub.id) || 0) + (gastosPorSubNome.get(sub.nome.trim().toLowerCase()) || 0)
        );
        const orcMensalSubManual = Number(sub.orcamento_mensal) || 0;
        const orcMensalSub = orcMensalSubManual > 0 ? orcMensalSubManual : totalGastoSub;
        const orcMaxSub = orcMensalSub > 0 ? round2(orcMensalSub * 1.25) : (Number(sub.orcamento_maximo) || 0);

        const pctGastoMensal = orcMensalSub > 0
          ? round2((totalGastoSub / orcMensalSub) * 100)
          : (totalGastoSub > 0 ? 100 : 0);

        return {
          ...toConvex(sub),
          orcamentoMensal: orcMensalSub,
          orcamentoMaximo: orcMaxSub,
          totalGasto: totalGastoSub,
          pctOrcamentoCategoria: 0,
          pctGastoMensal,
          saude: helperSaude(totalGastoSub, orcMensalSub, orcMaxSub),
          statusOrcamento: helperStatus(totalGastoSub, orcMensalSub, orcMaxSub),
        };
      });

      // Gasto direto da categoria ou soma das subcategorias
      const gastoDireto = round2(
        (gastosPorCatId.get(cat.id) || 0) + (gastosPorCatNome.get(normalizeCatKey(cat.nome)) || 0)
      );
      const somaGastosSubs = round2(
        subcategoriasRaw.reduce((acc, s) => acc + s.totalGasto, 0)
      );
      const totalGastoCat = Math.max(gastoDireto, somaGastosSubs);

      // Orçamento mensal automático a partir das subcategorias/gastos vinculados e teto +25%
      const somaOrcamentoSubs = round2(
        subcategoriasRaw.reduce((acc, s) => acc + s.orcamentoMensal, 0)
      );
      const orcMensalCatManual = Number(cat.orcamento_mensal) || 0;
      const orcMensalCat = somaOrcamentoSubs > 0
        ? somaOrcamentoSubs
        : (orcMensalCatManual > 0 ? orcMensalCatManual : totalGastoCat);
      const orcMaxCat = orcMensalCat > 0 ? round2(orcMensalCat * 1.25) : (Number(cat.orcamento_maximo) || 0);

      const subcategorias = subcategoriasRaw.map((s) => ({
        ...s,
        pctOrcamentoCategoria: orcMensalCat > 0 ? round2((s.orcamentoMensal / orcMensalCat) * 100) : 0,
      }));

      const pctGastoMensal = orcMensalCat > 0
        ? round2((totalGastoCat / orcMensalCat) * 100)
        : (totalGastoCat > 0 ? 100 : 0);

      return {
        ...toConvex(cat),
        orcamentoMensal: orcMensalCat,
        orcamentoMaximo: orcMaxCat,
        totalGasto: totalGastoCat,
        pctOrcamentoTotal: 0,
        pctGastoMensal,
        saude: helperSaude(totalGastoCat, orcMensalCat, orcMaxCat),
        statusOrcamento: helperStatus(totalGastoCat, orcMensalCat, orcMaxCat),
        subcategorias,
      };
    });

    const totalOrcamentoGeral = round2(
      categoriasBase.reduce((acc, c) => acc + c.orcamentoMensal, 0)
    );
    const categorias = categoriasBase.map((c) => ({
      ...c,
      pctOrcamentoTotal: totalOrcamentoGeral > 0 ? round2((c.orcamentoMensal / totalOrcamentoGeral) * 100) : 0,
    }));

    const totalGastoGeral = round2(
      categorias.reduce((acc, c) => acc + c.totalGasto, 0)
    );

    return {
      mesReferencia: mes,
      totalOrcamentoGeral,
      totalGastoGeral,
      categorias,
    };
  },

  // Lista investimentos do mês corrente (ou do mês especificado em args.mes: 'YYYY-MM').
  'financeiro:listInvestimentos': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const mes = (args?.mes && /^\d{4}-\d{2}$/.test(args.mes)) ? args.mes : today.slice(0, 7);

    const res = await financeiroPool.query(
      `SELECT ${INVESTMENT_COLS}
         FROM fin_investments
        WHERE owner_email = $1
          AND to_char(data, 'YYYY-MM') = $2
        ORDER BY data DESC, created_at DESC`,
      [owner, mes]
    );

    const itens = res.rows.map(toConvex);
    const totalMes = round2(itens.reduce((acc, x) => acc + (Number(x.valor) || 0), 0));
    const totalInvestidoNaConta = round2(itens.filter((x) => x.investidoNaConta).reduce((acc, x) => acc + (Number(x.valor) || 0), 0));
    const totalSaiuDaConta = round2(itens.filter((x) => x.saiuDaConta).reduce((acc, x) => acc + (Number(x.valor) || 0), 0));
    const totalPendente = round2(itens.filter((x) => !x.investidoNaConta).reduce((acc, x) => acc + (Number(x.valor) || 0), 0));

    // Agrupamento por subcategoria (ex: Meta, Reserva de Emergência, Independência Financeira)
    const porSubcategoriaMap = new Map();
    for (const item of itens) {
      const sub = item.subcategoria || 'Outros';
      porSubcategoriaMap.set(sub, round2((porSubcategoriaMap.get(sub) || 0) + (Number(item.valor) || 0)));
    }
    const porSubcategoria = [...porSubcategoriaMap.entries()].map(([subcategoria, total]) => ({ subcategoria, total }));

    // Agrupamento por instituição (ex: XP, NuInvest, etc.)
    const porInstituicaoMap = new Map();
    for (const item of itens) {
      const inst = item.instituicao || 'Não informada';
      porInstituicaoMap.set(inst, round2((porInstituicaoMap.get(inst) || 0) + (Number(item.valor) || 0)));
    }
    const porInstituicao = [...porInstituicaoMap.entries()].map(([instituicao, total]) => ({ instituicao, total }));

    return {
      mesReferencia: mes,
      totalMes,
      totalInvestidoNaConta,
      totalSaiuDaConta,
      totalPendente,
      porSubcategoria,
      porInstituicao,
      itens,
    };
  },

  // Lista todos os itens de Planejamento Financeiro / Desejos & Metas (Notion DB)
  'financeiro:listPlanejamentos': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const res = await financeiroPool.query(
      `SELECT ${PLANEJAMENTO_COLS}
         FROM fin_planejamentos
        WHERE owner_email = $1
        ORDER BY concluido ASC,
                 CASE prioridade
                   WHEN 'urgente' THEN 1
                   WHEN 'alta' THEN 2
                   WHEN 'media' THEN 3
                   ELSE 4
                 END ASC,
                 expectativa ASC NULLS LAST,
                 created_at DESC`,
      [owner]
    );

    const itens = res.rows.map((row) => decoratePlanejamento(row, today));
    const ativos = itens.filter((x) => !x.concluido);
    const concluidos = itens.filter((x) => x.concluido);

    const totalPlanejado = round2(ativos.reduce((acc, x) => acc + (Number(x.valor) || 0), 0));
    const totalEconomizado = round2(ativos.reduce((acc, x) => acc + (Number(x.totalEconomizado) || 0), 0));
    const totalInvestido = round2(ativos.reduce((acc, x) => acc + (Number(x.investimento) || 0), 0));
    const totalReservaMensalNecessaria = round2(ativos.reduce((acc, x) => acc + (Number(x.reservaMensalNecessaria) || 0), 0));

    return {
      itens,
      ativos,
      concluidos,
      resumo: {
        totalPlanejado,
        totalEconomizado,
        totalInvestido,
        totalGuardado: round2(totalEconomizado + totalInvestido),
        totalFalta: Math.max(0, round2(totalPlanejado - (totalEconomizado + totalInvestido))),
        totalReservaMensalNecessaria,
        totalItens: itens.length,
        totalAtivos: ativos.length,
        totalConcluidos: concluidos.length,
      },
      hoje: today,
    };
  },

  'financeiro:getPlanejamento': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    if (!args.id) throw httpError('ID do planejamento não informado.');
    const res = await financeiroPool.query(
      `SELECT ${PLANEJAMENTO_COLS} FROM fin_planejamentos WHERE id = $1 AND owner_email = $2`,
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Planejamento não encontrado.', 404);
    return {
      planejamento: decoratePlanejamento(res.rows[0], today),
      hoje: today,
    };
  },

  // Lista todas as Contas Bancárias (Notion DB) com fluxos do mês ativo
  'financeiro:listContas': async (req, args) => {
    const owner = await requireOwner(req);
    await ensureDefaultContas(owner);
    const today = todayStr();
    const mes = (args?.mes && /^\d{4}-\d{2}$/.test(args.mes)) ? args.mes : today.slice(0, 7);

    // Busca contas e fluxos do mês em paralelo
    const [contasRes, entradasRes, saidasRes, investRes] = await Promise.all([
      financeiroPool.query(
        `SELECT ${CONTA_COLS} FROM fin_contas WHERE owner_email = $1 ORDER BY ordem ASC, created_at ASC`,
        [owner]
      ),
      financeiroPool.query(
        `SELECT valor::float8 AS valor, COALESCE(lifestyle_atual, '') AS lifestyle, COALESCE(subcategoria, '') AS subcat, descricao, conta_id, COALESCE(conta_nome, '') AS conta_nome, COALESCE(entrou_na_conta, false) AS entrou_na_conta
           FROM fin_incomes
          WHERE owner_email = $1 AND to_char(data, 'YYYY-MM') = $2`,
        [owner, mes]
      ).catch(() => ({ rows: [] })),
      financeiroPool.query(
        `SELECT valor_mensal::float8 AS valor, incluso_cartao, cartao_nome
           FROM fin_expenses
          WHERE owner_email = $1`,
        [owner]
      ).catch(() => ({ rows: [] })),
      financeiroPool.query(
        `SELECT valor::float8 AS valor, COALESCE(instituicao, '') AS instituicao
           FROM fin_investments
          WHERE owner_email = $1 AND to_char(data, 'YYYY-MM') = $2`,
        [owner, mes]
      ).catch(() => ({ rows: [] })),
    ]);

    // Mapeamento de entradas por conta/instituicao
    const contaNomeById = new Map(contasRes.rows.map((c) => [String(c.id), c.nome.toLowerCase()]));
    const entradasMesMap = new Map();
    for (const ent of entradasRes.rows) {
      const v = Number(ent.valor) || 0;
      if (v > 0) {
        let matchedKey = null;
        if (ent.conta_id && contaNomeById.has(String(ent.conta_id))) {
          matchedKey = contaNomeById.get(String(ent.conta_id));
        } else if (ent.conta_nome && ent.conta_nome.trim()) {
          matchedKey = ent.conta_nome.trim().toLowerCase();
        } else {
          const d = (ent.descricao || '').toLowerCase();
          for (const c of contasRes.rows) {
            if (d.includes(c.nome.toLowerCase())) {
              matchedKey = c.nome.toLowerCase();
              break;
            }
          }
        }
        if (matchedKey) {
          entradasMesMap.set(matchedKey, round2((entradasMesMap.get(matchedKey) || 0) + v));
        }
      }
    }

    // Mapeamento de saídas por conta/cartão
    const saidasMesMap = new Map();
    for (const s of saidasRes.rows) {
      const v = Number(s.valor) || 0;
      if (v > 0 && s.cartao_nome) {
        const k = s.cartao_nome.trim().toLowerCase();
        saidasMesMap.set(k, round2((saidasMesMap.get(k) || 0) + v));
      }
    }

    // Mapeamento de investimentos por instituição/conta
    const investMesMap = new Map();
    for (const inv of investRes.rows) {
      const v = Number(inv.valor) || 0;
      if (v > 0 && inv.instituicao) {
        const k = inv.instituicao.trim().toLowerCase();
        investMesMap.set(k, round2((investMesMap.get(k) || 0) + v));
      }
    }

    const itens = contasRes.rows.map((row) => decorateConta(row, entradasMesMap, saidasMesMap, investMesMap));
    const ativas = itens.filter((x) => x.ativa);

    const totalSaldo = round2(ativas.reduce((acc, x) => acc + x.saldoDaConta, 0));
    const totalCreditoDisponivel = round2(ativas.reduce((acc, x) => acc + x.creditoDisponivel, 0));
    const totalInvestido = round2(ativas.reduce((acc, x) => acc + x.investidoNaConta, 0));
    const totalEntradas = round2(ativas.reduce((acc, x) => acc + x.entrada, 0));
    const totalSaidas = round2(ativas.reduce((acc, x) => acc + x.saidas, 0));
    const totalPatrimonioLiquido = round2(totalSaldo + totalInvestido);

    return {
      itens,
      ativas,
      resumo: {
        totalSaldo,
        totalCreditoDisponivel,
        totalInvestido,
        totalEntradas,
        totalSaidas,
        totalPatrimonioLiquido,
        totalContas: itens.length,
        totalAtivas: ativas.length,
      },
      mesReferencia: mes,
      hoje: today,
    };
  },

  'financeiro:getConta': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID da conta não informado.');
    const res = await financeiroPool.query(
      `SELECT ${CONTA_COLS} FROM fin_contas WHERE id = $1 AND owner_email = $2`,
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Conta não encontrada.', 404);
    return { conta: decorateConta(res.rows[0]), hoje: todayStr() };
  },

  'financeiro:widgetResumo': async (req, args) => {
    const email = String(args?.email || '').toLowerCase().trim();
    const key = String(args?.key || '').trim();
    if (!validarWidgetKey(email, key)) {
      throw httpError('Chave do widget inválida.', 401);
    }
    const today = todayStr();
    const [expensesRes, stats, paidMonthRes] = await Promise.all([
      financeiroPool.query(
        `SELECT ${EXPENSE_COLS} FROM fin_expenses WHERE owner_email = $1 ORDER BY created_at DESC`,
        [email]
      ),
      loadStats(email, today),
      financeiroPool.query(
        `SELECT COALESCE(SUM(valor), 0)::float8 AS total, COUNT(*)::int AS n
           FROM fin_expense_payments
          WHERE owner_email = $1 AND date_trunc('month', pago_em) = date_trunc('month', $2::date)`,
        [email, today]
      ),
    ]);

    const saidas = expensesRes.rows.map((row) => decorate(row, stats.get(row.id), today));
    const ativos = saidas.filter((s) => !s.quitado);
    const pendentesMes = ativos.filter((s) => (s.venceEsteMes || s.statusPagamento === 'atrasado') && !s.pagoEsteMes);
    const atrasadas = ativos.filter((s) => s.statusPagamento === 'atrasado');
    const pagoNoMes = round2(paidMonthRes.rows[0]?.total || 0);
    const aPagarNoMes = round2(pendentesMes.reduce((acc, s) => acc + s.valorMensal, 0));
    const compromissoMensal = round2(pagoNoMes + aPagarNoMes);

    const aguaMes = saidas.filter((s) => {
      const sub = String(s.subcategoria || '').toLowerCase();
      const desc = String(s.descricao || '').toLowerCase();
      const ehAgua = sub.includes('água') || sub.includes('agua') || desc.includes('água') || desc.includes('agua');
      return ehAgua && (s.pagoEsteMes || s.venceEsteMes);
    });
    const gastoAguaMes = round2(aguaMes.reduce((acc, s) => acc + s.valorMensal, 0));

    const ultimosGastos = saidas.slice(0, 4).map((s) => ({
      id: s.id,
      descricao: s.descricao,
      valor: s.valorMensal,
      categoria: s.categoria,
      subcategoria: s.subcategoria || null,
      pagoEsteMes: Boolean(s.pagoEsteMes || s.quitado),
      dataVencimento: s.dataVencimento || today,
    }));

    return {
      hoje: today,
      compromissoMensal,
      pagoNoMes,
      aPagarNoMes,
      atrasadas: atrasadas.length,
      gastoAguaMes,
      qtdAguaMes: aguaMes.length,
      ultimosGastos,
    };
  },

  'financeiro:mediaGastos': async (req, args) => {
    const owner = await requireOwner(req);
    const res = await financeiroPool.query(
      `SELECT
         COALESCE(NULLIF(TRIM(e.categoria), ''), 'Outros') AS categoria,
         NULLIF(TRIM(e.subcategoria), '') AS subcategoria,
         to_char(date_trunc('month', p.pago_em), 'YYYY-MM') AS mes,
         SUM(p.valor)::float8 AS total
       FROM fin_expense_payments p
       JOIN fin_expenses e ON e.id = p.expense_id
       WHERE p.owner_email = $1
       GROUP BY 1, 2, 3
       ORDER BY 3 DESC`,
      [owner]
    );

    const mesesSet = new Set();
    const catMesMap = new Map(); // categoria -> Map(mes -> total)
    const subMesMap = new Map(); // "cat||sub" -> { categoria, subcategoria, meses: Map(mes -> total) }
    let totalGeral = 0;

    for (const r of res.rows) {
      const cat = String(r.categoria || 'Outros');
      const sub = r.subcategoria ? String(r.subcategoria) : null;
      const mes = String(r.mes);
      const val = Number(r.total || 0);
      if (val <= 0) continue;

      mesesSet.add(mes);
      totalGeral += val;

      if (!catMesMap.has(cat)) catMesMap.set(cat, new Map());
      const cm = catMesMap.get(cat);
      cm.set(mes, (cm.get(mes) || 0) + val);

      if (sub) {
        const key = `${cat}||${sub}`;
        if (!subMesMap.has(key)) {
          subMesMap.set(key, { categoria: cat, subcategoria: sub, meses: new Map() });
        }
        const sm = subMesMap.get(key).meses;
        sm.set(mes, (sm.get(mes) || 0) + val);
      }
    }

    const mesesLista = [...mesesSet].sort();
    const mesesAnalisados = Math.max(1, mesesLista.length);

    const categorias = [...catMesMap.entries()]
      .map(([categoria, mMap]) => {
        const vals = [...mMap.values()];
        const totalHistorico = round2(vals.reduce((a, b) => a + b, 0));
        const mesesComGasto = vals.length;
        return {
          categoria,
          totalHistorico,
          mesesComGasto,
          mediaMensal: round2(totalHistorico / mesesAnalisados),
          mediaQuandoGasta: round2(totalHistorico / Math.max(1, mesesComGasto)),
          maiorMes: round2(Math.max(...vals)),
        };
      })
      .sort((a, b) => b.mediaMensal - a.mediaMensal);

    const subcategorias = [...subMesMap.values()]
      .map((item) => {
        const vals = [...item.meses.values()];
        const totalHistorico = round2(vals.reduce((a, b) => a + b, 0));
        const mesesComGasto = vals.length;
        return {
          subcategoria: item.subcategoria,
          categoria: item.categoria,
          totalHistorico,
          mesesComGasto,
          mediaMensal: round2(totalHistorico / mesesAnalisados),
          mediaQuandoGasta: round2(totalHistorico / Math.max(1, mesesComGasto)),
          maiorMes: round2(Math.max(...vals)),
        };
      })
      .sort((a, b) => b.mediaMensal - a.mediaMensal);

    return {
      mesesAnalisados: mesesLista.length,
      mesesLista,
      totalHistoricoGeral: round2(totalGeral),
      mediaMensalTotal: round2(totalGeral / mesesAnalisados),
      categorias,
      subcategorias,
    };
  },

  'financeiro:listAtivosCaixa': async (req) => {
    const owner = await requireOwner(req);
    const res = await financeiroPool.query(
      `SELECT id, nome, categoria,
              valor_investido::float8 AS "valorInvestido",
              renda_mensal::float8 AS "rendaMensal",
              taxa_anual_pct::float8 AS "taxaAnualPct",
              instituicao, observacoes, ativo,
              created_at AS "createdAt", updated_at AS "updatedAt"
         FROM fin_ativos_caixa
        WHERE owner_email = $1
        ORDER BY ativo DESC, valor_investido DESC, created_at DESC`,
      [owner]
    );
    const ativos = res.rows;
    const ativosAtivos = ativos.filter((a) => a.ativo !== false);
    const totalInvestido = ativosAtivos.reduce((s, a) => s + (Number(a.valorInvestido) || 0), 0);
    const rendaMensalTotal = ativosAtivos.reduce((s, a) => s + (Number(a.rendaMensal) || 0), 0);
    const yieldAnualMedio = totalInvestido > 0
      ? Math.round(((rendaMensalTotal * 12) / totalInvestido) * 10000) / 100
      : 0;
    return {
      ativos,
      resumo: {
        totalInvestido: Math.round(totalInvestido * 100) / 100,
        rendaMensalTotal: Math.round(rendaMensalTotal * 100) / 100,
        yieldAnualMedio,
        quantidade: ativosAtivos.length,
      },
    };
  },

  'financeiro:listRendimentosAtivos': async (req) => {
    const owner = await requireOwner(req);
    const res = await financeiroPool.query(
      `SELECT id, nome, faixa,
              valor_mensal::float8 AS "valorMensal",
              potencial_mensal::float8 AS "potencialMensal",
              categoria,
              habilidade_chave AS "habilidadeChave",
              status, observacoes,
              created_at AS "createdAt", updated_at AS "updatedAt"
         FROM fin_rendimentos_ativos
        WHERE owner_email = $1
        ORDER BY CASE faixa WHEN 'big_money' THEN 0 WHEN 'good_money' THEN 1 ELSE 2 END,
                 valor_mensal DESC, created_at DESC`,
      [owner]
    );
    const rendimentos = res.rows;
    const ativos = rendimentos.filter((r) => r.status !== 'pausado');
    const totalMensal = ativos.reduce((s, r) => s + (Number(r.valorMensal) || 0), 0);
    const totalPotencial = ativos.reduce((s, r) => s + (Number(r.potencialMensal) || 0), 0);
    const totalBigMoney = ativos
      .filter((r) => r.faixa === 'big_money')
      .reduce((s, r) => s + (Number(r.valorMensal) || 0), 0);
    const totalGoodMoney = ativos
      .filter((r) => r.faixa === 'good_money')
      .reduce((s, r) => s + (Number(r.valorMensal) || 0), 0);

    return {
      rendimentos,
      resumo: {
        totalMensal: Math.round(totalMensal * 100) / 100,
        totalPotencial: Math.round(totalPotencial * 100) / 100,
        totalBigMoney: Math.round(totalBigMoney * 100) / 100,
        totalGoodMoney: Math.round(totalGoodMoney * 100) / 100,
        qtdBigMoney: ativos.filter((r) => r.faixa === 'big_money').length,
        qtdGoodMoney: ativos.filter((r) => r.faixa === 'good_money').length,
      },
    };
  },
};

// ── Mutations ────────────────────────────────────────────────────────────────

export const financeiroMutations = {
  'financeiro:createSaida': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const input = normalizeInput(args);

    return withTransaction(async (client) => {
      const res = await client.query(
        `INSERT INTO fin_expenses (
           owner_email, descricao, categoria, categoria_id, subcategoria, subcategoria_id,
           tipo_valor, valor_mensal, valor_status, recorrencia, frequencia,
           parcelado, total_parcelas, parcelas_pagas_iniciais, data_vencimento, proximo_vencimento,
           incluso_cartao, cartao_nome, boleto_storage_id, boleto_nome, observacoes,
           gasto_investimento, forma_pagamento, saiu_da_conta, lifestyle_atual, planejamento_id,
           planejamento_tipo, planejamento_titulo, significado, docs_storage_id, docs_nome, valor_parcela)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$15,$16,$17,$18,$19,$20,$21,$22,$23,$24,$25,$26,$27,$28,$29,$30,$31)
         RETURNING id`,
        [owner, input.descricao, input.categoria, input.categoriaId, input.subcategoria, input.subcategoriaId,
          input.tipoValor, input.valor, input.valorStatus,
          input.recorrencia, input.frequencia, input.parcelado, input.totalParcelas, input.parcelasIniciais,
          input.dataVencimento, input.inclusoCartao, input.cartaoNome, input.boletoStorageId,
          input.boletoNome, input.observacoes,
          input.gastoInvestimento, input.formaPagamento, input.saiuDaConta, input.lifestyleAtual,
          input.planejamentoId, input.planejamentoTipo, input.planejamentoTitulo, input.significado,
          input.docsStorageId, input.docsNome, input.valorParcela]
      );
      const id = res.rows[0].id;

      const detalhe = input.parcelado
        ? `${input.totalParcelas}x de ${brl(input.valor)}${input.parcelasIniciais ? ` · ${input.parcelasIniciais} já paga(s) antes do cadastro` : ''}`
        : `${brl(input.valor)} · ${input.categoria}${input.subcategoria ? ` (${input.subcategoria})` : ''}`;
      await logEvent(client, owner, id, 'criada', 'Saída cadastrada', detalhe, input.valor);
      if (input.boletoStorageId) {
        await logEvent(client, owner, id, 'boleto', 'Boleto anexado', input.boletoNome);
      }

      // Item 2: saída que já foi paga neste mês entra com o pagamento registrado.
      if (args.pagoEsteMes) {
        const expense = await loadExpense(owner, id, client);
        await registerPayment(client, owner, expense, { valor: input.valor, pagoEm: args.pagoEm || today }, today);
      }

      return { _id: id };
    });
  },

  'financeiro:updateSaida': async (req, args) => {
    const owner = await requireOwner(req);

    return withTransaction(async (client) => {
      const current = await loadExpense(owner, args.id, client);
      const input = normalizeInput(args, current);

      const countRes = await client.query(
        'SELECT COUNT(*)::int AS n, MAX(competencia)::text AS ultima FROM fin_expense_payments WHERE expense_id = $1',
        [current.id]
      );
      const { n: pagamentos, ultima } = countRes.rows[0];

      // Sem pagamentos registrados, o próximo vencimento acompanha a data editada.
      // Com pagamentos, recalcula a partir da última competência paga.
      let proximo = current.proximo_vencimento;
      if (pagamentos === 0) {
        proximo = input.dataVencimento;
      } else if (input.recorrencia === 'unica') {
        proximo = null;
      } else if (ultima) {
        const anchorDay = parseDate(input.dataVencimento).d;
        proximo = shiftPeriod(ultima, input.recorrencia, input.frequencia, anchorDay, 1);
      }

      await client.query(
        `UPDATE fin_expenses SET
           descricao = $1, categoria = $2, categoria_id = $3, subcategoria = $4, subcategoria_id = $5,
           tipo_valor = $6, valor_mensal = $7, valor_status = $8,
           recorrencia = $9, frequencia = $10, parcelado = $11, total_parcelas = $12, parcelas_pagas_iniciais = $13,
           data_vencimento = $14, proximo_vencimento = $15, incluso_cartao = $16, cartao_nome = $17,
           boleto_storage_id = $18, boleto_nome = $19, observacoes = $20,
           gasto_investimento = $21, forma_pagamento = $22, saiu_da_conta = $23, lifestyle_atual = $24,
           planejamento_id = $25, planejamento_tipo = $26, planejamento_titulo = $27, significado = $28,
           docs_storage_id = $29, docs_nome = $30, valor_parcela = $31, updated_at = NOW()
         WHERE id = $32 AND owner_email = $33`,
        [input.descricao, input.categoria, input.categoriaId, input.subcategoria, input.subcategoriaId,
        input.tipoValor, input.valor, input.valorStatus,
        input.recorrencia, input.frequencia, input.parcelado, input.totalParcelas, input.parcelasIniciais,
        input.dataVencimento, proximo, input.inclusoCartao, input.cartaoNome,
        input.boletoStorageId, input.boletoNome, input.observacoes,
        input.gastoInvestimento, input.formaPagamento, input.saiuDaConta, input.lifestyleAtual,
        input.planejamentoId, input.planejamentoTipo, input.planejamentoTitulo, input.significado,
        input.docsStorageId, input.docsNome, input.valorParcela, current.id, owner]
      );

      const mudancas = [];
      if (Number(current.valor_mensal) !== input.valor) mudancas.push(`valor ${brl(current.valor_mensal)} → ${brl(input.valor)}`);
      if (current.data_vencimento !== input.dataVencimento) {
        mudancas.push(`vencimento → ${input.dataVencimento.split('-').reverse().join('/')}`);
      }
      if (current.categoria !== input.categoria) mudancas.push(`categoria → ${input.categoria}`);
      await logEvent(client, owner, current.id, 'editada', 'Saída editada', mudancas.join(' · ') || null);

      if (input.boletoStorageId && input.boletoStorageId !== current.boleto_storage_id) {
        await logEvent(client, owner, current.id, 'boleto', current.boleto_storage_id ? 'Boleto substituído' : 'Boleto anexado', input.boletoNome);
      } else if (!input.boletoStorageId && current.boleto_storage_id) {
        await logEvent(client, owner, current.id, 'boleto', 'Boleto removido', current.boleto_nome);
      }

      return { _id: current.id };
    });
  },

  'financeiro:toggleSaiuDaConta': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID da saída não informado.');
    const res = await financeiroPool.query(
      `UPDATE fin_expenses
          SET saiu_da_conta = NOT COALESCE(saiu_da_conta, false), updated_at = NOW()
        WHERE id = $1 AND owner_email = $2
        RETURNING id, saiu_da_conta`,
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Saída não encontrada.', 404);
    return { _id: res.rows[0].id, saiuDaConta: res.rows[0].saiu_da_conta };
  },

  'financeiro:removeSaida': async (req, args) => {
    const owner = await requireOwner(req);
    const res = await financeiroPool.query(
      'DELETE FROM fin_expenses WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Saída não encontrada.', 404);
    return { success: true };
  },

  'financeiro:registrarPagamento': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    return withTransaction(async (client) => {
      const expense = await loadExpense(owner, args.id, client);
      const payment = await registerPayment(client, owner, expense, {
        valor: args.valor != null ? Number(args.valor) : null,
        pagoEm: args.pagoEm,
        observacao: args.observacao,
        contaId: args.contaId || null,
        contaNome: args.contaNome || null,
        formaPagamento: args.formaPagamento || null,
      }, today);
      return toConvex(payment);
    });
  },

  // Estorna o pagamento mais recente e devolve o vencimento para a competência dele.
  'financeiro:estornarPagamento': async (req, args) => {
    const owner = await requireOwner(req);
    return withTransaction(async (client) => {
      const payRes = await client.query(
        `SELECT ${PAYMENT_COLS} FROM fin_expense_payments WHERE id = $1 AND owner_email = $2 LIMIT 1`,
        [args.paymentId, owner]
      );
      const payment = payRes.rows[0];
      if (!payment) throw httpError('Pagamento não encontrado.', 404);

      const latestRes = await client.query(
        'SELECT id FROM fin_expense_payments WHERE expense_id = $1 ORDER BY competencia DESC, created_at DESC LIMIT 1',
        [payment.expense_id]
      );
      if (latestRes.rows[0]?.id !== payment.id) {
        throw httpError('Só é possível estornar o pagamento mais recente.');
      }

      await client.query('DELETE FROM fin_expense_payments WHERE id = $1', [payment.id]);
      await client.query(
        'UPDATE fin_expenses SET proximo_vencimento = $1, updated_at = NOW() WHERE id = $2',
        [payment.competencia, payment.expense_id]
      );
      const titulo = payment.parcela_numero ? `Parcela ${payment.parcela_numero} estornada` : 'Pagamento estornado';
      await logEvent(client, owner, payment.expense_id, 'estorno', titulo,
        `Competência ${payment.competencia.split('-').reverse().join('/')}`, payment.valor);
      return { success: true };
    });
  },

  'financeiro:createEntrada': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const descricao = String(args.descricao || '').trim();
    if (!descricao) throw httpError('Informe a descrição da entrada.');
    const valor = round2(Number(args.valor));
    if (!Number.isFinite(valor) || valor <= 0) throw httpError('Informe um valor maior que zero.');
    const categoria = String(args.categoria || 'Outros').trim() || 'Outros';
    const categoriaId = args.categoriaId || null;
    const subcategoriaId = args.subcategoriaId || null;
    const subcategoria = args.subcategoria ? String(args.subcategoria).trim() : null;
    const tipo = args.tipo || 'fixo';
    const data = args.data && /^\d{4}-\d{2}-\d{2}$/.test(args.data) ? args.data : today;
    const recebido = args.recebido !== false;
    const entrouNaConta = args.entrouNaConta !== undefined ? !!args.entrouNaConta : (recebido && args.entrouNaConta !== false);
    const formaPagamento = args.formaPagamento || 'pix';
    const lifestyleAtual = args.lifestyleAtual || 'estrategico';
    const planejamentoId = args.planejamentoId || null;
    const planejamentoTipo = args.planejamentoTipo || null;
    const planejamentoTitulo = args.planejamentoTitulo ? String(args.planejamentoTitulo).trim() : null;
    const significado = Math.min(10, Math.max(1, parseInt(args.significado, 10) || 8));
    const docsStorageId = args.docsStorageId || null;
    const docsNome = args.docsNome ? String(args.docsNome).trim() : null;
    const contaId = args.contaId ? String(args.contaId).trim() : null;
    const contaNome = args.contaNome ? String(args.contaNome).trim() : null;
    const recorrencia = ['unica', 'mensal'].includes(args.recorrencia) ? args.recorrencia : 'unica';
    const observacoes = args.observacoes ? String(args.observacoes).trim() : null;

    const res = await financeiroPool.query(
      `INSERT INTO fin_incomes (
         owner_email, descricao, categoria, categoria_id, subcategoria, subcategoria_id, tipo,
         valor, data, recebido, entrou_na_conta, forma_pagamento, lifestyle_atual,
         planejamento_id, planejamento_tipo, planejamento_titulo, significado,
         docs_storage_id, docs_nome, conta_id, conta_nome, recorrencia, observacoes)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $20, $21, $22, $23)
       RETURNING id`,
      [owner, descricao, categoria, categoriaId, subcategoria, subcategoriaId, tipo,
        valor, data, recebido, entrouNaConta, formaPagamento, lifestyleAtual,
        planejamentoId, planejamentoTipo, planejamentoTitulo, significado,
        docsStorageId, docsNome, contaId, contaNome, recorrencia, observacoes]
    );
    if (entrouNaConta && (contaId || contaNome)) {
      await adjustContaSaldo(owner, contaId, contaNome, valor);
    }
    return { _id: res.rows[0].id };
  },

  'financeiro:updateEntrada': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID da entrada não informado.');
    const currentRes = await financeiroPool.query(
      `SELECT ${INCOME_COLS} FROM fin_incomes WHERE id = $1 AND owner_email = $2`,
      [args.id, owner]
    );
    const cur = currentRes.rows[0];
    if (!cur) throw httpError('Entrada não encontrada.', 404);

    const descricao = args.descricao !== undefined ? String(args.descricao).trim() : cur.descricao;
    if (!descricao) throw httpError('Informe a descrição da entrada.');
    const valor = args.valor !== undefined ? round2(Number(args.valor)) : Number(cur.valor);
    if (!Number.isFinite(valor) || valor <= 0) throw httpError('Informe um valor maior que zero.');
    const categoria = args.categoria !== undefined ? (String(args.categoria).trim() || 'Outros') : cur.categoria;
    const categoriaId = args.categoriaId !== undefined ? args.categoriaId : cur.categoria_id;
    const subcategoriaId = args.subcategoriaId !== undefined ? args.subcategoriaId : cur.subcategoria_id;
    const subcategoria = args.subcategoria !== undefined ? (args.subcategoria ? String(args.subcategoria).trim() : null) : cur.subcategoria;
    const tipo = args.tipo !== undefined ? args.tipo : (cur.tipo || 'fixo');
    const data = args.data !== undefined && /^\d{4}-\d{2}-\d{2}$/.test(args.data) ? args.data : cur.data;
    const recebido = args.recebido !== undefined ? !!args.recebido : cur.recebido;
    const entrouNaConta = args.entrouNaConta !== undefined ? !!args.entrouNaConta : !!cur.entrou_na_conta;
    const formaPagamento = args.formaPagamento !== undefined ? args.formaPagamento : (cur.forma_pagamento || 'pix');
    const lifestyleAtual = args.lifestyleAtual !== undefined ? args.lifestyleAtual : (cur.lifestyle_atual || 'estrategico');
    const planejamentoId = args.planejamentoId !== undefined ? args.planejamentoId : cur.planejamento_id;
    const planejamentoTipo = args.planejamentoTipo !== undefined ? args.planejamentoTipo : cur.planejamento_tipo;
    const planejamentoTitulo = args.planejamentoTitulo !== undefined ? (args.planejamentoTitulo ? String(args.planejamentoTitulo).trim() : null) : cur.planejamento_titulo;
    const significado = args.significado !== undefined ? Math.min(10, Math.max(1, parseInt(args.significado, 10) || 8)) : (cur.significado || 8);
    const docsStorageId = args.docsStorageId !== undefined ? args.docsStorageId : cur.docs_storage_id;
    const docsNome = args.docsNome !== undefined ? (args.docsNome ? String(args.docsNome).trim() : null) : cur.docs_nome;
    const contaId = args.contaId !== undefined ? (args.contaId ? String(args.contaId).trim() : null) : cur.conta_id;
    const contaNome = args.contaNome !== undefined ? (args.contaNome ? String(args.contaNome).trim() : null) : cur.conta_nome;
    const recorrencia = args.recorrencia !== undefined ? args.recorrencia : cur.recorrencia;
    const observacoes = args.observacoes !== undefined ? (args.observacoes ? String(args.observacoes).trim() : null) : cur.observacoes;

    await financeiroPool.query(
      `UPDATE fin_incomes
          SET descricao = $1, categoria = $2, categoria_id = $3, subcategoria = $4, subcategoria_id = $5, tipo = $6,
              valor = $7, data = $8, recebido = $9, entrou_na_conta = $10, forma_pagamento = $11, lifestyle_atual = $12,
              planejamento_id = $13, planejamento_tipo = $14, planejamento_titulo = $15, significado = $16,
              docs_storage_id = $17, docs_nome = $18, conta_id = $19, conta_nome = $20, recorrencia = $21, observacoes = $22, updated_at = NOW()
        WHERE id = $23 AND owner_email = $24`,
      [descricao, categoria, categoriaId, subcategoria, subcategoriaId, tipo,
        valor, data, recebido, entrouNaConta, formaPagamento, lifestyleAtual,
        planejamentoId, planejamentoTipo, planejamentoTitulo, significado,
        docsStorageId, docsNome, contaId, contaNome, recorrencia, observacoes, cur.id, owner]
    );
    if (cur.entrou_na_conta && (cur.conta_id || cur.conta_nome)) {
      await adjustContaSaldo(owner, cur.conta_id, cur.conta_nome, -Number(cur.valor));
    }
    if (entrouNaConta && (contaId || contaNome)) {
      await adjustContaSaldo(owner, contaId, contaNome, valor);
    }
    return { _id: cur.id };
  },

  'financeiro:toggleEntrouNaConta': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID da entrada não informado.');
    const res = await financeiroPool.query(
      `UPDATE fin_incomes
          SET entrou_na_conta = NOT COALESCE(entrou_na_conta, false), updated_at = NOW()
        WHERE id = $1 AND owner_email = $2
        RETURNING id, entrou_na_conta, valor::float8 AS valor, conta_id, conta_nome`,
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Entrada não encontrada.', 404);
    const row = res.rows[0];
    if (row.conta_id || row.conta_nome) {
      await adjustContaSaldo(owner, row.conta_id, row.conta_nome, row.entrou_na_conta ? Number(row.valor) : -Number(row.valor));
    }
    return { _id: row.id, entrouNaConta: row.entrou_na_conta };
  },

  'financeiro:removeEntrada': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID da entrada não informado.');
    const res = await financeiroPool.query(
      'DELETE FROM fin_incomes WHERE id = $1 AND owner_email = $2 RETURNING id, entrou_na_conta, valor::float8 AS valor, conta_id, conta_nome',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Entrada não encontrada.', 404);
    const row = res.rows[0];
    if (row.entrou_na_conta && (row.conta_id || row.conta_nome)) {
      await adjustContaSaldo(owner, row.conta_id, row.conta_nome, -Number(row.valor));
    }
    return { success: true };
  },

  // ── Categorias & Subcategorias (CRUD + Reseed) ─────────────────────────────

  'financeiro:createCategoria': async (req, args) => {
    const owner = await requireOwner(req);
    const nome = String(args.nome || '').trim();
    if (!nome) throw httpError('Informe o nome da categoria.');
    const icone = String(args.icone || 'category').trim();
    const cor = String(args.cor || '#8B5CF6').trim();
    const tipo = ['fixo', 'variavel', 'investimento', 'desejo'].includes(args.tipo) ? args.tipo : 'variavel';
    const felicidade = Math.min(10, Math.max(1, parseInt(args.felicidade, 10) || 8));
    const significado = Math.min(10, Math.max(1, parseInt(args.significado, 10) || 8));
    const orcamentoMensal = round2(Number(args.orcamentoMensal) || 0);
    const orcMaxRaw = round2(Number(args.orcamentoMaximo) || 0);
    const orcamentoMaximo = orcMaxRaw > 0 ? orcMaxRaw : (orcamentoMensal > 0 ? round2(orcamentoMensal * 1.25) : 0);
    const ordem = parseInt(args.ordem, 10) || 0;

    const res = await financeiroPool.query(
      `INSERT INTO fin_categorias (owner_email, nome, icone, cor, tipo, felicidade, significado, orcamento_mensal, orcamento_maximo, ordem)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10) RETURNING id`,
      [owner, nome, icone, cor, tipo, felicidade, significado, orcamentoMensal, orcamentoMaximo, ordem]
    );
    return { _id: res.rows[0].id };
  },

  'financeiro:updateCategoria': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID da categoria não informado.');
    const curRes = await financeiroPool.query(
      'SELECT * FROM fin_categorias WHERE id = $1 AND owner_email = $2',
      [args.id, owner]
    );
    const cur = curRes.rows[0];
    if (!cur) throw httpError('Categoria não encontrada.', 404);

    const nome = args.nome !== undefined ? String(args.nome).trim() : cur.nome;
    if (!nome) throw httpError('Informe o nome da categoria.');
    const icone = args.icone !== undefined ? String(args.icone).trim() : cur.icone;
    const cor = args.cor !== undefined ? String(args.cor).trim() : cur.cor;
    const tipo = args.tipo !== undefined ? args.tipo : cur.tipo;
    const felicidade = args.felicidade !== undefined ? Math.min(10, Math.max(1, parseInt(args.felicidade, 10) || 8)) : cur.felicidade;
    const significado = args.significado !== undefined ? Math.min(10, Math.max(1, parseInt(args.significado, 10) || 8)) : cur.significado;
    const orcamentoMensal = args.orcamentoMensal !== undefined ? round2(Number(args.orcamentoMensal) || 0) : Number(cur.orcamento_mensal);
    const orcMaxArg = args.orcamentoMaximo !== undefined ? round2(Number(args.orcamentoMaximo) || 0) : Number(cur.orcamento_maximo);
    const orcamentoMaximo = orcMaxArg > 0 ? orcMaxArg : (orcamentoMensal > 0 ? round2(orcamentoMensal * 1.25) : 0);
    const ordem = args.ordem !== undefined ? (parseInt(args.ordem, 10) || 0) : cur.ordem;
    const ativo = args.ativo !== undefined ? !!args.ativo : cur.ativo;

    await financeiroPool.query(
      `UPDATE fin_categorias
          SET nome = $1, icone = $2, cor = $3, tipo = $4, felicidade = $5, significado = $6,
              orcamento_mensal = $7, orcamento_maximo = $8, ordem = $9, ativo = $10, updated_at = NOW()
        WHERE id = $11 AND owner_email = $12`,
      [nome, icone, cor, tipo, felicidade, significado, orcamentoMensal, orcamentoMaximo, ordem, ativo, cur.id, owner]
    );
    return { _id: cur.id };
  },

  'financeiro:deleteCategoria': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID da categoria não informado.');
    const res = await financeiroPool.query(
      'DELETE FROM fin_categorias WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Categoria não encontrada.', 404);
    return { success: true };
  },

  'financeiro:createSubcategoria': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.categoriaId) throw httpError('Categoria pai não informada.');
    const nome = String(args.nome || '').trim();
    if (!nome) throw httpError('Informe o nome da subcategoria.');
    const tipo = ['fixo', 'variavel', 'investimento', 'desejo'].includes(args.tipo) ? args.tipo : 'variavel';
    const felicidade = Math.min(10, Math.max(1, parseInt(args.felicidade, 10) || 8));
    const significado = Math.min(10, Math.max(1, parseInt(args.significado, 10) || 8));
    const orcamentoMensal = round2(Number(args.orcamentoMensal) || 0);
    const orcMaxRaw = round2(Number(args.orcamentoMaximo) || 0);
    const orcamentoMaximo = orcMaxRaw > 0 ? orcMaxRaw : (orcamentoMensal > 0 ? round2(orcamentoMensal * 1.25) : 0);
    const ordem = parseInt(args.ordem, 10) || 0;

    const res = await financeiroPool.query(
      `INSERT INTO fin_subcategorias (categoria_id, owner_email, nome, tipo, felicidade, significado, orcamento_mensal, orcamento_maximo, ordem)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9) RETURNING id`,
      [args.categoriaId, owner, nome, tipo, felicidade, significado, orcamentoMensal, orcamentoMaximo, ordem]
    );
    return { _id: res.rows[0].id };
  },

  'financeiro:updateSubcategoria': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID da subcategoria não informado.');
    const curRes = await financeiroPool.query(
      'SELECT * FROM fin_subcategorias WHERE id = $1 AND owner_email = $2',
      [args.id, owner]
    );
    const cur = curRes.rows[0];
    if (!cur) throw httpError('Subcategoria não encontrada.', 404);

    const nome = args.nome !== undefined ? String(args.nome).trim() : cur.nome;
    if (!nome) throw httpError('Informe o nome da subcategoria.');
    const tipo = args.tipo !== undefined ? args.tipo : cur.tipo;
    const felicidade = args.felicidade !== undefined ? Math.min(10, Math.max(1, parseInt(args.felicidade, 10) || 8)) : cur.felicidade;
    const significado = args.significado !== undefined ? Math.min(10, Math.max(1, parseInt(args.significado, 10) || 8)) : cur.significado;
    const orcamentoMensal = args.orcamentoMensal !== undefined ? round2(Number(args.orcamentoMensal) || 0) : Number(cur.orcamento_mensal);
    const orcMaxArg = args.orcamentoMaximo !== undefined ? round2(Number(args.orcamentoMaximo) || 0) : Number(cur.orcamento_maximo);
    const orcamentoMaximo = orcMaxArg > 0 ? orcMaxArg : (orcamentoMensal > 0 ? round2(orcamentoMensal * 1.25) : 0);
    const ordem = args.ordem !== undefined ? (parseInt(args.ordem, 10) || 0) : cur.ordem;
    const ativo = args.ativo !== undefined ? !!args.ativo : cur.ativo;

    await financeiroPool.query(
      `UPDATE fin_subcategorias
          SET nome = $1, tipo = $2, felicidade = $3, significado = $4,
              orcamento_mensal = $5, orcamento_maximo = $6, ordem = $7, ativo = $8, updated_at = NOW()
        WHERE id = $9 AND owner_email = $10`,
      [nome, tipo, felicidade, significado, orcamentoMensal, orcamentoMaximo, ordem, ativo, cur.id, owner]
    );
    return { _id: cur.id };
  },

  'financeiro:deleteSubcategoria': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID da subcategoria não informado.');
    const res = await financeiroPool.query(
      'DELETE FROM fin_subcategorias WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Subcategoria não encontrada.', 404);
    return { success: true };
  },

  'financeiro:reseedCategorias': async (req) => {
    const owner = await requireOwner(req);
    await financeiroPool.query('DELETE FROM fin_categorias WHERE owner_email = $1', [owner]);
    await ensureDefaultCategorias(owner);
    return { success: true };
  },

  // ── Investimentos & Aportes (CRUD + Toggles) ───────────────────────────────

  'financeiro:createInvestimento': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const descricao = String(args.descricao || '').trim();
    if (!descricao) throw httpError('Informe a descrição do investimento.');
    const valor = round2(Number(args.valor));
    if (!Number.isFinite(valor) || valor <= 0) throw httpError('Informe um valor de aporte maior que zero.');

    const categoria = String(args.categoria || 'Investimentos').trim() || 'Investimentos';
    const categoriaId = args.categoriaId || null;
    const subcategoriaId = args.subcategoriaId || null;
    const subcategoria = args.subcategoria ? String(args.subcategoria).trim() : 'Meta';
    const tipo = args.tipo || 'investimento';
    const data = args.data && /^\d{4}-\d{2}-\d{2}$/.test(args.data) ? args.data : today;
    const dataVencimento = args.dataVencimento && /^\d{4}-\d{2}-\d{2}$/.test(args.dataVencimento) ? args.dataVencimento : null;
    const investidoNaConta = args.investidoNaConta !== undefined ? !!args.investidoNaConta : false;
    const saiuDaConta = args.saiuDaConta !== undefined ? !!args.saiuDaConta : false;
    const formaPagamento = args.formaPagamento || 'pix';
    const lifestyleAtual = args.lifestyleAtual || 'estrategico';
    const instituicao = args.instituicao ? String(args.instituicao).trim() : null;
    const planejamentoId = args.planejamentoId || null;
    const planejamentoTipo = args.planejamentoTipo || null;
    const planejamentoTitulo = args.planejamentoTitulo ? String(args.planejamentoTitulo).trim() : null;
    const significado = Math.min(10, Math.max(1, parseInt(args.significado, 10) || 10));
    const recorrencia = ['mensal', 'unica'].includes(args.recorrencia) ? args.recorrencia : 'mensal';
    const docsStorageId = args.docsStorageId || null;
    const docsNome = args.docsNome ? String(args.docsNome).trim() : null;
    const observacoes = args.observacoes ? String(args.observacoes).trim() : null;

    const res = await financeiroPool.query(
      `INSERT INTO fin_investments (
         owner_email, descricao, categoria, categoria_id, subcategoria, subcategoria_id, tipo,
         valor, data, data_vencimento, investido_na_conta, saiu_da_conta, forma_pagamento,
         lifestyle_atual, instituicao, planejamento_id, planejamento_tipo, planejamento_titulo,
         significado, recorrencia, docs_storage_id, docs_nome, observacoes)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $20, $21, $22, $23)
       RETURNING id`,
      [owner, descricao, categoria, categoriaId, subcategoria, subcategoriaId, tipo,
        valor, data, dataVencimento, investidoNaConta, saiuDaConta, formaPagamento,
        lifestyleAtual, instituicao, planejamentoId, planejamentoTipo, planejamentoTitulo,
        significado, recorrencia, docsStorageId, docsNome, observacoes]
    );
    return { _id: res.rows[0].id };
  },

  'financeiro:updateInvestimento': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID do investimento não informado.');
    const currentRes = await financeiroPool.query(
      `SELECT ${INVESTMENT_COLS} FROM fin_investments WHERE id = $1 AND owner_email = $2`,
      [args.id, owner]
    );
    const cur = currentRes.rows[0];
    if (!cur) throw httpError('Investimento não encontrado.', 404);

    const descricao = args.descricao !== undefined ? String(args.descricao).trim() : cur.descricao;
    if (!descricao) throw httpError('Informe a descrição do investimento.');
    const valor = args.valor !== undefined ? round2(Number(args.valor)) : Number(cur.valor);
    if (!Number.isFinite(valor) || valor <= 0) throw httpError('Informe um valor de aporte maior que zero.');

    const categoria = args.categoria !== undefined ? (String(args.categoria).trim() || 'Investimentos') : cur.categoria;
    const categoriaId = args.categoriaId !== undefined ? args.categoriaId : cur.categoria_id;
    const subcategoriaId = args.subcategoriaId !== undefined ? args.subcategoriaId : cur.subcategoria_id;
    const subcategoria = args.subcategoria !== undefined ? (args.subcategoria ? String(args.subcategoria).trim() : 'Meta') : cur.subcategoria;
    const tipo = args.tipo !== undefined ? args.tipo : (cur.tipo || 'investimento');
    const data = args.data !== undefined && /^\d{4}-\d{2}-\d{2}$/.test(args.data) ? args.data : cur.data;
    const dataVencimento = args.dataVencimento !== undefined && /^\d{4}-\d{2}-\d{2}$/.test(args.dataVencimento) ? args.dataVencimento : cur.data_vencimento;
    const investidoNaConta = args.investidoNaConta !== undefined ? !!args.investidoNaConta : !!cur.investido_na_conta;
    const saiuDaConta = args.saiuDaConta !== undefined ? !!args.saiuDaConta : !!cur.saiu_da_conta;
    const formaPagamento = args.formaPagamento !== undefined ? args.formaPagamento : (cur.forma_pagamento || 'pix');
    const lifestyleAtual = args.lifestyleAtual !== undefined ? args.lifestyleAtual : (cur.lifestyle_atual || 'estrategico');
    const instituicao = args.instituicao !== undefined ? (args.instituicao ? String(args.instituicao).trim() : null) : cur.instituicao;
    const planejamentoId = args.planejamentoId !== undefined ? args.planejamentoId : cur.planejamento_id;
    const planejamentoTipo = args.planejamentoTipo !== undefined ? args.planejamentoTipo : cur.planejamento_tipo;
    const planejamentoTitulo = args.planejamentoTitulo !== undefined ? (args.planejamentoTitulo ? String(args.planejamentoTitulo).trim() : null) : cur.planejamento_titulo;
    const significado = args.significado !== undefined ? Math.min(10, Math.max(1, parseInt(args.significado, 10) || 10)) : (cur.significado || 10);
    const recorrencia = args.recorrencia !== undefined ? args.recorrencia : cur.recorrencia;
    const docsStorageId = args.docsStorageId !== undefined ? args.docsStorageId : cur.docs_storage_id;
    const docsNome = args.docsNome !== undefined ? (args.docsNome ? String(args.docsNome).trim() : null) : cur.docs_nome;
    const observacoes = args.observacoes !== undefined ? (args.observacoes ? String(args.observacoes).trim() : null) : cur.observacoes;

    await financeiroPool.query(
      `UPDATE fin_investments
          SET descricao = $1, categoria = $2, categoria_id = $3, subcategoria = $4, subcategoria_id = $5, tipo = $6,
              valor = $7, data = $8, data_vencimento = $9, investido_na_conta = $10, saiu_da_conta = $11, forma_pagamento = $12,
              lifestyle_atual = $13, instituicao = $14, planejamento_id = $15, planejamento_tipo = $16, planejamento_titulo = $17,
              significado = $18, recorrencia = $19, docs_storage_id = $20, docs_nome = $21, observacoes = $22, updated_at = NOW()
        WHERE id = $23 AND owner_email = $24`,
      [descricao, categoria, categoriaId, subcategoria, subcategoriaId, tipo,
        valor, data, dataVencimento, investidoNaConta, saiuDaConta, formaPagamento,
        lifestyleAtual, instituicao, planejamentoId, planejamentoTipo, planejamentoTitulo,
        significado, recorrencia, docsStorageId, docsNome, observacoes, cur.id, owner]
    );
    return { _id: cur.id };
  },

  'financeiro:deleteInvestimento': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID do investimento não informado.');
    const res = await financeiroPool.query(
      'DELETE FROM fin_investments WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Investimento não encontrado.', 404);
    return { success: true };
  },

  'financeiro:toggleInvestidoNaConta': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID do investimento não informado.');
    const res = await financeiroPool.query(
      `UPDATE fin_investments
          SET investido_na_conta = NOT COALESCE(investido_na_conta, false), updated_at = NOW()
        WHERE id = $1 AND owner_email = $2
        RETURNING id, investido_na_conta`,
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Investimento não encontrado.', 404);
    return { _id: res.rows[0].id, investidoNaConta: res.rows[0].investido_na_conta };
  },

  'financeiro:toggleSaiuDaContaInvestimento': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID do investimento não informado.');
    const res = await financeiroPool.query(
      `UPDATE fin_investments
          SET saiu_da_conta = NOT COALESCE(saiu_da_conta, false), updated_at = NOW()
        WHERE id = $1 AND owner_email = $2
        RETURNING id, saiu_da_conta`,
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Investimento não encontrado.', 404);
    return { _id: res.rows[0].id, saiuDaConta: res.rows[0].saiu_da_conta };
  },

  // ── Módulo de Planejamento Financeiro / Desejos & Metas (Notion DB) ─────────

  'financeiro:savePlanejamento': async (req, args) => {
    const owner = await requireOwner(req);
    const desejoPrincipal = (args.desejoPrincipal || '').trim();
    if (!desejoPrincipal) throw httpError('O desejo principal / nome do plano é obrigatório.');

    const valor = Math.max(0, Number(args.valor) || 0);
    const totalEconomizado = Math.max(0, Number(args.totalEconomizado ?? args.economias) || 0);
    const investimento = Math.max(0, Number(args.investimento) || 0);
    const totalParcelas = Math.max(1, Number(args.totalParcelas) || 1);
    const significado = Math.min(10, Math.max(1, Number(args.significado) || 8));
    const tipo = (args.tipo || 'compra').trim();
    const prioridade = (args.prioridade || 'media').trim().toLowerCase();
    const expectativa = (args.expectativa && /^\d{4}-\d{2}-\d{2}$/.test(args.expectativa)) ? args.expectativa : null;
    const janelaOportunidade = (args.janelaOportunidade || '').trim() || null;
    const objetivo = (args.objetivo || '').trim() || null;
    const opcoes = (args.opcoes || '').trim() || null;
    const observacoes = (args.observacoes || '').trim() || null;
    const url = (args.url || '').trim() || null;
    const link = (args.link || '').trim() || null;
    const concluido = args.concluido === true;

    let res;
    if (args.id) {
      res = await financeiroPool.query(
        `UPDATE fin_planejamentos
            SET desejo_principal = $1, tipo = $2, prioridade = $3, expectativa = $4,
                janela_oportunidade = $5, valor = $6, total_economizado = $7, investimento = $8,
                total_parcelas = $9, significado = $10, objetivo = $11, opcoes = $12,
                observacoes = $13, url = $14, link = $15, concluido = $16, updated_at = NOW()
          WHERE id = $17 AND owner_email = $18
          RETURNING ${PLANEJAMENTO_COLS}`,
        [
          desejoPrincipal, tipo, prioridade, expectativa,
          janelaOportunidade, valor, totalEconomizado, investimento,
          totalParcelas, significado, objetivo, opcoes,
          observacoes, url, link, concluido,
          args.id, owner,
        ]
      );
      if (!res.rows[0]) throw httpError('Planejamento não encontrado para edição.', 404);
    } else {
      res = await financeiroPool.query(
        `INSERT INTO fin_planejamentos (
           owner_email, desejo_principal, tipo, prioridade, expectativa,
           janela_oportunidade, valor, total_economizado, investimento,
           total_parcelas, significado, objetivo, opcoes, observacoes,
           url, link, concluido
         ) VALUES (
           $1, $2, $3, $4, $5,
           $6, $7, $8, $9,
           $10, $11, $12, $13, $14,
           $15, $16, $17
         ) RETURNING ${PLANEJAMENTO_COLS}`,
        [
          owner, desejoPrincipal, tipo, prioridade, expectativa,
          janelaOportunidade, valor, totalEconomizado, investimento,
          totalParcelas, significado, objetivo, opcoes, observacoes,
          url, link, concluido,
        ]
      );
    }

    return decoratePlanejamento(res.rows[0], todayStr());
  },

  'financeiro:deletePlanejamento': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID do planejamento não informado.');
    const res = await financeiroPool.query(
      'DELETE FROM fin_planejamentos WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Planejamento não encontrado.', 404);
    return { success: true };
  },

  'financeiro:togglePlanejamentoConcluido': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID do planejamento não informado.');
    const res = await financeiroPool.query(
      `UPDATE fin_planejamentos
          SET concluido = NOT COALESCE(concluido, false), updated_at = NOW()
        WHERE id = $1 AND owner_email = $2
        RETURNING ${PLANEJAMENTO_COLS}`,
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Planejamento não encontrado.', 404);
    return decoratePlanejamento(res.rows[0], todayStr());
  },

  'financeiro:adicionarAportePlanejamento': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID do planejamento não informado.');
    const valorAporte = Number(args.valor) || 0;
    if (valorAporte <= 0) throw httpError('Valor do aporte deve ser positivo.');

    const res = await financeiroPool.query(
      `UPDATE fin_planejamentos
          SET total_economizado = total_economizado + $1, updated_at = NOW()
        WHERE id = $2 AND owner_email = $3
        RETURNING ${PLANEJAMENTO_COLS}`,
      [valorAporte, args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Planejamento não encontrado.', 404);
    return decoratePlanejamento(res.rows[0], todayStr());
  },

  // ── Módulo de Contas Bancárias (Notion DB) ─────────────────────────────────

  'financeiro:saveConta': async (req, args) => {
    const owner = await requireOwner(req);
    const nome = (args.nome || '').trim();
    if (!nome) throw httpError('Nome da conta é obrigatório.');

    const saldoAtual = Number(args.saldoAtual ?? args.saldoDaConta) || 0;
    const creditoDisponivel = Math.max(0, Number(args.creditoDisponivel) || 0);
    const investidoNaConta = Math.max(0, Number(args.investidoNaConta) || 0);
    const ativa = args.ativa !== false;
    const icone = (args.icone || 'account_balance').trim();
    const cor = (args.cor || '#8B5CF6').trim();
    const instituicao = (args.instituicao || '').trim() || null;
    const tipoConta = (args.tipoConta || 'corrente').trim();
    const observacoes = (args.observacoes || '').trim() || null;
    const ordem = Number(args.ordem) || 0;

    let res;
    if (args.id) {
      res = await financeiroPool.query(
        `UPDATE fin_contas
            SET nome = $1, ativa = $2, saldo_atual = $3, credito_disponivel = $4,
                investido_na_conta = $5, icone = $6, cor = $7, instituicao = $8,
                tipo_conta = $9, observacoes = $10, ordem = $11, updated_at = NOW()
          WHERE id = $12 AND owner_email = $13
          RETURNING ${CONTA_COLS}`,
        [
          nome, ativa, saldoAtual, creditoDisponivel,
          investidoNaConta, icone, cor, instituicao,
          tipoConta, observacoes, ordem,
          args.id, owner,
        ]
      );
      if (!res.rows[0]) throw httpError('Conta não encontrada para edição.', 404);
    } else {
      res = await financeiroPool.query(
        `INSERT INTO fin_contas (
           owner_email, nome, ativa, saldo_atual, credito_disponivel,
           investido_na_conta, icone, cor, instituicao, tipo_conta,
           observacoes, ordem
         ) VALUES (
           $1, $2, $3, $4, $5,
           $6, $7, $8, $9, $10,
           $11, $12
         ) RETURNING ${CONTA_COLS}`,
        [
          owner, nome, ativa, saldoAtual, creditoDisponivel,
          investidoNaConta, icone, cor, instituicao, tipoConta,
          observacoes, ordem,
        ]
      );
    }

    return decorateConta(res.rows[0]);
  },

  'financeiro:deleteConta': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID da conta não informado.');
    const res = await financeiroPool.query(
      'DELETE FROM fin_contas WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Conta não encontrada.', 404);
    return { success: true };
  },

  'financeiro:toggleContaAtiva': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID da conta não informado.');
    const res = await financeiroPool.query(
      `UPDATE fin_contas
          SET ativa = NOT COALESCE(ativa, true), updated_at = NOW()
        WHERE id = $1 AND owner_email = $2
        RETURNING ${CONTA_COLS}`,
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Conta não encontrada.', 404);
    return decorateConta(res.rows[0]);
  },

  'financeiro:ajustarSaldoConta': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID da conta não informado.');
    const novoSaldo = Number(args.saldo ?? args.saldoAtual ?? args.saldoDaConta) || 0;
    const res = await financeiroPool.query(
      `UPDATE fin_contas
          SET saldo_atual = $1, updated_at = NOW()
        WHERE id = $2 AND owner_email = $3
        RETURNING ${CONTA_COLS}`,
      [novoSaldo, args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Conta não encontrada.', 404);
    return decorateConta(res.rows[0]);
  },

  // ── 📈 Ativos Geradores de Caixa (Investimentos) ────────────────────────────

  'financeiro:saveAtivoCaixa': async (req, args) => {
    const owner = await requireOwner(req);
    const nome = String(args.nome || '').trim();
    if (!nome) throw httpError('Nome do ativo é obrigatório.');
    const categoria = String(args.categoria || 'fundos_imobiliarios').trim();
    const valorInvestido = Number(args.valorInvestido) || 0;
    const rendaMensal = Number(args.rendaMensal) || 0;
    const taxaAnualPct = args.taxaAnualPct !== undefined && args.taxaAnualPct !== null
      ? Number(args.taxaAnualPct) || 0
      : (valorInvestido > 0 ? Math.round(((rendaMensal * 12) / valorInvestido) * 10000) / 100 : 0);
    const instituicao = args.instituicao ? String(args.instituicao).trim() : null;
    const observacoes = args.observacoes ? String(args.observacoes).trim() : null;
    const ativo = args.ativo !== false;

    const cols = `id, nome, categoria,
      valor_investido::float8 AS "valorInvestido",
      renda_mensal::float8 AS "rendaMensal",
      taxa_anual_pct::float8 AS "taxaAnualPct",
      instituicao, observacoes, ativo,
      created_at AS "createdAt", updated_at AS "updatedAt"`;

    if (args.id) {
      const res = await financeiroPool.query(
        `UPDATE fin_ativos_caixa
            SET nome = $1, categoria = $2, valor_investido = $3, renda_mensal = $4,
                taxa_anual_pct = $5, instituicao = $6, observacoes = $7, ativo = $8, updated_at = NOW()
          WHERE id = $9 AND owner_email = $10
          RETURNING ${cols}`,
        [nome, categoria, valorInvestido, rendaMensal, taxaAnualPct, instituicao, observacoes, ativo, args.id, owner]
      );
      if (!res.rows[0]) throw httpError('Ativo não encontrado.', 404);
      return res.rows[0];
    }

    const res = await financeiroPool.query(
      `INSERT INTO fin_ativos_caixa
         (owner_email, nome, categoria, valor_investido, renda_mensal, taxa_anual_pct, instituicao, observacoes, ativo)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
       RETURNING ${cols}`,
      [owner, nome, categoria, valorInvestido, rendaMensal, taxaAnualPct, instituicao, observacoes, ativo]
    );
    return res.rows[0];
  },

  'financeiro:deleteAtivoCaixa': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID do ativo não informado.');
    const res = await financeiroPool.query(
      'DELETE FROM fin_ativos_caixa WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Ativo não encontrado.', 404);
    return { success: true };
  },

  'financeiro:toggleAtivoCaixa': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID do ativo não informado.');
    const res = await financeiroPool.query(
      `UPDATE fin_ativos_caixa
          SET ativo = NOT COALESCE(ativo, true), updated_at = NOW()
        WHERE id = $1 AND owner_email = $2
        RETURNING id, ativo`,
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Ativo não encontrado.', 404);
    return res.rows[0];
  },

  // ── 🚀 Rendimentos Ativos (Big Money R$ 100k+ / Good Money R$ 10k+) ─────────

  'financeiro:saveRendimentoAtivo': async (req, args) => {
    const owner = await requireOwner(req);
    const nome = String(args.nome || '').trim();
    if (!nome) throw httpError('Nome da fonte de receita é obrigatório.');
    const valorMensal = Number(args.valorMensal) || 0;
    const potencialMensal = Number(args.potencialMensal) || 0;
    let faixa = String(args.faixa || '').trim();
    if (!['big_money', 'good_money', 'base'].includes(faixa)) {
      faixa = valorMensal >= 100000 ? 'big_money' : (valorMensal >= 10000 ? 'good_money' : 'base');
    }
    const categoria = String(args.categoria || 'Serviço / Consultoria').trim();
    const habilidadeChave = args.habilidadeChave ? String(args.habilidadeChave).trim() : null;
    const status = ['ativo', 'em_escala', 'pausado'].includes(args.status) ? args.status : 'ativo';
    const observacoes = args.observacoes ? String(args.observacoes).trim() : null;

    const cols = `id, nome, faixa,
      valor_mensal::float8 AS "valorMensal",
      potencial_mensal::float8 AS "potencialMensal",
      categoria,
      habilidade_chave AS "habilidadeChave",
      status, observacoes,
      created_at AS "createdAt", updated_at AS "updatedAt"`;

    if (args.id) {
      const res = await financeiroPool.query(
        `UPDATE fin_rendimentos_ativos
            SET nome = $1, faixa = $2, valor_mensal = $3, potencial_mensal = $4,
                categoria = $5, habilidade_chave = $6, status = $7, observacoes = $8, updated_at = NOW()
          WHERE id = $9 AND owner_email = $10
          RETURNING ${cols}`,
        [nome, faixa, valorMensal, potencialMensal, categoria, habilidadeChave, status, observacoes, args.id, owner]
      );
      if (!res.rows[0]) throw httpError('Rendimento não encontrado.', 404);
      return res.rows[0];
    }

    const res = await financeiroPool.query(
      `INSERT INTO fin_rendimentos_ativos
         (owner_email, nome, faixa, valor_mensal, potencial_mensal, categoria, habilidade_chave, status, observacoes)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
       RETURNING ${cols}`,
      [owner, nome, faixa, valorMensal, potencialMensal, categoria, habilidadeChave, status, observacoes]
    );
    return res.rows[0];
  },

  'financeiro:deleteRendimentoAtivo': async (req, args) => {
    const owner = await requireOwner(req);
    if (!args.id) throw httpError('ID do rendimento não informado.');
    const res = await financeiroPool.query(
      'DELETE FROM fin_rendimentos_ativos WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Rendimento não encontrado.', 404);
    return { success: true };
  },

  'financeiro:widgetLancarGasto': async (req, args) => {
    const email = String(args?.email || '').toLowerCase().trim();
    const key = String(args?.key || '').trim();
    if (!validarWidgetKey(email, key)) {
      throw httpError('Chave do widget inválida.', 401);
    }
    const today = todayStr();
    const jaPago = args?.jaPago !== false;
    const input = normalizeInput({
      descricao: args?.descricao || 'Gasto rápido',
      categoria: args?.categoria || 'Outros',
      subcategoria: args?.subcategoria || null,
      tipoValor: 'variavel',
      valorMensal: args?.valor ?? args?.valorMensal,
      valorStatus: 'confirmado',
      parcelado: false,
      recorrencia: 'unica',
      frequencia: 1,
      dataVencimento: args?.dataVencimento || today,
      inclusoCartao: Boolean(args?.inclusoCartao),
      observacoes: args?.observacoes || 'Lançado via Widget iPhone',
    });

    return withTransaction(async (client) => {
      const res = await client.query(
        `INSERT INTO fin_expenses (
           owner_email, descricao, categoria, categoria_id, subcategoria, subcategoria_id,
           tipo_valor, valor_mensal, valor_status, recorrencia, frequencia,
           parcelado, total_parcelas, parcelas_pagas_iniciais, data_vencimento, proximo_vencimento,
           incluso_cartao, cartao_nome, boleto_storage_id, boleto_nome, observacoes,
           gasto_investimento, forma_pagamento, saiu_da_conta, lifestyle_atual, planejamento_id,
           planejamento_tipo, planejamento_titulo, significado, docs_storage_id, docs_nome, valor_parcela)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$15,$16,$17,$18,$19,$20,$21,$22,$23,$24,$25,$26,$27,$28,$29,$30,$31)
         RETURNING id`,
        [email, input.descricao, input.categoria, input.categoriaId, input.subcategoria, input.subcategoriaId,
          input.tipoValor, input.valor, input.valorStatus,
          input.recorrencia, input.frequencia, input.parcelado, input.totalParcelas, input.parcelasIniciais,
          input.dataVencimento, input.inclusoCartao, input.cartaoNome, input.boletoStorageId,
          input.boletoNome, input.observacoes,
          input.gastoInvestimento, input.formaPagamento, input.saiuDaConta, input.lifestyleAtual,
          input.planejamentoId, input.planejamentoTipo, input.planejamentoTitulo, input.significado,
          input.docsStorageId, input.docsNome, input.valorParcela]
      );
      const id = res.rows[0].id;
      const detalhe = `${brl(input.valor)} · ${input.categoria}${input.subcategoria ? ` (${input.subcategoria})` : ''}`;
      await logEvent(client, email, id, 'criada', 'Saída via Widget iPhone', detalhe, input.valor);

      if (jaPago) {
        const expense = await loadExpense(email, id, client);
        await registerPayment(client, email, expense, { valor: input.valor, pagoEm: today }, today);
      }

      return {
        ok: true,
        id,
        descricao: input.descricao,
        valor: input.valor,
        categoria: input.categoria,
        subcategoria: input.subcategoria,
        jaPago,
      };
    });
  },
};
