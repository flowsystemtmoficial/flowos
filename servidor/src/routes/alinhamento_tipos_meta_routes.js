// ============================================================
// alinhamento_tipos_meta_routes.js — Triforce: Tipos de Meta (níveis 1–4) e medição automática
//   ✅ Processo (nível 1): número ultraespecífico no ciclo (5 livros no mês; 500 palavras/dia) → Dias e Semanas
//   💪 Consistência (nível 2): dias consecutivos executando o processo (30 dias meditando) → Meses
//   🏆 Resultado (nível 3): obtido pela consistência dos processos (gordura corporal; R$ 20 mil/mês) → Meses e Trimestres
//   🧭 Jornada (nível 4): sequência de resultados consistentes (1000 dias meditando; 1000 livros) → Anos (8 Horizontes)
//   Fontes de medição: manual · check-ins de hábito · minutos de hábito · km de corrida · livros lidos · tarefas de um plano.
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { cerebroPool } from '../db_cerebro.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, todayStr } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);
const UUID = /^[0-9a-f-]{36}$/i;

export const TIPOS_META = [
  { chave: 'processo', nivel: 1, emoji: '✅', titulo: 'Processos', definicao: 'Número ultraespecífico que deve ser atingido durante o ciclo',
    exemplos: '5 livros no mês; escrever 500 palavras por dia', ciclos: ['semanal', 'mensal'], ciclo: 'Dias e Semanas (blocos de tempo e Calendário Vital)' },
  { chave: 'consistencia', nivel: 2, emoji: '💪', titulo: 'Consistência', definicao: 'Número de dias consecutivos executando o processo',
    exemplos: '30 dias consecutivos meditando; 60 dias consecutivos treinando', ciclos: ['mensal'], ciclo: 'Meses (planejamento mensal)' },
  { chave: 'resultado', nivel: 3, emoji: '🏆', titulo: 'Resultados', definicao: 'Resultado obtido a partir da consistência dos processos',
    exemplos: 'Reduzir % de gordura corporal (🥗 + 💪); faturar 20 mil ao mês (💎 + 📢)', ciclos: ['mensal', 'trimestral'], ciclo: 'Meses e Trimestres (12 semanas)' },
  { chave: 'jornada', nivel: 4, emoji: '🧭', titulo: 'Jornada', definicao: 'Sequência de resultados consistentes',
    exemplos: '1000 dias meditando; 1 milhão ao ano; ler 1000 livros', ciclos: ['anual'], ciclo: 'Anos (os 8 Horizontes da Clareza Mental)' },
];
export const FONTES = [
  { chave: 'manual', titulo: '✍️ Manual (registro de avanço)', ref: null },
  { chave: 'habito_checkins', titulo: '🔁 Check-ins de um hábito', ref: 'habito' },
  { chave: 'habito_minutos', titulo: '⏱ Minutos de um hábito', ref: 'habito' },
  { chave: 'corridas_km', titulo: '🏃 Km de corridas', ref: null },
  { chave: 'livros_lidos', titulo: '📚 Livros lidos (Segundo Cérebro)', ref: null },
  { chave: 'tarefas_plano', titulo: '✅ Tarefas concluídas de um plano', ref: 'plano' },
];
export const HORIZONTES = [
  { chave: 'valores', titulo: '👤 Valores & ID' },
  { chave: 'visoes_infinitas', titulo: '👁️ As 3 Visões Infinitas' },
  { chave: 'sonhos', titulo: '🚀 Grandes Sonhos & Metas do ano' },
  { chave: 'habitos', titulo: '🧘 Hábitos & Rotina' },
  { chave: 'habilidades', titulo: '🧠 Habilidades Valiosas' },
  { chave: 'areas', titulo: '🏛️ Os 3 Pilares da Vida Significativa' },
  { chave: 'projetos', titulo: '✅ Planos de Ação' },
  { chave: 'acoes', titulo: '⚔️ Tarefas Vitais' },
];
const CHAVES_TIPO = TIPOS_META.map((t) => t.chave);
const CHAVES_FONTE = FONTES.map((f) => f.chave);

