// ============================================================
// alinhamento_planner_routes.js — Triforce: Planner de Ação / Projetos ⚡
//   Plano de ação poderoso = 🎯 OKR (objetivo + 2–5 resultados-chave com check-in semanal)
//   + 🗓 12 Semanas (prazo curto, execução semanal ≥ 85%) + 🏃 SCRUM (backlog, sprints, meta da sprint,
//   kanban com limite de WIP, retrospectiva) + 🔄 PDCA (Plan → Do → Check → Act, ciclo contínuo)
//   + 🏭 Gemba Kaizen (vá ao lugar real, elimine desperdícios, 5 porquês, melhoria contínua).
//   Objetivo: maestria na aplicação de métodos ágeis e velocidade de execução (ganho de produtividade).
// ============================================================
import { getConfig } from './alinhamento_config_routes.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, todayStr, optionalDate } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';
import { alinhamentoProjetoMutations } from './alinhamento_projeto_routes.js';
import { projetosFocoSemana } from './alinhamento_trimestre_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);
const texto = (v, max = 20000) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
};
const num = (v) => {
  if (v === undefined || v === null || v === '') return null;
  const n = Number(String(v).replace(',', '.'));
  return Number.isFinite(n) ? n : null;
};
const UUID = /^[0-9a-f-]{36}$/i;
const uuidOu = (v) => (v && UUID.test(String(v)) ? String(v) : null);
const pct = (a, b) => (b ? Math.round((a / b) * 100) : 0);
const limita = (v) => Math.max(0, Math.min(100, Math.round(v)));
const dias = (a, b) => Math.round((Date.parse(b) - Date.parse(a)) / 86400000);

export const FASES_PDCA = ['plan', 'do', 'check', 'act', 'feito'];
export const DESPERDICIOS = ['espera', 'retrabalho', 'excesso', 'movimento', 'transporte', 'estoque', 'processamento', 'talento'];
export const STATUS_KAIZEN = ['ideia', 'testando', 'implementado', 'padronizado'];
export const COLUNAS = ['a_fazer', 'em_andamento', 'aguardando', 'feito'];
const PONTOS = [1, 2, 3, 5, 8, 13];
const ATIVOS = `status IN ('ideia','planejado','em_andamento','pausado')`;

async function existe(tabela) {
  for (let i = 0; i < 30; i++) {
    const t = await alinhamentoPool.query('SELECT to_regclass($1) AS t', [tabela]);
    if (t.rows[0].t) return true;
    await new Promise((r) => setTimeout(r, 500));
  }
  return false;
}

const schemaReady = (async () => {
  try {
    if (!(await existe('aln_projects')) || !(await existe('aln_project_items')) || !(await existe('aln_tasks'))) return;
    await alinhamentoPool.query(`
      ALTER TABLE aln_projects ADD COLUMN IF NOT EXISTS objetivo TEXT;
      ALTER TABLE aln_projects ADD COLUMN IF NOT EXISTS sprint_dias SMALLINT NOT NULL DEFAULT 7;
      ALTER TABLE aln_projects ADD COLUMN IF NOT EXISTS wip_limite SMALLINT NOT NULL DEFAULT 3;
      ALTER TABLE aln_project_items ADD COLUMN IF NOT EXISTS meta_sprint TEXT;
      ALTER TABLE aln_project_items ADD COLUMN IF NOT EXISTS retro_bom TEXT;
      ALTER TABLE aln_project_items ADD COLUMN IF NOT EXISTS retro_melhorar TEXT;
      ALTER TABLE aln_project_items ADD COLUMN IF NOT EXISTS retro_acao TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS pontos SMALLINT;
      CREATE TABLE IF NOT EXISTS aln_key_results (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        project_id UUID NOT NULL REFERENCES aln_projects(id) ON DELETE CASCADE,
        titulo VARCHAR(255) NOT NULL,
        inicial NUMERIC(14,2) NOT NULL DEFAULT 0,
        alvo NUMERIC(14,2) NOT NULL,
        atual NUMERIC(14,2) NOT NULL DEFAULT 0,
        unidade VARCHAR(30),
        maior_melhor BOOLEAN NOT NULL DEFAULT TRUE,
        confianca SMALLINT NOT NULL DEFAULT 5,
        ordem INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_kr_project ON aln_key_results(project_id, ordem);
      CREATE TABLE IF NOT EXISTS aln_kr_checkins (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        kr_id UUID NOT NULL REFERENCES aln_key_results(id) ON DELETE CASCADE,
        valor NUMERIC(14,2) NOT NULL,
        confianca SMALLINT,
        nota TEXT,
        data DATE NOT NULL DEFAULT CURRENT_DATE,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_kr_checkins ON aln_kr_checkins(kr_id, data DESC);
      CREATE TABLE IF NOT EXISTS aln_pdca (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        project_id UUID NOT NULL REFERENCES aln_projects(id) ON DELETE CASCADE,
        numero INTEGER NOT NULL DEFAULT 1,
        titulo VARCHAR(255) NOT NULL,
        fase VARCHAR(8) NOT NULL DEFAULT 'plan',
        problema TEXT,
        hipotese TEXT,
        plano TEXT,
        execucao TEXT,
        resultado TEXT,
        aprendizado TEXT,
        padronizado BOOLEAN NOT NULL DEFAULT FALSE,
        kr_id UUID REFERENCES aln_key_results(id) ON DELETE SET NULL,
        concluido_em DATE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_pdca_project ON aln_pdca(project_id, numero);
      CREATE TABLE IF NOT EXISTS aln_kaizens (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        project_id UUID REFERENCES aln_projects(id) ON DELETE SET NULL,
        titulo VARCHAR(255) NOT NULL,
        gemba TEXT,
        observacao TEXT,
        desperdicio VARCHAR(20),
        porques TEXT[] NOT NULL DEFAULT '{}',
        causa_raiz TEXT,
        contramedida TEXT,
        minutos_ganhos INTEGER,
        status VARCHAR(14) NOT NULL DEFAULT 'ideia',
        data DATE NOT NULL DEFAULT CURRENT_DATE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_kaizens_owner ON aln_kaizens(owner_email, data DESC);
    `);
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar Planner ágil:', err.message);
  }
})();

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

