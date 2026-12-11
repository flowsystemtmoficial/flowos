// ============================================================
// alinhamento_metas_planner_routes.js — Triforce: Planner de Metas 🎯
//   Os 3 pilares do planejamento de metas:
//     1 📈 Mensurável (data de conclusão · divisível · fácil de medir)
//     2 ✅ Elástica (3 níveis: realista · difícil · audaciosa; evolui conforme o progresso)
//     3 📌 Diversificada (por Pilar da Vida: Bem-estar · Desenvolvimento Pessoal · Carreira…; ≥ 1 meta por pilar,
//       ideal 2 a 3; 10 a 15 anuais). As categorias de meta SÃO os Pilares (aln_pillars).
//   Planejamento ÷: anual ÷ 4 = trimestral · ÷ 12 = mensal · ÷ 48 = semanal · ÷ 365 = diária.
//   Execução ×: os avanços entram na submeta do período atual e somam para cima (semanal × 48 = anual).
//   Mensuração: esperado até hoje × atual (ritmo) e replanejamento pelos períodos que faltam.
// ============================================================
import { getConfig } from './alinhamento_config_routes.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, todayStr, optionalDate } from './alinhamento_routes.js';
import { addDaysStr, calcularMetas, recalcularMetas } from './alinhamento_identidade_routes.js';
import { segundaDe } from './alinhamento_semana_routes.js';
import { sincronizarMedicoes, schemaTipos, TIPOS_META } from './alinhamento_tipos_meta_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);
const texto = (v, max = 255) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
};
const num = (v) => {
  if (v === undefined || v === null || v === '') return null;
  const n = Number(String(v).replace(',', '.'));
  return Number.isFinite(n) && n >= 0 ? n : null;
};
const UUID = /^[0-9a-f-]{36}$/i;
const r2 = (n) => Math.round(n * 100) / 100;
const dias = (a, b) => Math.round((Date.parse(b) - Date.parse(a)) / 86400000);

export const PILARES_PADRAO = [
  { nome: 'Bem-estar', emoji: '🥰' },
  { nome: 'Desenvolvimento Pessoal', emoji: '🧠' },
  { nome: 'Carreira', emoji: '💼' },
];
// Migração das categorias antigas → pilares.
const MAPA_CATEGORIA = { maestria: 'desenvolvimento pessoal', business: 'carreira', 'bem-estar': 'bem-estar' };
const NIVEIS = ['trimestral', 'mensal', 'semanal'];
const DIVISOR = { anual: 1, trimestral: 4, mensal: 12, semanal: 48, diario: 365 };
export const MIN_ANUAIS = 10;
export const MAX_ANUAIS = 15;