export const schemaTipos = (async () => {
  try {
    for (let i = 0; i < 30; i++) {
      const t = await alinhamentoPool.query("SELECT to_regclass('aln_goals') AS g");
      if (t.rows[0].g) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    await alinhamentoPool.query(`
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS tipo_meta VARCHAR(12);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS fonte VARCHAR(20);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS fonte_ref VARCHAR(64);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS apoia_id UUID REFERENCES aln_goals(id) ON DELETE SET NULL;
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS horizonte VARCHAR(20);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS recorde NUMERIC(14,2);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS ultima_quebra DATE;
    `);
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar Tipos de Meta:', err.message);
  }
})();

const auto = (g) => g.fonte && g.fonte !== 'manual';

// Sequência de dias consecutivos (só dias programados contam; hoje ainda em aberto não quebra).
export function sequencias(feitos, fixos, today) {
  const programado = (d) => {
    if (!fixos.size) return true;
    return fixos.has((new Date(`${d}T12:00:00Z`).getUTCDay() + 6) % 7);
  };
  let atual = 0;
  for (let d = today, i = 0; i < 2000; d = addDaysStr(d, -1), i++) {
    if (!programado(d)) continue;
    if (feitos.has(d)) atual += 1;
    else if (d === today) continue;
    else break;
  }
  let recorde = 0;
  let run = 0;
  const datas = [...feitos].sort();
  if (datas.length) {
    for (let d = datas[0]; d <= today; d = addDaysStr(d, 1)) {
      if (!programado(d)) continue;
      if (feitos.has(d)) {
        run += 1;
        recorde = Math.max(recorde, run);
      } else if (d !== today) run = 0;
    }
  }
  const emRisco = atual > 0 && programado(today) && !feitos.has(today);
  return { atual, recorde: Math.max(recorde, atual), emRisco, feitoHoje: feitos.has(today) };
}

function periodo(g, today) {
  let ini;
  if (g.tipo_meta === 'jornada') ini = g.periodo_inicio || '1970-01-01';
  else if (g.periodo_inicio) ini = g.periodo_inicio;
  else if (g.ciclo === 'anual' || !g.ciclo) ini = `${(g.data_alvo || today).slice(0, 4)}-01-01`;
  else ini = g.criada || today;
  let fim = g.periodo_fim || g.data_alvo || today;
  if (fim > today) fim = today;
  return { ini, fim };
}

// Mede as metas com fonte automática e grava atual (descontando os ciclos menores para não somar duas vezes).
const ultimaSync = new Map();
const SYNC_TTL = 5 * 60 * 1000;

/// Chamado pelo convex_emu após qualquer mutação alinhamento:/cerebro: — a próxima leitura volta a medir.
export function invalidarMedicoes() {
  ultimaSync.clear();
}

export async function sincronizarMedicoes(owner, { forcar = false } = {}) {
  const t = ultimaSync.get(owner);
  if (!forcar && t && Date.now() - t < SYNC_TTL) return;
  ultimaSync.set(owner, Date.now());
  await schemaTipos;
  const today = todayStr();
  const rows = await qs(
    `SELECT id, parent_id, ciclo, tipo_meta, fonte, fonte_ref, atual::float8 AS atual, recorde::float8 AS recorde,
            periodo_inicio::text AS periodo_inicio, periodo_fim::text AS periodo_fim, data_alvo::text AS data_alvo,
            created_at::date::text AS criada, atingida_em
       FROM aln_goals WHERE owner_email = $1`,
    [owner]
  );
  if (!rows.some(auto)) return;
  const habIds = [...new Set(rows.filter((g) => g.fonte?.startsWith('habito_') && UUID.test(String(g.fonte_ref || ''))).map((g) => g.fonte_ref))];
  const projIds = [...new Set(rows.filter((g) => g.fonte === 'tarefas_plano' && UUID.test(String(g.fonte_ref || ''))).map((g) => g.fonte_ref))];
  const [cks, habs, corridas, livros, tarefas] = await Promise.all([
    habIds.length ? qs(`SELECT task_id, dia::text AS dia, COALESCE(minutos, 0)::int AS minutos FROM aln_task_checkins WHERE owner_email = $1 AND task_id = ANY($2::uuid[])`, [owner, habIds]) : [],
    habIds.length ? qs(`SELECT id, dias_fixos FROM aln_tasks WHERE owner_email = $1 AND id = ANY($2::uuid[])`, [owner, habIds]) : [],
    rows.some((g) => g.fonte === 'corridas_km') ? qs(`SELECT dia::text AS dia, COALESCE(distancia_km, 0)::float8 AS km FROM aln_corridas WHERE owner_email = $1`, [owner]) : [],
    rows.some((g) => g.fonte === 'livros_lidos')
      ? cerebroPool
          .query(`SELECT COALESCE(data_termino, updated_at::date)::text AS dia FROM cer_livros WHERE owner_email = $1 AND status = 'lido'`, [owner])
          .then((r) => r.rows)
          .catch(() => [])
      : [],
    projIds.length ? qs(`SELECT project_id, feita_em::text AS dia FROM aln_tasks WHERE owner_email = $1 AND project_id = ANY($2::uuid[]) AND feita_em IS NOT NULL`, [owner, projIds]) : [],
  ]);
  const medir = (g) => {
    const { ini, fim } = periodo(g, today);
    const dentro = (d) => d && d >= ini && d <= fim;
    switch (g.fonte) {
      case 'habito_checkins':
        return cks.filter((c) => c.task_id === g.fonte_ref && dentro(c.dia)).length;
      case 'habito_minutos':
        return cks.filter((c) => c.task_id === g.fonte_ref && dentro(c.dia)).reduce((a, c) => a + c.minutos, 0);
      case 'corridas_km':
        return Math.round(corridas.filter((c) => dentro(c.dia)).reduce((a, c) => a + c.km, 0) * 100) / 100;
      case 'livros_lidos':
        return livros.filter((l) => dentro(l.dia)).length;
      case 'tarefas_plano':
        return tarefas.filter((t) => t.project_id === g.fonte_ref && dentro(t.dia)).length;
      default:
        return null;
    }
  };
  const filhos = new Map();
  for (const r of rows) if (r.parent_id) filhos.set(r.parent_id, [...(filhos.get(r.parent_id) || []), r]);
  const valor = new Map();
  const updates = [];
  const visitar = (g, pilha = new Set()) => {
    if (valor.has(g.id) || pilha.has(g.id)) return valor.get(g.id) || 0;
    pilha.add(g.id);
    const soma = (filhos.get(g.id) || []).reduce((a, f) => a + visitar(f, pilha), 0);
    let atual = Number(g.atual) || 0;
    if (g.tipo_meta === 'consistencia' && g.fonte?.startsWith('habito_')) {
      const feitos = new Set(cks.filter((c) => c.task_id === g.fonte_ref).map((c) => c.dia));
      const h = habs.find((x) => x.id === g.fonte_ref);
      const fixos = new Set(String(h?.dias_fixos || '').split(',').filter(Boolean).map(Number));
      const s = sequencias(feitos, fixos, today);
      const quebrou = atual > 0 && s.atual === 0;
      if (s.atual !== atual || (s.recorde || 0) > (Number(g.recorde) || 0) || quebrou) {
        updates.push({ id: g.id, atual: s.atual, recorde: Math.max(s.recorde, Number(g.recorde) || 0), quebra: quebrou ? today : null });
      }
      atual = s.atual;
      valor.set(g.id, atual);
      return atual;
    }
    if (auto(g)) {
      const t = medir(g);
      if (t != null) {
        const novo = Math.max(0, Math.round((t - soma) * 100) / 100);
        if (novo !== atual) updates.push({ id: g.id, atual: novo });
        atual = novo;
      }
    }
    valor.set(g.id, atual + soma);
    return atual + soma;
  };
  for (const r of rows) visitar(r);
  for (const u of updates) {
    await q(
      `UPDATE aln_goals SET atual = $1, recorde = COALESCE($2, recorde), ultima_quebra = COALESCE($3::date, ultima_quebra) WHERE id = $4`,
      [u.atual, u.recorde ?? null, u.quebra ?? null, u.id]
    );
  }
}

// Detalhe de consistência (sequência atual, recorde, risco) para a meta.
export async function consistenciaDe(owner, g) {
  if (g.tipo_meta !== 'consistencia' || !UUID.test(String(g.fonte_ref || ''))) return null;
  const today = todayStr();
  const [cks, h] = await Promise.all([
    qs(`SELECT dia::text AS dia FROM aln_task_checkins WHERE owner_email = $1 AND task_id = $2`, [owner, g.fonte_ref]),
    qs(`SELECT titulo, dias_fixos FROM aln_tasks WHERE id = $1`, [g.fonte_ref]),
  ]);
  const s = sequencias(new Set(cks.map((c) => c.dia)), new Set(String(h[0]?.dias_fixos || '').split(',').filter(Boolean).map(Number)), today);
  return { ...s, recorde: Math.max(s.recorde, Number(g.recorde) || 0), habito: h[0]?.titulo || null, ultimaQuebra: g.ultima_quebra || null };
}

export const alinhamentoTiposMetaQueries = {
  'alinhamento:opcoesTiposMeta': async (req) => {
    await schemaTipos;
    const owner = await requireOwner(req);
    const [habitos, planos, visoes, resultados] = await Promise.all([
      qs(`SELECT id, titulo FROM aln_tasks WHERE owner_email = $1 AND diaria AND ativo IS NOT FALSE ORDER BY titulo`, [owner]),
      qs(`SELECT id, titulo, icone FROM aln_projects WHERE owner_email = $1 AND status NOT IN ('concluido','cancelado') ORDER BY titulo`, [owner]),
      qs(`SELECT id, titulo, tipo FROM aln_visions WHERE owner_email = $1 AND ativa IS NOT FALSE ORDER BY titulo`, [owner]),
      qs(`SELECT id, titulo, tipo_meta FROM aln_goals WHERE owner_email = $1 AND atingida_em IS NULL AND tipo_meta IN ('resultado','jornada') ORDER BY titulo`, [owner]),
    ]);
    return {
      tipos: TIPOS_META,
      fontes: FONTES,
      horizontes: HORIZONTES,
      habitos: habitos.map(toConvex),
      planos: planos.map(toConvex),
      visoes: visoes.map(toConvex),
      apoiaveis: resultados.map(toConvex),
    };
  },
};

export const alinhamentoTiposMetaMutations = {
  // { id, tipo, fonte?, fonteRef?, apoiaId?, visionId?, horizonte?, alvo? }
  'alinhamento:configurarTipoMeta': async (req, args) => {
    await schemaTipos;
    const owner = await requireOwner(req);
    const g = (await q('SELECT id FROM aln_goals WHERE id = $1 AND owner_email = $2', [args?.id, owner]))[0];
    if (!g) throw httpError('Meta não encontrada.', 404);
    const tipo = CHAVES_TIPO.includes(args.tipo) ? args.tipo : null;
    const fonte = CHAVES_FONTE.includes(args.fonte) ? args.fonte : 'manual';
    const ref = args.fonteRef && UUID.test(String(args.fonteRef)) ? String(args.fonteRef) : null;
    if (tipo === 'consistencia' && !(fonte.startsWith('habito_') && ref)) throw httpError('Meta de consistência precisa de um hábito (dias consecutivos).');
    if ((fonte.startsWith('habito_') || fonte === 'tarefas_plano') && !ref) throw httpError('Escolha o hábito ou o plano da medição.');
    const apoia = args.apoiaId && UUID.test(String(args.apoiaId)) && args.apoiaId !== g.id ? String(args.apoiaId) : null;
    const alvo = args.alvo == null || args.alvo === '' ? null : Number(String(args.alvo).replace(',', '.'));
    await q(
      `UPDATE aln_goals SET tipo_meta = $1, fonte = $2, fonte_ref = $3, apoia_id = $4,
         vision_id = CASE WHEN $5 THEN $6::uuid ELSE vision_id END, horizonte = $7,
         alvo = COALESCE($8, alvo), alvo_realista = CASE WHEN $8 IS NOT NULL AND alvo_realista IS NULL THEN $8 ELSE alvo_realista END
       WHERE id = $9`,
      [
        tipo, fonte, ref, apoia,
        args.visionId !== undefined, args.visionId && UUID.test(String(args.visionId)) ? args.visionId : null,
        HORIZONTES.some((h) => h.chave === args.horizonte) ? args.horizonte : tipo === 'jornada' ? 'sonhos' : null,
        Number.isFinite(alvo) && alvo > 0 ? alvo : null,
        g.id,
      ]
    );
    await sincronizarMedicoes(owner);
    return { success: true };
  },
};