// ── Cálculos ──

function progressoKR(k) {
  const ini = Number(k.inicial) || 0;
  const alvo = Number(k.alvo);
  const atual = Number(k.atual) || 0;
  if (!Number.isFinite(alvo) || alvo === ini) return atual >= alvo ? 100 : 0;
  return limita(((atual - ini) / (alvo - ini)) * 100);
}

const statusTarefa = (t) => (t.feita_em ? 'feito' : COLUNAS.includes(t.status) ? t.status : 'a_fazer');
const pontosDe = (t) => Number(t.pontos) || 1;

function semanaAtual(inicio, today) {
  if (!inicio || inicio > today) return 0;
  return Math.min(12, Math.floor(dias(inicio, today) / 7) + 1);
}

// Grade de 12 semanas: tarefas planejadas na semana × feitas (alvo 85%).
function gradeSemanas(inicio, tarefas, today) {
  if (!inicio) return [];
  const out = [];
  for (let i = 0; i < 12; i++) {
    const ini = addDaysStr(inicio, i * 7);
    const fim = addDaysStr(ini, 6);
    if (ini > today) {
      out.push({ semana: i + 1, inicio: ini, fim, futura: true, planejadas: 0, feitas: 0, score: null });
      continue;
    }
    const plan = tarefas.filter((t) => t.status !== 'cancelado' && t.data_prevista && t.data_prevista >= ini && t.data_prevista <= fim);
    const feitasPlan = plan.filter((t) => t.feita_em).length;
    const feitas = tarefas.filter((t) => t.feita_em && t.feita_em >= ini && t.feita_em <= fim).length;
    out.push({ semana: i + 1, inicio: ini, fim, futura: false, planejadas: plan.length, feitas, score: plan.length ? pct(feitasPlan, plan.length) : null });
  }
  return out;
}

function nivelMaestria(score) {
  if (score >= 85) return 'mestre';
  if (score >= 60) return 'proficiente';
  if (score >= 30) return 'praticante';
  return 'iniciante';
}

// Throughput semanal (últimas n semanas, da mais antiga para a atual).
function throughput(tarefas, today, n = 8) {
  const out = [];
  for (let i = n - 1; i >= 0; i--) {
    const fim = addDaysStr(today, -i * 7);
    const ini = addDaysStr(fim, -6);
    const feitas = tarefas.filter((t) => t.feita_em && t.feita_em >= ini && t.feita_em <= fim);
    out.push({ inicio: ini, fim, tarefas: feitas.length, pontos: feitas.reduce((s, t) => s + pontosDe(t), 0) });
  }
  return out;
}

const TAREFA_COLS = `id, project_id, titulo, status, pontos, vital, responsavel, reuniao_id, data_prevista::text AS data_prevista,
  feita_em::text AS feita_em, created_at::date::text AS criada, tempo_esperado`;
const SPRINT_COLS = `id, project_id, titulo, texto, data::text AS data, data_fim::text AS data_fim, concluido, meta_sprint,
  retro_bom, retro_melhorar, retro_acao, created_at`;
const KAIZEN_COLS = `id, project_id, titulo, gemba, observacao, desperdicio, porques, causa_raiz, contramedida, minutos_ganhos,
  status, data::text AS data, created_at, updated_at`;
const PDCA_COLS = `id, project_id, numero, titulo, fase, problema, hipotese, plano, execucao, resultado, aprendizado, padronizado,
  kr_id, concluido_em::text AS concluido_em, created_at, updated_at`;

function sprintOut(s, tarefas, today) {
  const ts = tarefas.filter((t) => t.reuniao_id === s.id);
  const feitas = ts.filter((t) => t.feita_em);
  const pontos = ts.reduce((a, t) => a + pontosDe(t), 0);
  const pontosFeitos = feitas.reduce((a, t) => a + pontosDe(t), 0);
  return {
    ...toConvex(s),
    tarefas: ts.length,
    feitas: feitas.length,
    pontos,
    pontosFeitos,
    progresso: pct(pontosFeitos, pontos),
    ativa: !s.concluido && (!s.data || s.data <= today) && (!s.data_fim || s.data_fim >= addDaysStr(today, -3)),
    atrasada: !s.concluido && s.data_fim && s.data_fim < today,
    retro: !!(s.retro_bom || s.retro_melhorar || s.retro_acao),
  };
}