const schemaReady = (async () => {
  try {
    for (let i = 0; i < 30; i++) {
      const t = await alinhamentoPool.query("SELECT to_regclass('aln_goals') AS g");
      if (t.rows[0].g) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    await alinhamentoPool.query(`
      CREATE TABLE IF NOT EXISTS aln_categorias_meta (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(60) NOT NULL,
        emoji VARCHAR(16),
        ordem INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_categorias_meta ON aln_categorias_meta(owner_email, ordem);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS alvo_realista NUMERIC(14,2);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS alvo_dificil NUMERIC(14,2);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS alvo_audacioso NUMERIC(14,2);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS categoria_id UUID REFERENCES aln_categorias_meta(id) ON DELETE SET NULL;
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS periodo_inicio DATE;
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS periodo_fim DATE;
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS pausada BOOLEAN NOT NULL DEFAULT FALSE;
    `);
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar Planner de Metas:', err.message);
  }
})();

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

// Pilares da Vida Significativa = categorias das metas (cria os 3 padrão se não houver nenhum).
export async function pilares(owner) {
  let rows = await q('SELECT id, titulo AS nome, icone AS emoji, ordem FROM aln_pillars WHERE owner_email = $1 ORDER BY ordem, titulo', [owner]);
  if (!rows.length) {
    for (const [i, c] of PILARES_PADRAO.entries()) {
      await q('INSERT INTO aln_pillars (owner_email, titulo, icone, ordem) VALUES ($1,$2,$3,$4)', [owner, c.nome, c.emoji, i]);
    }
    rows = await q('SELECT id, titulo AS nome, icone AS emoji, ordem FROM aln_pillars WHERE owner_email = $1 ORDER BY ordem, titulo', [owner]);
  }
  // Migra metas que só têm a categoria antiga para o pilar equivalente (uma vez).
  const soltas = await qs(
    `SELECT g.id, lower(c.nome) AS cat FROM aln_goals g JOIN aln_categorias_meta c ON c.id = g.categoria_id
      WHERE g.owner_email = $1 AND g.pillar_id IS NULL`,
    [owner]
  );
  for (const m of soltas) {
    const alvo = MAPA_CATEGORIA[m.cat] || m.cat;
    let p = rows.find((x) => x.nome.toLowerCase() === alvo) || rows.find((x) => x.nome.toLowerCase().includes(alvo.split(' ')[0]));
    if (!p) {
      const novo = (await q(
        `INSERT INTO aln_pillars (owner_email, titulo, ordem) VALUES ($1::varchar, $2, (SELECT COALESCE(MAX(ordem),0)+1 FROM aln_pillars WHERE owner_email = $1::varchar))
         RETURNING id, titulo AS nome, icone AS emoji, ordem`,
        [owner, alvo.charAt(0).toUpperCase() + alvo.slice(1)]
      ))[0];
      rows.push(novo);
      p = novo;
    }
    await q('UPDATE aln_goals SET pillar_id = $1 WHERE id = $2', [p.id, m.id]);
  }
  return rows;
}

// ── Períodos ──
function fimMes(d) {
  const [y, m] = d.split('-').map(Number);
  return new Date(Date.UTC(y, m, 0)).toISOString().slice(0, 10);
}
async function periodoDe(owner, nivel, dia) {
  if (nivel === 'semanal') {
    const ini = segundaDe(dia);
    return { inicio: ini, fim: addDaysStr(ini, 6), rotulo: `semana ${ini.slice(8, 10)}/${ini.slice(5, 7)}` };
  }
  if (nivel === 'mensal') {
    const ini = `${dia.slice(0, 7)}-01`;
    return { inicio: ini, fim: fimMes(ini), rotulo: `${ini.slice(5, 7)}/${ini.slice(0, 4)}` };
  }
  // Trimestral: o ciclo de 12 semanas ativo; sem ciclo, o trimestre do calendário.
  const c = (await qs(
    `SELECT id, titulo, inicio::text AS inicio, fim::text AS fim FROM aln_ciclos WHERE owner_email = $1 AND inicio <= $2::date AND fim >= $2::date
      ORDER BY inicio DESC LIMIT 1`,
    [owner, dia]
  ))[0];
  if (c) return { inicio: c.inicio, fim: c.fim, rotulo: c.titulo, cicloId: c.id };
  const y = dia.slice(0, 4);
  const qn = Math.floor((Number(dia.slice(5, 7)) - 1) / 3);
  const ini = `${y}-${String(qn * 3 + 1).padStart(2, '0')}-01`;
  return { inicio: ini, fim: fimMes(`${y}-${String(qn * 3 + 3).padStart(2, '0')}-01`), rotulo: `T${qn + 1}/${y}` };
}

// Quantos períodos de um nível cabem de [dia, ate] (contando o atual).
function periodosRestantes(nivel, dia, ate) {
  if (ate < dia) return 1;
  if (nivel === 'semanal') return Math.max(1, Math.floor(dias(segundaDe(dia), ate) / 7) + 1);
  if (nivel === 'mensal') {
    const [y1, m1] = dia.split('-').map(Number);
    const [y2, m2] = ate.split('-').map(Number);
    return Math.max(1, (y2 - y1) * 12 + (m2 - m1) + 1);
  }
  return Math.max(1, Math.ceil((dias(dia, ate) + 1) / 84));
}

// ── Leitura das metas com progresso calculado ──
const GOAL_COLS = `id, parent_id, titulo, progresso, alvo::float8 AS alvo, atual::float8 AS atual, unidade, ciclo, foco, prioridade,
  data_alvo::text AS data_alvo, atingida_em::text AS atingida_em, created_at::date::text AS criada, alvo_realista::float8 AS alvo_realista,
  alvo_dificil::float8 AS alvo_dificil, alvo_audacioso::float8 AS alvo_audacioso, categoria_id, periodo_inicio::text AS periodo_inicio,
  periodo_fim::text AS periodo_fim, pillar_id, ciclo_id, tipo_meta, fonte, fonte_ref, apoia_id, horizonte, recorde::float8 AS recorde,
  ultima_quebra::text AS ultima_quebra, vision_id, COALESCE(pausada, FALSE) AS pausada`;

export async function carregar(owner) {
  await schemaTipos;
  await sincronizarMedicoes(owner).catch(() => null);
  const rows = await q(`SELECT ${GOAL_COLS} FROM aln_goals WHERE owner_email = $1`, [owner]);
  // Consistência: hábitos com dias fixos e check-in de hoje (para "sequência em risco").
  const habIds = [...new Set(rows.filter((g) => g.tipo_meta === 'consistencia' && g.fonte_ref).map((g) => g.fonte_ref))];
  const [habs, cksHoje] = habIds.length
    ? await Promise.all([
        qs('SELECT id, titulo, dias_fixos FROM aln_tasks WHERE id = ANY($1::uuid[])', [habIds]),
        qs('SELECT task_id FROM aln_task_checkins WHERE owner_email = $1 AND dia = $2 AND task_id = ANY($3::uuid[])', [owner, todayStr(), habIds]),
      ])
    : [[], []];
  return {
    cfg: await getConfig(owner),
    rows,
    calc: calcularMetas(rows),
    byId: new Map(rows.map((r) => [r.id, r])),
    habitos: new Map(habs.map((h) => [h.id, h])),
    feitosHoje: new Set(cksHoje.map((c) => c.task_id)),
  };
}

function nivelAtingido(g, valor) {
  if (g.alvo_audacioso != null && valor >= g.alvo_audacioso) return 'audacioso';
  if (g.alvo_dificil != null && valor >= g.alvo_dificil) return 'dificil';
  if (g.alvo_realista != null && valor >= g.alvo_realista) return 'realista';
  return null;
}
function proximoAlvo(g, valor) {
  for (const k of ['alvo_realista', 'alvo_dificil', 'alvo_audacioso']) if (g[k] != null && valor < g[k]) return g[k];
  return g.alvo_audacioso ?? g.alvo_dificil ?? g.alvo_realista ?? g.alvo ?? null;
}

// Ritmo de uma meta no período: esperado até hoje × feito.
export function ritmo(g, valor, today = todayStr(), cfg = null) {
  if (g.pausada) {
    return {
      esperado: null,
      status: '⏸️ Pausada / Arquivada',
      projecao: null,
      diarioBase: null,
      diarioReplanejado: null,
      pctTempo: 0,
    };
  }
  const adiantado = (cfg?.ritmoAdiantado ?? 105) / 100;
  const noRitmo = (cfg?.ritmoNoRitmo ?? 90) / 100;
  const alvo = Number(g.alvo) || null;
  if (!alvo) return { esperado: null, status: '⚪ Sem alvo numérico', projecao: null };
  const fim = g.periodo_fim || g.data_alvo || `${today.slice(0, 4)}-12-31`;
  // Se for meta anual e periodo_inicio antigo divergir do ano de conclusão (ex: 2026-01-01 para meta de 2027-12-31), usa o início do ano da meta.
  const anoFim = fim.slice(0, 4);
  const ini = (g.ciclo === 'anual' || !g.ciclo) && fim.endsWith('-12-31')
    ? `${anoFim}-01-01`
    : (g.periodo_inicio || (g.ciclo === 'anual' || !g.ciclo ? `${anoFim}-01-01` : g.criada));
  const total = Math.max(1, dias(ini, fim) + 1);
  if (today < ini) {
    return {
      esperado: 0,
      status: `⚪ Inicia em ${ini.slice(8, 10)}/${ini.slice(5, 7)}/${ini.slice(0, 4)}`,
      projecao: null,
      diarioBase: r2(alvo / total),
      diarioReplanejado: valor >= alvo ? 0 : r2((alvo - valor) / total),
      pctTempo: 0,
    };
  }
  const passados = Math.min(total, Math.max(0, dias(ini, today) + 1));
  const esperado = r2((alvo * passados) / total);
  let status;
  if (valor >= alvo) status = '🏆 Alvo atingido';
  else if (!esperado) status = '⚪ Ainda não começou';
  else if (valor >= esperado * adiantado) status = '🟢 Adiantado';
  else if (valor >= esperado * noRitmo) status = '🟡 No ritmo';
  else status = '🔴 Atrasado';
  let projecao = null;
  if (valor > 0 && passados > 0 && valor < alvo) {
    const porDia = valor / passados;
    projecao = addDaysStr(ini, Math.ceil(alvo / porDia) - 1);
  }
  const restantes = Math.max(1, dias(today, fim) + 1);
  return {
    esperado,
    status,
    projecao,
    diarioBase: r2(alvo / total),
    diarioReplanejado: valor >= alvo ? 0 : r2((alvo - valor) / restantes),
    pctTempo: Math.round((passados / total) * 100),
  };
}

function consistencia(g, ctx, today) {
  if (g.tipo_meta !== 'consistencia') return null;
  const h = ctx.habitos?.get(g.fonte_ref);
  const fixos = String(h?.dias_fixos || '').split(',').filter(Boolean).map(Number);
  const dow = (new Date(`${today}T12:00:00Z`).getUTCDay() + 6) % 7;
  const programadoHoje = !fixos.length || fixos.includes(dow);
  const feitoHoje = ctx.feitosHoje?.has(g.fonte_ref) || false;
  const seq = Number(g.atual) || 0;
  return {
    habito: h?.titulo || null,
    sequencia: seq,
    recorde: Math.max(seq, Number(g.recorde) || 0),
    feitoHoje,
    emRisco: seq > 0 && programadoHoje && !feitoHoje,
    ultimaQuebra: g.ultima_quebra,
  };
}

export function metaOut(g, ctx, today) {
  const c = ctx.calc.get(g.id) || { valorTotal: Number(g.atual) || 0, progresso: g.progresso };
  const valor = r2(c.valorTotal);
  const cons = consistencia(g, ctx, today);
  let rit = ritmo(g, valor, today, ctx.cfg);
  if (cons) {
    rit = {
      ...rit,
      esperado: null,
      projecao: null,
      status: valor >= (Number(g.alvo) || Infinity)
        ? `🏆 ${cons.sequencia} dias seguidos (alvo batido)`
        : cons.emRisco
          ? `⚠️ ${cons.sequencia} dias seguidos · sequência em risco hoje`
          : cons.sequencia
            ? `🔥 ${cons.sequencia} dias seguidos · recorde ${cons.recorde}`
            : `⚪ Sequência zerada${cons.ultimaQuebra ? ` (quebrou em ${cons.ultimaQuebra.slice(8, 10)}/${cons.ultimaQuebra.slice(5, 7)})` : ''} · recorde ${cons.recorde}`,
    };
  }
  const tipo = TIPOS_META.find((t) => t.chave === g.tipo_meta) || null;
  const apoiadores = (ctx.rows || [])
    .filter((x) => x.apoia_id === g.id)
    .map((x) => {
      const v = r2(ctx.calc.get(x.id)?.valorTotal || 0);
      const cx = consistencia(x, ctx, today);
      return {
        _id: x.id,
        titulo: x.titulo,
        tipo: x.tipo_meta,
        valor: v,
        alvo: x.alvo,
        status: cx
          ? (cx.emRisco ? '⚠️' : cx.sequencia ? '🔥' : '⚪') + ` ${cx.sequencia}d`
          : ritmo(x, v, today, ctx.cfg).status,
      };
    });
  return {
    tipo: g.tipo_meta,
    tipoInfo: tipo ? { emoji: tipo.emoji, titulo: tipo.titulo, nivel: tipo.nivel } : null,
    fonte: g.fonte || 'manual',
    fonteRef: g.fonte_ref,
    automatica: !!(g.fonte && g.fonte !== 'manual'),
    apoiaId: g.apoia_id,
    horizonte: g.horizonte,
    visionId: g.vision_id,
    consistencia: cons,
    apoiadores,
    _id: g.id,
    titulo: g.titulo,
    ciclo: g.ciclo,
    unidade: g.unidade,
    alvo: g.alvo,
    valor,
    progresso: c.progresso,
    dataAlvo: g.data_alvo,
    periodoInicio: g.periodo_inicio,
    periodoFim: g.periodo_fim,
    foco: !!g.foco,
    pausada: !!g.pausada,
    atingida: !!g.atingida_em || (g.alvo && valor >= g.alvo),
    niveis: { realista: g.alvo_realista, dificil: g.alvo_dificil, audacioso: g.alvo_audacioso },
    nivelAtingido: nivelAtingido(g, valor),
    proximoAlvo: proximoAlvo(g, valor),
    categoriaId: g.pillar_id,
    ritmo: rit,
  };
}

// Submetas (cadeia de desdobramento) do período atual (ou do início da meta se ela for de ano futuro).
export function cadeia(g, ctx, today) {
  const out = [];
  const iniMeta = g.periodo_inicio || (g.data_alvo ? `${g.data_alvo.slice(0, 4)}-01-01` : today);
  const refDia = today < iniMeta ? iniMeta : today;
  let pais = [g.id];
  for (let i = 0; i < 4 && pais.length; i++) {
    const filhos = ctx.rows.filter((r) => pais.includes(r.parent_id));
    const atuais = filhos.filter((f) => !f.periodo_inicio || (f.periodo_inicio <= refDia && f.periodo_fim >= refDia));
    for (const f of atuais) out.push(metaOut(f, ctx, today));
    pais = atuais.map((f) => f.id);
  }
  return out;
}

// Metas de um ciclo/período (para as revisões de semana, mês, trimestre e ano).
export async function metasDoPeriodo(owner, ciclo, ini, fim) {
  await schemaReady;
  const ctx = await carregar(owner);
  const today = todayStr();
  const lista = ctx.rows.filter((g) => {
    if (g.ciclo !== ciclo) return false;
    if (g.tipo_meta === 'jornada' && ciclo === 'anual') return !g.atingida_em;
    if (g.periodo_inicio) return g.periodo_inicio <= fim && g.periodo_fim >= ini;
    if (g.data_alvo) return (g.data_alvo >= ini && g.data_alvo <= fim) || (ciclo === 'anual' && g.data_alvo.slice(0, 4) === ini.slice(0, 4));
    return ciclo === 'anual' && !g.atingida_em;
  });
  return lista.map((g) => metaOut(g, ctx, today));
}

export const anuaisDe = (ctx, ano) =>
  ctx.rows.filter((g) => {
    if ((g.ciclo !== 'anual' && (g.ciclo || g.parent_id)) || g.parent_id) return false;
    if (!g.data_alvo) return true;
    return g.data_alvo.startsWith(String(ano));
  });

export function resolverAnuais(ctx, anoPedido, anoExplicito = false) {
  let ano = Number(anoPedido) || Number(todayStr().slice(0, 4));
  let anuais = anuaisDe(ctx, ano);
  // Se o usuário não pediu um ano explícito (ou pediu o ano atual que está vazio) e todas as metas dele são para o próximo ano, abre direto no ano das metas.
  if (!anuais.length && !anoExplicito) {
    const anosComMeta = [...new Set(
      ctx.rows
        .filter((g) => (g.ciclo === 'anual' || (!g.ciclo && !g.parent_id)) && !g.parent_id && g.data_alvo)
        .map((g) => Number(g.data_alvo.slice(0, 4)))
        .filter((y) => y > ano)
    )].sort((a, b) => a - b);
    if (anosComMeta.length) {
      ano = anosComMeta[0];
      anuais = anuaisDe(ctx, ano);
    }
  }
  return { ano, anuais };
}

export const alinhamentoMetasPlannerQueries = {
  'alinhamento:plannerMetas': async (req, args) => {
    const owner = await dono(req);
    const today = todayStr();
    const [cats, ctx, hoje] = await Promise.all([
      pilares(owner),
      carregar(owner),
      qs(`SELECT goal_id, COALESCE(SUM(delta), 0)::float8 AS feito FROM aln_goal_progress WHERE owner_email = $1 AND dia = $2 GROUP BY goal_id`, [owner, today]),
    ]);
    const { ano, anuais } = resolverAnuais(ctx, args?.ano, !!args?.anoExplicito);
    // Feito hoje: soma dos avanços na meta e nas submetas.
    const feitoHoje = (id) => {
      let total = 0;
      const ids = new Set([id]);
      let mudou = true;
      while (mudou) {
        mudou = false;
        for (const r of ctx.rows) if (r.parent_id && ids.has(r.parent_id) && !ids.has(r.id)) { ids.add(r.id); mudou = true; }
      }
      for (const h of hoje) if (ids.has(h.goal_id)) total += h.feito;
      return r2(total);
    };
    const todasMetas = anuais.map((g) => ({ ...metaOut(g, ctx, today), submetas: cadeia(g, ctx, today), feitoHoje: feitoHoje(g.id) }));
    const metas = todasMetas.filter((m) => !m.pausada);
    const metasPausadas = todasMetas.filter((m) => m.pausada);

    // Pilares
    const mensuraveis = metas.filter((m) => m.alvo && m.dataAlvo).length;
    const elasticas = metas.filter((m) => m.niveis.realista != null && m.niveis.dificil != null && m.niveis.audacioso != null).length;
    const porCat = cats.map((c) => ({ ...toConvex(c), total: metas.filter((m) => m.categoriaId === c.id).length }));
    const semCategoria = metas.filter((m) => !m.categoriaId).length;
    const catsOk = porCat.every((c) => c.total >= 1);
    const { minMetasAnuais: MIN_ANUAIS, maxMetasAnuais: MAX_ANUAIS } = ctx.cfg;
    const alertas = [];
    if (metas.length < MIN_ANUAIS) alertas.push(`📌 ${metas.length} metas anuais: o ideal é de ${MIN_ANUAIS} a ${MAX_ANUAIS}.`);
    if (metas.length > MAX_ANUAIS) alertas.push(`🚨 ${metas.length} metas anuais: mais de ${MAX_ANUAIS} dilui o foco.`);
    for (const c of porCat) {
      if (c.total === 0) alertas.push(`🚨 ${c.emoji || '📌'} ${c.nome}: nenhuma meta — pelo menos 1 meta por pilar.`);
      else if (c.total < 2) alertas.push(`${c.emoji || '📌'} ${c.nome}: ${c.total} meta — o ideal é 2 a 3.`);
      if (c.total > 3) alertas.push(`${c.emoji || '📌'} ${c.nome}: ${c.total} metas — mais de 3 desequilibra.`);
    }
    if (semCategoria) alertas.push(`🏷 ${semCategoria} meta(s) sem pilar.`);
    if (mensuraveis < metas.length) alertas.push(`📈 ${metas.length - mensuraveis} meta(s) sem alvo numérico ou data de conclusão.`);
    if (elasticas < metas.length) alertas.push(`✅ ${metas.length - elasticas} meta(s) sem os 3 níveis (realista · difícil · audaciosa).`);
    const atrasadas = metas.filter((m) => m.ritmo.status.startsWith('🔴'));
    if (atrasadas.length) alertas.push(`🔴 Atrasadas no ritmo: ${atrasadas.map((m) => m.titulo).slice(0, 4).join(', ')}. Replaneje.`);

    return {
      ano,
      categorias: porCat,
      metas: todasMetas,
      pausadasCount: metasPausadas.length,
      pilares: [
        { n: 1, chave: 'mensuravel', emoji: '📈', titulo: 'Mensurável', ok: metas.length > 0 && mensuraveis === metas.length, detalhe: `${mensuraveis}/${metas.length} com alvo e data de conclusão` },
        { n: 2, chave: 'elastica', emoji: '✅', titulo: 'Elástica', ok: metas.length > 0 && elasticas === metas.length, detalhe: `${elasticas}/${metas.length} com 3 níveis` },
        { n: 3, chave: 'diversificada', emoji: '📌', titulo: 'Diversificada', ok: catsOk && !semCategoria && metas.length >= MIN_ANUAIS && metas.length <= MAX_ANUAIS, detalhe: `${metas.length} metas · ≥1 por pilar · ${porCat.map((c) => `${c.emoji || ''}${c.total}`).join(' ')}` },
      ],
      alertas,
      divisores: DIVISOR,
    };
  },

  // Metas de hoje (Zona de Ação): alvo diário de cada meta anual com alvo (÷ 365 e replanejado).
  'alinhamento:metasHoje': async (req) => {
    const owner = await dono(req);
    const today = todayStr();
    const ctx = await carregar(owner);
    const hoje = await qs(`SELECT goal_id, COALESCE(SUM(delta), 0)::float8 AS feito FROM aln_goal_progress WHERE owner_email = $1 AND dia = $2 GROUP BY goal_id`, [owner, today]);
    const metas = anuaisDe(ctx, Number(today.slice(0, 4)))
      .filter((g) => g.alvo && !g.atingida_em && !g.pausada)
      .map((g) => {
        const m = metaOut(g, ctx, today);
        const ids = new Set([g.id, ...cadeia(g, ctx, today).map((s) => s._id)]);
        return { ...m, feitoHoje: r2(hoje.filter((h) => ids.has(h.goal_id)).reduce((a, h) => a + h.feito, 0)) };
      })
      .sort((a, b) => (b.foco ? 1 : 0) - (a.foco ? 1 : 0));
    return { metas };
  },
};

// Folha da cadeia (submeta mais detalhada do período de hoje) onde o avanço é lançado.
function folhaAtual(id, ctx, today) {
  let atual = id;
  for (let i = 0; i < 5; i++) {
    const f = ctx.rows.find((r) => r.parent_id === atual && r.periodo_inicio && r.periodo_inicio <= today && r.periodo_fim >= today);
    if (!f) break;
    atual = f.id;
  }
  return atual;
}

async function subirNivel(owner, id) {
  const ctx = await carregar(owner);
  const g = ctx.byId.get(id);
  if (!g) return null;
  const valor = ctx.calc.get(id)?.valorTotal || 0;
  const prox = proximoAlvo(g, valor);
  if (prox != null && Number(prox) !== Number(g.alvo)) {
    await q('UPDATE aln_goals SET alvo = $1 WHERE id = $2', [prox, id]);
    await recalcularMetas(owner);
    return { de: g.alvo, para: prox, nivel: nivelAtingido(g, valor) };
  }
  return null;
}

async function assertMeta(owner, id) {
  const g = (await q(`SELECT ${GOAL_COLS} FROM aln_goals WHERE id = $1 AND owner_email = $2`, [id, owner]))[0];
  if (!g) throw httpError('Meta não encontrada.', 404);
  return g;
}

export const alinhamentoMetasPlannerMutations = {
  // { id, pausada? } — pausa/arquiva ou reativa uma meta anual (sem excluí-la).
  'alinhamento:pausarMetaPlanner': async (req, args) => {
    const owner = await dono(req);
    const g = await assertMeta(owner, args?.id);
    const novaPausada = args?.pausada !== undefined ? !!args.pausada : !g.pausada;
    await q('UPDATE aln_goals SET pausada = $1, foco = CASE WHEN $1 THEN FALSE ELSE foco END WHERE id = $2 AND owner_email = $3', [
      novaPausada,
      g.id,
      owner,
    ]);
    return { success: true, pausada: novaPausada };
  },

  // { id, comDesdobramentos? } — exclui a meta; com o flag, também as submetas do desdobramento (trimestral → semanal).
  'alinhamento:excluirMetaPlanner': async (req, args) => {
    const owner = await dono(req);
    const id = String(args?.id || '');
    const existe = await q('SELECT id FROM aln_goals WHERE id = $1 AND owner_email = $2', [id, owner]);
    if (!existe[0]) throw httpError('Meta não encontrada.', 404);
    const r = args?.comDesdobramentos
      ? await q(
          `WITH RECURSIVE arvore AS (
             SELECT id FROM aln_goals WHERE id = $1 AND owner_email = $2
             UNION
             SELECT g.id FROM aln_goals g JOIN arvore a ON g.parent_id = a.id WHERE g.owner_email = $2
           )
           DELETE FROM aln_goals WHERE id IN (SELECT id FROM arvore) RETURNING id`,
          [id, owner]
        )
      : await q('DELETE FROM aln_goals WHERE id = $1 AND owner_email = $2 RETURNING id', [id, owner]);
    await recalcularMetas(owner).catch(() => null);
    return { success: true, excluidas: r.length };
  },

  // Categoria de meta = Pilar da Vida (cria ou renomeia o pilar).
  'alinhamento:salvarCategoriaMeta': async (req, args) => {
    const owner = await dono(req);
    const nome = texto(args?.nome, 255);
    if (!nome) throw httpError('Dê um nome ao pilar.');
    if (args.id) {
      await q('UPDATE aln_pillars SET titulo = $1, icone = COALESCE($2, icone) WHERE id = $3 AND owner_email = $4', [nome, texto(args.emoji, 16), args.id, owner]);
      return { id: args.id };
    }
    const r = await q(
      `INSERT INTO aln_pillars (owner_email, titulo, icone, ordem) VALUES ($1::varchar,$2,$3,(SELECT COALESCE(MAX(ordem),0)+1 FROM aln_pillars WHERE owner_email = $1::varchar)) RETURNING id`,
      [owner, nome, texto(args.emoji, 16)]
    );
    return { id: r[0].id };
  },

  'alinhamento:excluirCategoriaMeta': async () => {
    throw httpError('Pilares são excluídos na tela de Pilares da Vida (eles conectam metas, hábitos e visões).');
  },

  // Nova meta anual com os 3 pilares: { titulo, categoriaId, unidade, realista, dificil, audacioso, dataAlvo?, pillarId? }
  'alinhamento:criarMetaAnual': async (req, args) => {
    const owner = await dono(req);
    const titulo = texto(args?.titulo);
    if (!titulo) throw httpError('Dê um nome à meta.');
    const [re, di, au] = [num(args.realista), num(args.dificil), num(args.audacioso)];
    const anoHoje = todayStr().slice(0, 4);
    const dataAlvo = optionalDate(args.dataAlvo, 'Data') || `${anoHoje}-12-31`;
    const anoMeta = dataAlvo.slice(0, 4);
    const r = await q(
      `INSERT INTO aln_goals (owner_email, titulo, ciclo, unidade, alvo, atual, alvo_realista, alvo_dificil, alvo_audacioso, categoria_id, data_alvo,
         pillar_id, periodo_inicio, periodo_fim, progresso)
       VALUES ($1,$2,'anual',$3,$4,0,$5,$6,$7,NULL,$8,$9,$10,$11,0) RETURNING id`,
      [
        owner, titulo, texto(args.unidade, 30), re ?? di ?? au, re, di, au,
        dataAlvo,
        [args.pillarId, args.categoriaId].find((x) => x && UUID.test(String(x))) || null,
        `${anoMeta}-01-01`,
        dataAlvo,
      ]
    );
    return { id: r[0].id };
  },

  // { id, realista?, dificil?, audacioso?, categoriaId?, unidade?, dataAlvo? } — o alvo ativo = primeiro nível ainda não batido.
  'alinhamento:definirNiveisMeta': async (req, args) => {
    const owner = await dono(req);
    const g = await assertMeta(owner, args?.id);
    const [re, di, au] = [num(args.realista), num(args.dificil), num(args.audacioso)];
    if (re != null && di != null && di < re) throw httpError('O nível difícil deve ser maior que o realista.');
    if (di != null && au != null && au < di) throw httpError('O nível audacioso deve ser maior que o difícil.');
    await q(
      `UPDATE aln_goals SET alvo_realista = $1, alvo_dificil = $2, alvo_audacioso = $3,
         pillar_id = CASE WHEN $4 THEN $5::uuid ELSE pillar_id END, unidade = COALESCE($6, unidade),
         data_alvo = COALESCE($7::date, data_alvo), ciclo = COALESCE(ciclo, 'anual') WHERE id = $8`,
      [
        re, di, au,
        args.categoriaId !== undefined, args.categoriaId && UUID.test(String(args.categoriaId)) ? args.categoriaId : null,
        texto(args.unidade, 30), optionalDate(args.dataAlvo, 'Data'), g.id,
      ]
    );
    // Alvo ativo conforme o progresso.
    const ctx = await carregar(owner);
    const atual = ctx.byId.get(g.id);
    const prox = proximoAlvo(atual, ctx.calc.get(g.id)?.valorTotal || 0);
    if (prox != null) await q('UPDATE aln_goals SET alvo = $1 WHERE id = $2', [prox, g.id]);
    await recalcularMetas(owner);
    return { success: true };
  },

  // Desdobra a meta anual nos períodos atuais: { id, niveis: ['trimestral','mensal','semanal'] } (÷ 4 · ÷ 12 · ÷ 48).
  'alinhamento:desdobrarMeta': async (req, args) => {
    const owner = await dono(req);
    const g = await assertMeta(owner, args?.id);
    if (!g.alvo) throw httpError('Defina um alvo numérico antes de desdobrar.');
    const today = todayStr();
    const niveis = NIVEIS.filter((n) => (Array.isArray(args.niveis) ? args.niveis : NIVEIS).includes(n));
    let pai = g;
    const criadas = [];
    const baseDia = today < (g.periodo_inicio || `${(g.data_alvo || today).slice(0, 4)}-01-01`)
      ? (g.periodo_inicio || `${(g.data_alvo || today).slice(0, 4)}-01-01`)
      : today;
    for (const nivel of niveis) {
      const p = await periodoDe(owner, nivel, baseDia);
      const existente = (await q(
        `SELECT ${GOAL_COLS} FROM aln_goals WHERE owner_email = $1 AND parent_id = $2 AND ciclo = $3 AND periodo_inicio = $4`,
        [owner, pai.id, nivel, p.inicio]
      ))[0];
      if (existente) {
        pai = existente;
        continue;
      }
      const alvo = r2(Number(g.alvo) / DIVISOR[nivel]);
      const r = await q(
        `INSERT INTO aln_goals (owner_email, titulo, ciclo, parent_id, unidade, alvo, atual, data_alvo, periodo_inicio, periodo_fim, categoria_id,
           pillar_id, ciclo_id, progresso)
         VALUES ($1,$2,$3,$4,$5,$6,0,$7,$8,$9,$10,$11,$12,0) RETURNING ${GOAL_COLS}`,
        [owner, `${g.titulo} · ${p.rotulo}`.slice(0, 255), nivel, pai.id, g.unidade, alvo, p.fim, p.inicio, p.fim, g.categoria_id, g.pillar_id, p.cicloId || null]
      );
      criadas.push({ nivel, titulo: r[0].titulo, alvo });
      pai = r[0];
    }
    await recalcularMetas(owner);
    return { criadas };
  },

  // Replaneja os alvos das submetas atuais pelo que falta: (alvo do pai − feito fora do período) ÷ períodos restantes.
  'alinhamento:replanejarMeta': async (req, args) => {
    const owner = await dono(req);
    await assertMeta(owner, args?.id);
    const today = todayStr();
    const ctx = await carregar(owner);
    const ajustes = [];
    let pai = ctx.byId.get(args.id);
    for (let i = 0; i < 4; i++) {
      const filho = ctx.rows.find((r) => r.parent_id === pai.id && r.periodo_inicio && r.periodo_inicio <= today && r.periodo_fim >= today);
      if (!filho) break;
      const alvoPai = Number(pai.alvo) || 0;
      const valorPai = ctx.calc.get(pai.id)?.valorTotal || 0;
      const valorFilho = ctx.calc.get(filho.id)?.valorTotal || 0;
      const fimPai = pai.periodo_fim || pai.data_alvo || `${today.slice(0, 4)}-12-31`;
      const n = periodosRestantes(filho.ciclo, today, fimPai);
      const restanteFora = Math.max(0, alvoPai - (valorPai - valorFilho));
      const novo = r2(restanteFora / n);
      if (novo !== Number(filho.alvo)) {
        await q('UPDATE aln_goals SET alvo = $1 WHERE id = $2', [novo, filho.id]);
        ajustes.push({ nivel: filho.ciclo, de: filho.alvo, para: novo, periodosRestantes: n });
        filho.alvo = novo;
      }
      pai = filho;
    }
    await recalcularMetas(owner);
    return { ajustes };
  },

  // Registra um avanço (+valor) na submeta do período atual; sobe pela cadeia e destrava o próximo nível.
  'alinhamento:registrarAvancoMeta': async (req, args) => {
    const owner = await dono(req);
    const g = await assertMeta(owner, args?.id);
    if (g.fonte && g.fonte !== 'manual') throw httpError('Esta meta é medida automaticamente pela fonte escolhida.');
    const valor = Number(String(args?.valor ?? '').replace(',', '.'));
    if (!Number.isFinite(valor) || valor === 0) throw httpError('Informe o avanço (ex.: 1, 2,5).');
    const today = todayStr();
    const ctx = await carregar(owner);
    const folha = folhaAtual(g.id, ctx, today);
    await q('UPDATE aln_goals SET atual = GREATEST(0, COALESCE(atual, 0) + $1) WHERE id = $2', [valor, folha]);
    await q('INSERT INTO aln_goal_progress (goal_id, owner_email, dia, delta) VALUES ($1, $2, $3, $4)', [folha, owner, today, valor]);
    await recalcularMetas(owner);
    // Raiz da cadeia (meta anual) para destravar o próximo nível.
    let raiz = ctx.byId.get(g.id);
    while (raiz?.parent_id && ctx.byId.get(raiz.parent_id)) raiz = ctx.byId.get(raiz.parent_id);
    const nivel = raiz ? await subirNivel(owner, raiz.id) : null;
    return { lancadoEm: folha, nivel };
  },
};