// Métricas de velocidade e maestria ágil (todas as tarefas de planos).
async function metricas(owner, today) {
  const alvo = (await getConfig(owner)).alvoExecucao;
  const [tarefas, sprints, krs, checkins7, pdcas, kaizens, projetos] = await Promise.all([
    qs(`SELECT ${TAREFA_COLS} FROM aln_tasks WHERE owner_email = $1 AND project_id IS NOT NULL AND COALESCE(diaria, FALSE) = FALSE`, [owner]),
    qs(`SELECT ${SPRINT_COLS} FROM aln_project_items WHERE owner_email = $1 AND tipo = 'sprint' ORDER BY data DESC NULLS LAST`, [owner]),
    qs(`SELECT k.id, k.project_id, k.confianca FROM aln_key_results k JOIN aln_projects p ON p.id = k.project_id
         WHERE k.owner_email = $1 AND p.${ATIVOS}`, [owner]),
    qs(`SELECT COUNT(DISTINCT kr_id)::int AS n FROM aln_kr_checkins WHERE owner_email = $1 AND data >= $2::date`, [owner, addDaysStr(today, -6)]),
    qs(`SELECT fase, padronizado, concluido_em::text AS concluido_em FROM aln_pdca WHERE owner_email = $1`, [owner]),
    qs(`SELECT status, minutos_ganhos, data::text AS data FROM aln_kaizens WHERE owner_email = $1`, [owner]),
    qs(`SELECT id, wip_limite FROM aln_projects WHERE owner_email = $1 AND ${ATIVOS}`, [owner]),
  ]);
  const tp = throughput(tarefas, today, 8);
  const ult4 = tp.slice(4).reduce((s, w) => s + w.pontos, 0);
  const ant4 = tp.slice(0, 4).reduce((s, w) => s + w.pontos, 0);
  const ganho = ant4 ? Math.round(((ult4 - ant4) / ant4) * 100) : ult4 > 0 ? 100 : 0;
  const de30 = addDaysStr(today, -29);
  const leads = tarefas.filter((t) => t.feita_em && t.feita_em >= de30 && t.criada).map((t) => Math.max(0, dias(t.criada, t.feita_em)));
  const leadTime = leads.length ? Math.round((leads.reduce((a, b) => a + b, 0) / leads.length) * 10) / 10 : null;
  const wip = tarefas.filter((t) => statusTarefa(t) === 'em_andamento').length;
  const wipLimite = projetos.reduce((s, p) => s + (Number(p.wip_limite) || 3), 0) || 3;

  // Execução semanal (12 Semanas): semana atual e média das últimas 4.
  const execSemana = (offset) => {
    const fim = addDaysStr(today, -offset * 7);
    const ini = addDaysStr(fim, -6);
    const plan = tarefas.filter((t) => t.status !== 'cancelado' && t.data_prevista && t.data_prevista >= ini && t.data_prevista <= fim);
    return plan.length ? pct(plan.filter((t) => t.feita_em).length, plan.length) : null;
  };
  const execs = [0, 1, 2, 3].map(execSemana).filter((x) => x !== null);
  const execucao = execSemana(0);
  const execMedia = execs.length ? Math.round(execs.reduce((a, b) => a + b, 0) / execs.length) : null;

  const sprintsFechados = sprints.filter((s) => s.concluido);
  const velocidades = sprintsFechados.slice(0, 5).map((s) => tarefas.filter((t) => t.reuniao_id === s.id && t.feita_em).reduce((a, t) => a + pontosDe(t), 0));
  const velocidade = velocidades.length ? Math.round(velocidades.reduce((a, b) => a + b, 0) / velocidades.length) : null;
  const comRetro = sprintsFechados.filter((s) => s.retro_bom || s.retro_melhorar || s.retro_acao).length;

  const pdcaFeitos = pdcas.filter((p) => p.fase === 'feito').length;
  const pdcaPadronizados = pdcas.filter((p) => p.padronizado).length;
  const kzImplementados = kaizens.filter((k) => ['implementado', 'padronizado'].includes(k.status));
  const kz30 = kzImplementados.filter((k) => k.data >= de30).length;
  const minutosGanhos = kzImplementados.reduce((s, k) => s + (Number(k.minutos_ganhos) || 0), 0);

  const planosComKr = new Set(krs.map((k) => k.project_id)).size;
  const confMedia = krs.length ? Math.round((krs.reduce((s, k) => s + (Number(k.confianca) || 0), 0) / krs.length) * 10) / 10 : null;
  const checkins = checkins7[0]?.n || 0;

  const metodos = [
    { chave: 'okr', titulo: 'OKRs', emoji: '🎯', score: limita(pct(planosComKr, Math.max(1, projetos.length)) * 0.5 + pct(checkins, Math.max(1, krs.length)) * 0.5),
      detalhe: `${planosComKr}/${projetos.length} planos com KRs · ${checkins}/${krs.length} KRs com check-in na semana${confMedia != null ? ` · confiança ${confMedia}/10` : ''}` },
    { chave: '12semanas', titulo: '12 Semanas', emoji: '🗓', score: execMedia == null ? 0 : limita((execMedia / alvo) * 100),
      detalhe: execMedia == null ? 'Planeje tarefas com data na semana para medir a execução.' : `Execução média ${execMedia}% (alvo ${alvo}%)` },
    { chave: 'scrum', titulo: 'SCRUM', emoji: '🏃', score: limita(Math.min(sprintsFechados.length, 6) * 10 + pct(comRetro, Math.max(1, sprintsFechados.length)) * 0.4),
      detalhe: `${sprintsFechados.length} sprint(s) fechada(s) · ${comRetro} com retrospectiva${velocidade != null ? ` · velocidade ${velocidade} pts` : ''}` },
    { chave: 'pdca', titulo: 'PDCA', emoji: '🔄', score: limita(Math.min(pdcaFeitos, 8) * 10 + Math.min(pdcaPadronizados, 4) * 5),
      detalhe: `${pdcaFeitos} ciclo(s) completo(s) · ${pdcaPadronizados} padronizado(s)` },
    { chave: 'kaizen', titulo: 'Gemba Kaizen', emoji: '🏭', score: limita(Math.min(kz30, 6) * 12 + Math.min(minutosGanhos, 300) / 10),
      detalhe: `${kz30} melhoria(s) implementada(s) em 30 dias · ${minutosGanhos} min/semana economizados` },
    { chave: 'fluxo', titulo: 'Kanban & fluxo', emoji: '🌊', score: limita((wip <= wipLimite ? 50 : Math.max(0, 50 - (wip - wipLimite) * 10)) + (leadTime == null ? 0 : Math.max(0, 50 - leadTime * 3))),
      detalhe: `WIP ${wip}/${wipLimite}${leadTime != null ? ` · lead time ${leadTime} dia(s)` : ''}` },
  ].map((m) => ({ ...m, nivel: nivelMaestria(m.score) }));

  return {
    velocidade: {
      throughput: tp,
      pontosSemana: tp[tp.length - 1].pontos,
      tarefasSemana: tp[tp.length - 1].tarefas,
      ganhoProdutividade: ganho,
      leadTime,
      wip,
      wipLimite,
      execucaoSemana: execucao,
      execucaoMedia: execMedia,
      velocidadeSprint: velocidade,
      minutosGanhos,
    },
    metodos,
    maestriaAgil: Math.round(metodos.reduce((s, m) => s + m.score, 0) / metodos.length),
    _interno: { sprints, tarefas, checkins, krs },
  };
}

export const alinhamentoPlannerQueries = {
  // Hub: visão de todos os planos + velocidade + maestria ágil + rituais pendentes.
  'alinhamento:planner': async (req) => {
    const owner = await dono(req);
    const today = todayStr();
    const m = await metricas(owner, today);
    const { sprints, tarefas } = m._interno;
    const [projetos, krs, pdcas] = await Promise.all([
      qs(`SELECT id, titulo, icone, status, prioridade, foco, objetivo, inicio::text AS inicio, prazo::text AS prazo, sprint_dias, wip_limite, ciclo_id
            FROM aln_projects WHERE owner_email = $1 AND ${ATIVOS} ORDER BY foco DESC, prazo NULLS LAST, created_at DESC`, [owner]),
      qs(`SELECT id, project_id, titulo, inicial::float8 AS inicial, alvo::float8 AS alvo, atual::float8 AS atual, unidade, confianca,
                 (SELECT MAX(data)::text FROM aln_kr_checkins c WHERE c.kr_id = k.id) AS ultimo_checkin
            FROM aln_key_results k WHERE owner_email = $1 ORDER BY ordem, created_at`, [owner]),
      qs(`SELECT DISTINCT ON (project_id) project_id, numero, titulo, fase FROM aln_pdca WHERE owner_email = $1 ORDER BY project_id, numero DESC`, [owner]),
    ]);
    const focoTri = await projetosFocoSemana(owner, today).catch(() => ({ projetos: [] }));
    const focoTriIds = new Set(focoTri.projetos.map((x) => x._id));
    const planos = projetos.map((p) => {
      const ks = krs.filter((k) => k.project_id === p.id);
      const ts = tarefas.filter((t) => t.project_id === p.id);
      const sps = sprints.filter((s) => s.project_id === p.id).map((s) => sprintOut(s, tarefas, today));
      const sprint = sps.find((s) => s.ativa) || null;
      const pd = pdcas.find((x) => x.project_id === p.id);
      const kanban = Object.fromEntries(COLUNAS.map((c) => [c, ts.filter((t) => statusTarefa(t) === c).length]));
      const sem = semanaAtual(p.inicio, today);
      const grade = gradeSemanas(p.inicio, ts, today);
      const semAtual = grade.find((g) => g.semana === sem);
      return {
        _id: p.id,
        titulo: p.titulo,
        icone: p.icone,
        status: p.status,
        foco: p.foco,
        objetivo: p.objetivo,
        inicio: p.inicio,
        prazo: p.prazo,
        diasRestantes: p.prazo ? dias(today, p.prazo) : null,
        okr: ks.length ? Math.round(ks.reduce((s, k) => s + progressoKR(k), 0) / ks.length) : null,
        krs: ks.length,
        confianca: ks.length ? Math.round((ks.reduce((s, k) => s + (k.confianca || 0), 0) / ks.length) * 10) / 10 : null,
        checkinPendente: ks.some((k) => !k.ultimo_checkin || k.ultimo_checkin < addDaysStr(today, -6)),
        semana: sem,
        execucaoSemana: semAtual?.score ?? null,
        kanban,
        wipEstourado: kanban.em_andamento > (p.wip_limite || 3),
        sprint: sprint ? { _id: sprint._id, titulo: sprint.titulo, progresso: sprint.progresso, dataFim: sprint.dataFim, metaSprint: sprint.metaSprint } : null,
        sprintSemRetro: sps.some((s) => s.atrasada),
        pdca: pd ? { numero: pd.numero, titulo: pd.titulo, fase: pd.fase } : null,
        focoTrimestre: focoTriIds.has(p.id),
      };
    });
    const rituais = [];
    const semCheckin = planos.filter((p) => p.checkinPendente && p.krs);
    if (semCheckin.length) rituais.push({ emoji: '🎯', texto: `Check-in semanal dos KRs: ${semCheckin.map((p) => p.titulo).slice(0, 3).join(', ')}.`, rota: `/alinhamento/planner/${semCheckin[0]._id}?aba=okr` });
    const vencidas = planos.filter((p) => p.sprintSemRetro);
    if (vencidas.length) rituais.push({ emoji: '🏃', texto: `Sprint vencida: feche com a retrospectiva em ${vencidas[0].titulo}.`, rota: `/alinhamento/planner/${vencidas[0]._id}?aba=sprints` });
    const semSprint = planos.filter((p) => !p.sprint && p.status !== 'pausado');
    if (semSprint.length) rituais.push({ emoji: '📋', texto: `Sprint planning: ${semSprint.length} plano(s) sem sprint ativa.`, rota: `/alinhamento/planner/${semSprint[0]._id}?aba=sprints` });
    const wip = planos.filter((p) => p.wipEstourado);
    if (wip.length) rituais.push({ emoji: '🌊', texto: `WIP acima do limite em ${wip[0].titulo}: termine antes de começar.`, rota: `/alinhamento/planner/${wip[0]._id}?aba=kanban` });
    const alvo = (await getConfig(owner)).alvoExecucao;
    if (m.velocidade.execucaoSemana != null && m.velocidade.execucaoSemana < alvo)
      rituais.push({ emoji: '🗓', texto: `Execução da semana em ${m.velocidade.execucaoSemana}% (alvo ${alvo}%): foque no que está planejado.`, rota: null });
    if (!m.metodos.find((x) => x.chave === 'kaizen')?.score)
      rituais.push({ emoji: '🏭', texto: 'Gemba: observe onde você perde tempo hoje e registre 1 kaizen.', rota: '/alinhamento/planner/kaizen' });
    const { _interno, ...resto } = m;
    return { planos, ...resto, rituais };
  },

  'alinhamento:planoAgil': async (req, args) => {
    const owner = await dono(req);
    const today = todayStr();
    const id = args?.id;
    const p = (
      await q(
        `SELECT id, titulo, icone, status, prioridade, foco, objetivo, por_que_agora, expectativas, inicio::text AS inicio, prazo::text AS prazo,
                sprint_dias, wip_limite, pillar_id FROM aln_projects WHERE id = $1 AND owner_email = $2`,
        [id, owner]
      )
    )[0];
    if (!p) throw httpError('Plano não encontrado.', 404);
    const [krs, checkins, tarefas, sprints, pdcas, kaizens, metas] = await Promise.all([
      q(`SELECT id, titulo, inicial::float8 AS inicial, alvo::float8 AS alvo, atual::float8 AS atual, unidade, maior_melhor, confianca, ordem
           FROM aln_key_results WHERE project_id = $1 ORDER BY ordem, created_at`, [id]),
      q(`SELECT c.id, c.kr_id, c.valor::float8 AS valor, c.confianca, c.nota, c.data::text AS data FROM aln_kr_checkins c
           JOIN aln_key_results k ON k.id = c.kr_id WHERE k.project_id = $1 ORDER BY c.data DESC, c.created_at DESC`, [id]),
      q(`SELECT ${TAREFA_COLS} FROM aln_tasks WHERE project_id = $1 AND owner_email = $2 AND COALESCE(diaria, FALSE) = FALSE
           AND COALESCE(status, '') <> 'cancelado' ORDER BY vital DESC, data_prevista NULLS LAST, created_at`, [id, owner]),
      q(`SELECT ${SPRINT_COLS} FROM aln_project_items WHERE project_id = $1 AND tipo = 'sprint' ORDER BY data DESC NULLS LAST, created_at DESC`, [id]),
      q(`SELECT ${PDCA_COLS} FROM aln_pdca WHERE project_id = $1 ORDER BY numero DESC`, [id]),
      q(`SELECT ${KAIZEN_COLS} FROM aln_kaizens WHERE project_id = $1 ORDER BY data DESC, created_at DESC`, [id]),
      qs(`SELECT id, titulo FROM aln_goals WHERE project_id = $1`, [id]),
    ]);
    const sps = sprints.map((s) => sprintOut(s, tarefas, today));
    const tp = throughput(tarefas, today, 6);
    const leads = tarefas.filter((t) => t.feita_em && t.criada).map((t) => Math.max(0, dias(t.criada, t.feita_em)));
    return {
      plano: {
        ...toConvex(p),
        semana: semanaAtual(p.inicio, today),
        diasRestantes: p.prazo ? dias(today, p.prazo) : null,
        metas: metas.map(toConvex),
      },
      krs: krs.map((k) => ({
        ...toConvex(k),
        progresso: progressoKR(k),
        checkins: checkins.filter((c) => c.kr_id === k.id).slice(0, 6).map(toConvex),
      })),
      okr: krs.length ? Math.round(krs.reduce((s, k) => s + progressoKR(k), 0) / krs.length) : null,
      tarefas: tarefas.map((t) => ({ ...toConvex(t), coluna: statusTarefa(t) })),
      sprints: sps,
      pdcas: pdcas.map(toConvex),
      kaizens: kaizens.map(toConvex),
      semanas: gradeSemanas(p.inicio, tarefas, today),
      metricas: {
        throughput: tp,
        leadTime: leads.length ? Math.round((leads.reduce((a, b) => a + b, 0) / leads.length) * 10) / 10 : null,
        velocidade: (() => {
          const v = sps.filter((s) => s.concluido).slice(0, 5).map((s) => s.pontosFeitos);
          return v.length ? Math.round(v.reduce((a, b) => a + b, 0) / v.length) : null;
        })(),
        wip: tarefas.filter((t) => statusTarefa(t) === 'em_andamento').length,
      },
    };
  },

  // Kaizens de todos os planos (e soltos).
  'alinhamento:listKaizens': async (req) => {
    const owner = await dono(req);
    const rows = await q(
      `SELECT k.id, k.project_id, k.titulo, k.gemba, k.observacao, k.desperdicio, k.porques, k.causa_raiz, k.contramedida, k.minutos_ganhos,
              k.status, k.data::text AS data, k.created_at, k.updated_at, p.titulo AS projeto
         FROM aln_kaizens k LEFT JOIN aln_projects p ON p.id = k.project_id WHERE k.owner_email = $1 ORDER BY k.data DESC, k.created_at DESC`,
      [owner]
    );
    const projetos = await q(`SELECT id, titulo, icone FROM aln_projects WHERE owner_email = $1 AND ${ATIVOS} ORDER BY titulo`, [owner]);
    return {
      kaizens: rows.map(toConvex),
      projetos: projetos.map(toConvex),
      porDesperdicio: Object.fromEntries(DESPERDICIOS.map((d) => [d, rows.filter((r) => r.desperdicio === d).length])),
    };
  },
};

async function assertPlano(owner, id) {
  const p = (await q('SELECT id, sprint_dias FROM aln_projects WHERE id = $1 AND owner_email = $2', [id, owner]))[0];
  if (!p) throw httpError('Plano não encontrado.', 404);
  return p;
}

async function novaSprint(owner, projectId, { meta, inicio, dias: d, tarefaIds = [] }) {
  const n = (await q(`SELECT COUNT(*)::int AS n FROM aln_project_items WHERE project_id = $1 AND tipo = 'sprint'`, [projectId]))[0].n + 1;
  const ini = inicio || todayStr();
  const r = await q(
    `INSERT INTO aln_project_items (project_id, owner_email, tipo, titulo, data, data_fim, meta_sprint)
     VALUES ($1, $2, 'sprint', $3, $4, $5, $6) RETURNING id`,
    [projectId, owner, `Sprint ${n}`, ini, addDaysStr(ini, (d || 7) - 1), texto(meta)]
  );
  const ids = tarefaIds.filter((x) => UUID.test(String(x)));
  if (ids.length) {
    await q(`UPDATE aln_tasks SET reuniao_id = $1 WHERE id = ANY($2::uuid[]) AND owner_email = $3 AND project_id = $4`, [r[0].id, ids, owner, projectId]);
  }
  return r[0].id;
}

async function salvarKrs(owner, projectId, lista) {
  let ordem = (await q('SELECT COALESCE(MAX(ordem), 0)::int AS n FROM aln_key_results WHERE project_id = $1', [projectId]))[0].n;
  for (const k of lista) {
    const titulo = texto(k?.titulo, 255);
    const alvo = num(k?.alvo);
    if (!titulo || alvo === null) continue;
    const ini = num(k.inicial) ?? 0;
    ordem += 1;
    await q(
      `INSERT INTO aln_key_results (owner_email, project_id, titulo, inicial, alvo, atual, unidade, maior_melhor, confianca, ordem)
       VALUES ($1,$2,$3,$4,$5,$4,$6,$7,$8,$9)`,
      [owner, projectId, titulo, ini, alvo, texto(k.unidade, 30), alvo >= ini, Math.min(10, Math.max(1, Number(k.confianca) || 5)), ordem]
    );
  }
}

export const alinhamentoPlannerMutations = {
  // Wizard "Plano de ação poderoso": cria o projeto com OKR, 12 semanas, backlog, Sprint 1 e PDCA 1 de uma vez.
  'alinhamento:criarPlanoPoderoso': async (req, args) => {
    const owner = await dono(req);
    const titulo = texto(args?.titulo, 255);
    if (!titulo) throw httpError('Dê um nome ao plano.');
    const krs = Array.isArray(args.keyResults) ? args.keyResults : [];
    if (krs.filter((k) => texto(k?.titulo) && num(k?.alvo) !== null).length < 1) throw httpError('Defina pelo menos 1 resultado-chave mensurável.');
    const inicio = optionalDate(args.inicio, 'Início') || todayStr();
    const semanas = Math.min(52, Math.max(1, Number(args.semanas) || 12));
    const sprintDias = [7, 14].includes(Number(args.sprintDias)) ? Number(args.sprintDias) : 7;
    const criado = await alinhamentoProjetoMutations['alinhamento:createProjeto'](req, {
      titulo,
      icone: texto(args.icone, 16) || '⚡',
      tipo: 'plano_acao',
      status: 'em_andamento',
      prioridade: args.prioridade || 'alta',
      inicio,
      prazo: addDaysStr(inicio, semanas * 7 - 1),
      porQueAgora: texto(args.porQueAgora),
      pillarId: uuidOu(args.pillarId),
      cicloId: uuidOu(args.cicloId),
      expectativas: texto(args.expectativas),
    });
    const id = criado._id;
    await q('UPDATE aln_projects SET objetivo = $1, sprint_dias = $2, wip_limite = $3 WHERE id = $4', [
      texto(args.objetivo),
      sprintDias,
      Math.min(10, Math.max(1, Number(args.wipLimite) || 3)),
      id,
    ]);
    if (uuidOu(args.goalId)) await qs('UPDATE aln_goals SET project_id = $1 WHERE id = $2 AND owner_email = $3', [id, args.goalId, owner]);
    await salvarKrs(owner, id, krs);
    // Backlog: as primeiras tarefas (até a capacidade da sprint) já entram na Sprint 1.
    const backlog = (Array.isArray(args.backlog) ? args.backlog : []).filter((b) => texto(b?.titulo)).slice(0, 60);
    const ids = [];
    for (const b of backlog) {
      const pts = PONTOS.includes(Number(b.pontos)) ? Number(b.pontos) : null;
      const r = await q(
        `INSERT INTO aln_tasks (owner_email, titulo, vital, diaria, status, project_id, pontos, tipo_tarefa)
         VALUES ($1, $2, $3, FALSE, 'a_fazer', $4, $5, 'tarefa') RETURNING id`,
        [owner, texto(b.titulo, 255), !!b.vital, id, pts]
      );
      ids.push({ id: r[0].id, sprint: b.sprint !== false });
    }
    await novaSprint(owner, id, {
      meta: args.metaSprint,
      inicio,
      dias: sprintDias,
      tarefaIds: ids.filter((x) => x.sprint).map((x) => x.id),
    });
    if (texto(args.problema) || texto(args.hipotese)) {
      await q(
        `INSERT INTO aln_pdca (owner_email, project_id, numero, titulo, fase, problema, hipotese, plano) VALUES ($1,$2,1,$3,'plan',$4,$5,$6)`,
        [owner, id, 'Ciclo 1', texto(args.problema), texto(args.hipotese), texto(args.metaSprint)]
      );
    }
    return { _id: id };
  },

  'alinhamento:atualizarPlanoAgil': async (req, args) => {
    const owner = await dono(req);
    await assertPlano(owner, args?.id);
    await q(
      `UPDATE aln_projects SET objetivo = COALESCE($1, objetivo), sprint_dias = COALESCE($2, sprint_dias), wip_limite = COALESCE($3, wip_limite),
         updated_at = NOW() WHERE id = $4`,
      [args.objetivo !== undefined ? texto(args.objetivo) ?? '' : null, [7, 14].includes(Number(args.sprintDias)) ? Number(args.sprintDias) : null,
        num(args.wipLimite) ? Math.min(10, Math.max(1, num(args.wipLimite))) : null, args.id]
    );
    return { success: true };
  },

  // ── OKR ──
  'alinhamento:salvarKR': async (req, args) => {
    const owner = await dono(req);
    if (args?.id) {
      const alvo = num(args.alvo);
      await q(
        `UPDATE aln_key_results SET titulo = COALESCE($1, titulo), inicial = COALESCE($2, inicial), alvo = COALESCE($3, alvo),
           unidade = $4, updated_at = NOW() WHERE id = $5 AND owner_email = $6`,
        [texto(args.titulo, 255), num(args.inicial), alvo, texto(args.unidade, 30), args.id, owner]
      );
      return { id: args.id };
    }
    await assertPlano(owner, args?.projectId);
    await salvarKrs(owner, args.projectId, [args]);
    return { success: true };
  },

  'alinhamento:excluirKR': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM aln_key_results WHERE id = $1 AND owner_email = $2', [args?.id, owner]);
    return { success: true };
  },

  // Check-in semanal: novo valor + confiança (1–10) + nota.
  'alinhamento:checkinKR': async (req, args) => {
    const owner = await dono(req);
    const valor = num(args?.valor);
    if (valor === null) throw httpError('Informe o valor atual.');
    const conf = args.confianca != null ? Math.min(10, Math.max(1, Number(args.confianca))) : null;
    const r = await q(
      `UPDATE aln_key_results SET atual = $1, confianca = COALESCE($2, confianca), updated_at = NOW() WHERE id = $3 AND owner_email = $4 RETURNING id`,
      [valor, conf, args.id, owner]
    );
    if (!r[0]) throw httpError('Resultado-chave não encontrado.', 404);
    await q('INSERT INTO aln_kr_checkins (owner_email, kr_id, valor, confianca, nota) VALUES ($1,$2,$3,$4,$5)', [owner, args.id, valor, conf, texto(args.nota)]);
    return { success: true };
  },

  // ── Kanban / backlog ──
  'alinhamento:salvarTarefaAgil': async (req, args) => {
    const owner = await dono(req);
    const titulo = texto(args?.titulo, 255);
    if (!titulo) throw httpError('Dê um título à tarefa.');
    const pts = PONTOS.includes(Number(args.pontos)) ? Number(args.pontos) : null;
    const sprint = uuidOu(args.sprintId);
    const data = optionalDate(args.dataPrevista, 'Data');
    if (args.id) {
      await q(
        `UPDATE aln_tasks SET titulo = $1, pontos = $2, reuniao_id = $3, data_prevista = $4, vital = $5 WHERE id = $6 AND owner_email = $7`,
        [titulo, pts, sprint, data, !!args.vital, args.id, owner]
      );
      return { id: args.id };
    }
    await assertPlano(owner, args.projectId);
    const r = await q(
      `INSERT INTO aln_tasks (owner_email, titulo, vital, diaria, status, project_id, pontos, reuniao_id, data_prevista, tipo_tarefa)
       VALUES ($1,$2,$3,FALSE,'a_fazer',$4,$5,$6,$7,'tarefa') RETURNING id`,
      [owner, titulo, !!args.vital, args.projectId, pts, sprint, data]
    );
    return { id: r[0].id };
  },

  'alinhamento:moverTarefa': async (req, args) => {
    const owner = await dono(req);
    const status = COLUNAS.includes(args?.status) ? args.status : null;
    if (!status) throw httpError('Coluna inválida.');
    await q(
      `UPDATE aln_tasks SET status = $1, feita_em = CASE WHEN $1 = 'feito' THEN COALESCE(feita_em, $2::date) ELSE NULL END
        WHERE id = $3 AND owner_email = $4`,
      [status, todayStr(), args.id, owner]
    );
    return { success: true };
  },

  'alinhamento:excluirTarefaAgil': async (req, args) => {
    const owner = await dono(req);
    await q(`UPDATE aln_tasks SET status = 'cancelado' WHERE id = $1 AND owner_email = $2`, [args?.id, owner]);
    return { success: true };
  },

  // ── SCRUM ──
  'alinhamento:criarSprint': async (req, args) => {
    const owner = await dono(req);
    const p = await assertPlano(owner, args?.projectId);
    const id = await novaSprint(owner, p.id, {
      meta: args.metaSprint,
      inicio: optionalDate(args.inicio, 'Início'),
      dias: Number(args.dias) || p.sprint_dias || 7,
      tarefaIds: Array.isArray(args.tarefaIds) ? args.tarefaIds : [],
    });
    return { id };
  },

  // Fecha a sprint com retrospectiva; o que não foi feito volta ao backlog; a ação da retro vira um kaizen.
  'alinhamento:fecharSprint': async (req, args) => {
    const owner = await dono(req);
    const s = (await q(`SELECT id, project_id FROM aln_project_items WHERE id = $1 AND owner_email = $2 AND tipo = 'sprint'`, [args?.id, owner]))[0];
    if (!s) throw httpError('Sprint não encontrada.', 404);
    await q(
      `UPDATE aln_project_items SET concluido = TRUE, data_fim = LEAST(COALESCE(data_fim, $1::date), $1::date), retro_bom = $2, retro_melhorar = $3,
         retro_acao = $4 WHERE id = $5`,
      [todayStr(), texto(args.retroBom), texto(args.retroMelhorar), texto(args.retroAcao), s.id]
    );
    const devolvidas = await q(`UPDATE aln_tasks SET reuniao_id = NULL WHERE reuniao_id = $1 AND feita_em IS NULL RETURNING id`, [s.id]);
    let kaizenId = null;
    if (texto(args.retroAcao)) {
      const k = await q(
        `INSERT INTO aln_kaizens (owner_email, project_id, titulo, observacao, contramedida, status) VALUES ($1,$2,$3,$4,$5,'ideia') RETURNING id`,
        [owner, s.project_id, texto(args.retroAcao, 255), texto(args.retroMelhorar), texto(args.retroAcao)]
      );
      kaizenId = k[0].id;
    }
    let proxima = null;
    if (args.abrirProxima) {
      const p = await assertPlano(owner, s.project_id);
      proxima = await novaSprint(owner, s.project_id, { meta: args.proximaMeta, dias: p.sprint_dias, tarefaIds: devolvidas.map((d) => d.id) });
    }
    return { devolvidas: devolvidas.length, kaizenId, proxima };
  },

  // ── PDCA ──
  'alinhamento:salvarPdca': async (req, args) => {
    const owner = await dono(req);
    const campos = [texto(args.titulo, 255), texto(args.problema), texto(args.hipotese), texto(args.plano), texto(args.execucao), texto(args.resultado),
      texto(args.aprendizado), uuidOu(args.krId)];
    if (args?.id) {
      await q(
        `UPDATE aln_pdca SET titulo = COALESCE($1, titulo), problema = $2, hipotese = $3, plano = $4, execucao = $5, resultado = $6, aprendizado = $7,
           kr_id = $8, updated_at = NOW() WHERE id = $9 AND owner_email = $10`,
        [...campos, args.id, owner]
      );
      return { id: args.id };
    }
    await assertPlano(owner, args?.projectId);
    const n = (await q('SELECT COALESCE(MAX(numero), 0)::int + 1 AS n FROM aln_pdca WHERE project_id = $1', [args.projectId]))[0].n;
    const r = await q(
      `INSERT INTO aln_pdca (titulo, problema, hipotese, plano, execucao, resultado, aprendizado, kr_id, owner_email, project_id, numero)
       VALUES (COALESCE($1, $11::text), $2,$3,$4,$5,$6,$7,$8,$9,$10,$12) RETURNING id`,
      [...campos, owner, args.projectId, `Ciclo ${n}`, n]
    );
    return { id: r[0].id };
  },

  // Avança a fase; ao concluir (Act) padroniza OU gira um novo ciclo a partir do aprendizado.
  'alinhamento:avancarPdca': async (req, args) => {
    const owner = await dono(req);
    const c = (await q(`SELECT ${PDCA_COLS} FROM aln_pdca WHERE id = $1 AND owner_email = $2`, [args?.id, owner]))[0];
    if (!c) throw httpError('Ciclo não encontrado.', 404);
    const i = FASES_PDCA.indexOf(c.fase);
    if (i >= FASES_PDCA.length - 1) return { fase: c.fase };
    const fase = FASES_PDCA[i + 1];
    const padronizar = fase === 'feito' && !!args.padronizar;
    await q(
      `UPDATE aln_pdca SET fase = $1, padronizado = $2, concluido_em = CASE WHEN $1 = 'feito' THEN $3::date ELSE NULL END, updated_at = NOW() WHERE id = $4`,
      [fase, padronizar, todayStr(), c.id]
    );
    let novo = null;
    if (fase === 'feito' && !padronizar) {
      const n = (await q('SELECT COALESCE(MAX(numero), 0)::int + 1 AS n FROM aln_pdca WHERE project_id = $1', [c.project_id]))[0].n;
      const r = await q(
        `INSERT INTO aln_pdca (owner_email, project_id, numero, titulo, fase, problema, kr_id) VALUES ($1,$2,$3,$4,'plan',$5,$6) RETURNING id`,
        [owner, c.project_id, n, `Ciclo ${n}`, c.aprendizado || c.resultado || c.problema, c.kr_id]
      );
      novo = r[0].id;
    }
    return { fase, novoCiclo: novo };
  },

  'alinhamento:excluirPdca': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM aln_pdca WHERE id = $1 AND owner_email = $2', [args?.id, owner]);
    return { success: true };
  },

  // ── Gemba Kaizen ──
  'alinhamento:salvarKaizen': async (req, args) => {
    const owner = await dono(req);
    const titulo = texto(args?.titulo, 255);
    if (!titulo) throw httpError('Descreva a melhoria.');
    const porques = Array.isArray(args.porques) ? args.porques.map((p) => String(p).trim()).filter(Boolean).slice(0, 5) : [];
    const vals = [
      uuidOu(args.projectId),
      titulo,
      texto(args.gemba),
      texto(args.observacao),
      DESPERDICIOS.includes(args.desperdicio) ? args.desperdicio : null,
      porques,
      texto(args.causaRaiz),
      texto(args.contramedida),
      num(args.minutosGanhos) != null ? Math.round(num(args.minutosGanhos)) : null,
      STATUS_KAIZEN.includes(args.status) ? args.status : 'ideia',
    ];
    if (args.id) {
      await q(
        `UPDATE aln_kaizens SET project_id = $1, titulo = $2, gemba = $3, observacao = $4, desperdicio = $5, porques = $6, causa_raiz = $7,
           contramedida = $8, minutos_ganhos = $9, status = $10, updated_at = NOW() WHERE id = $11 AND owner_email = $12`,
        [...vals, args.id, owner]
      );
      return { id: args.id };
    }
    const r = await q(
      `INSERT INTO aln_kaizens (project_id, titulo, gemba, observacao, desperdicio, porques, causa_raiz, contramedida, minutos_ganhos, status, owner_email)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11) RETURNING id`,
      [...vals, owner]
    );
    return { id: r[0].id };
  },

  'alinhamento:excluirKaizen': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM aln_kaizens WHERE id = $1 AND owner_email = $2', [args?.id, owner]);
    return { success: true };
  },
};
