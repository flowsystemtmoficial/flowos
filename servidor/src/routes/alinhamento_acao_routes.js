// ============================================================
// alinhamento_acao_routes.js — Triforce: Zona de Ação ⚔️
//   Execução do plano de ação: Calendário Vital · Planos de Ação · Metas · Hábitos & Rotina.
//   Priorização das batalhas vitais do dia em 5 camadas:
//     1 🧭 Alinhamento (serve a meta/plano em foco?)  2 🚨 Urgência × Importância (Eisenhower)
//     3 🎯 Impacto 80/20 (alavancagem)  4 ⚡ Energia & capacidade (cabe agora?)  5 🐸 Resistência (coma o sapo)
//   Os 6 Passos Vitais da Execução Diária (execute a coisa certa na hora certa, analise e refine):
//     3 Passos de Ação 👊: 1 📌 Defina as atividades vitais  2 📌 Defina os blocos de tempo  3 📌 Proteja os blocos
//     3 Passos de Mensuração 📋: 4 Registre hábitos e tarefas  5 Reflita sobre a performance  6 Anote as vitórias e pense no amanhã
//   Ciclo: Alinhamento da Vida → Execução do Plano → Mensuração do Progresso → Revisão de Ciclos de Feedback → (volta).
//   Reaproveita o Diário de Performance (passo 5) e o Fechamento do dia (passo 6, que já define o Vital 3 de amanhã).
//   Objetivo: mais foco, motivação, consistência e performance; menos estresse e ansiedade.
// ============================================================
import { getConfig } from './alinhamento_config_routes.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, todayStr } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';
import { alinhamentoProjetoQueries } from './alinhamento_projeto_routes.js';
import { alinhamentoZonaHubQueries } from './alinhamento_zonahub_routes.js';
import { alinhamentoPlanosMutations } from './alinhamento_planos_routes.js';
import { CAMADAS_SEMANA, segundaDe } from './alinhamento_semana_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);
const texto = (v) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, 5000) : null;
};
const nota = (v) => (v === undefined || v === null || v === '' ? null : Math.max(1, Math.min(5, Math.round(Number(v)))));
const pct = (a, b) => (b ? Math.round((a / b) * 100) : null);
const media = (xs) => (xs.length ? Math.round((xs.reduce((a, b) => a + b, 0) / xs.length) * 10) / 10 : null);
const HORA = /^([01]\d|2[0-3]):[0-5]\d$/;

export const PASSOS = [
  { chave: 'vitais', n: 1, grupo: 'acao', emoji: '📌', titulo: 'Defina as atividades vitais do dia', dica: 'Passe as tarefas pelas 5 camadas e fique com o Vital 3.' },
  { chave: 'blocos', n: 2, grupo: 'acao', emoji: '📌', titulo: 'Defina os blocos de tempo', dica: 'Dê um horário a cada batalha vital. O que não tem horário vira desejo.' },
  { chave: 'proteger', n: 3, grupo: 'acao', emoji: '📌', titulo: 'Proteja os blocos de tempo', dica: 'Inicie o bloco, celular longe, sem interrupções. Ao encerrar, avalie se protegeu.' },
  { chave: 'registrar', n: 4, grupo: 'mensuracao', emoji: '📋', titulo: 'Registre os hábitos e tarefas', dica: 'Marque hábitos e batalhas e anote o que entrou fora do plano.' },
  { chave: 'refletir', n: 5, grupo: 'mensuracao', emoji: '📋', titulo: 'Reflita sobre a performance do dia', dica: 'Diário de Performance: avalie o processo com palavras, só o que você controla.' },
  { chave: 'vitorias', n: 6, grupo: 'mensuracao', emoji: '📋', titulo: 'Anote as vitórias e pense no amanhã', dica: 'Fechamento do dia: vitórias, o que melhorar e o Vital 3 de amanhã.' },
];
const CHAVES_PASSO = PASSOS.map((p) => p.chave);

// Camadas oficiais = Planejamento Semanal (0 urgente · 1 não negociável · 2 central · 3 vital · 4 secundária).
// Os 5 critérios abaixo só desempatam DENTRO de cada camada.
export const CAMADAS = [
  { n: 1, chave: 'alinhamento', emoji: '🧭', titulo: 'Alinhamento', pergunta: 'Serve a uma meta, plano ou batalha em foco?', max: 25 },
  { n: 2, chave: 'eisenhower', emoji: '🚨', titulo: 'Urgência × Importância', pergunta: 'Importante e urgente? (Eisenhower)', max: 25 },
  { n: 3, chave: 'impacto', emoji: '🎯', titulo: 'Impacto 80/20', pergunta: 'É dos 20% que geram 80% do resultado?', max: 20 },
  { n: 4, chave: 'energia', emoji: '⚡', titulo: 'Energia & capacidade', pergunta: 'Combina com sua energia agora e cabe no dia?', max: 15 },
  { n: 5, chave: 'resistencia', emoji: '🐸', titulo: 'Resistência', pergunta: 'É o sapo que você vem adiando?', max: 15 },
];

const QUADRANTES = {
  q1: { emoji: '🔥', titulo: 'Fazer agora', pontos: 25 },
  q2: { emoji: '🛡', titulo: 'Proteger / agendar', pontos: 20 },
  q3: { emoji: '🤝', titulo: 'Reduzir / delegar', pontos: 8 },
  q4: { emoji: '🗑', titulo: 'Eliminar', pontos: 0 },
};

const schemaReady = (async () => {
  try {
    for (let i = 0; i < 30; i++) {
      const t = await alinhamentoPool.query("SELECT to_regclass('aln_tasks') AS t");
      if (t.rows[0].t) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    await alinhamentoPool.query(`
      CREATE TABLE IF NOT EXISTS aln_execucao_dia (
        owner_email VARCHAR(255) NOT NULL,
        dia DATE NOT NULL,
        passos TEXT[] NOT NULL DEFAULT '{}',
        intencao TEXT,
        sentir VARCHAR(80),
        vitais TEXT[] NOT NULL DEFAULT '{}',
        estresse_manha SMALLINT,
        estresse_noite SMALLINT,
        ansiedade_manha SMALLINT,
        ansiedade_noite SMALLINT,
        motivacao SMALLINT,
        foco SMALLINT,
        energia SMALLINT,
        checkpoint TEXT,
        vitorias TEXT,
        aprendizado TEXT,
        amanha TEXT,
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (owner_email, dia)
      );
      ALTER TABLE aln_execucao_dia ADD COLUMN IF NOT EXISTS nota_performance SMALLINT;
      CREATE TABLE IF NOT EXISTS aln_blocos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        task_id UUID REFERENCES aln_tasks(id) ON DELETE SET NULL,
        titulo VARCHAR(255),
        dia DATE NOT NULL,
        inicio TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        fim TIMESTAMPTZ,
        minutos INTEGER,
        protegido VARCHAR(8),
        interrupcoes SMALLINT,
        nota TEXT
      );
      CREATE INDEX IF NOT EXISTS idx_aln_blocos_owner ON aln_blocos(owner_email, dia DESC);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS fora_plano BOOLEAN NOT NULL DEFAULT FALSE;
      CREATE TABLE IF NOT EXISTS aln_checkin_pulos (
        owner_email VARCHAR(255) NOT NULL,
        dia DATE NOT NULL,
        motivo TEXT,
        vezes INTEGER NOT NULL DEFAULT 1,
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (owner_email, dia)
      );
    `);
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar Zona de Ação:', err.message);
  }
})();

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

function periodoAtual(arg) {
  if (['manha', 'tarde', 'noite'].includes(arg)) return arg;
  const h = (new Date().getUTCHours() + 21) % 24; // horário de Brasília
  return h < 12 ? 'manha' : h < 18 ? 'tarde' : 'noite';
}

const ENERGIA_PERIODO = { manha: 'alta', tarde: 'media', noite: 'baixa' };
const NIVEL_ENERGIA = { baixa: 0, media: 1, alta: 2 };

// Passa uma tarefa pelas 5 camadas.
function priorizar(t, ctx) {
  const { today, metasFoco, projetosFoco, periodo } = ctx;
  const motivos = [];
  // 1 · Alinhamento
  let alinhamento = 0;
  if (t.goal_id && metasFoco.has(t.goal_id)) {
    alinhamento = 25;
    motivos.push('meta em foco');
  } else if (t.project_id && projetosFoco.has(t.project_id)) {
    alinhamento = 22;
    motivos.push('plano em foco');
  } else if (t.batalha_id) {
    alinhamento = 20;
    motivos.push('batalha do plano');
  } else if (t.goal_id || t.project_id) {
    alinhamento = 15;
  } else if (t.vision_id || t.identity_id || t.pillar_id) {
    alinhamento = 10;
  }
  // 2 · Eisenhower
  const prazo = t.data_fim || t.data_prevista || t.data_inicio;
  const atrasada = !!prazo && prazo < today;
  const urgente = !!prazo && prazo <= addDaysStr(today, 1);
  const importante = !!t.vital || t.prioridade === 'alta' || alinhamento >= 15 || !!t.top3;
  const quadrante = importante && urgente ? 'q1' : importante ? 'q2' : urgente ? 'q3' : 'q4';
  if (atrasada) motivos.push('atrasada');
  // 3 · Impacto 80/20
  let impacto = t.prioridade === 'alta' ? 12 : t.prioridade === 'media' ? 6 : 2;
  if (t.vital) impacto += 4;
  if (t.batalha_id || t.goal_id) impacto += 4;
  impacto = Math.min(20, impacto);
  // 4 · Energia & capacidade
  const exige = t.energia || 'media';
  const tenho = ENERGIA_PERIODO[periodo];
  const dif = Math.abs(NIVEL_ENERGIA[exige] - NIVEL_ENERGIA[tenho]);
  let energia = dif === 0 ? 15 : dif === 1 ? 8 : 3;
  // 5 · Resistência (coma o sapo): importante e adiada/temida sobe.
  let resistencia = Math.min(10, (t.adiamentos || 0) * 3);
  if (['medo', 'tamanho', 'clareza'].includes(t.trava)) resistencia += 5;
  resistencia = Math.min(15, importante ? resistencia : Math.round(resistencia / 3));
  if ((t.adiamentos || 0) >= 2) motivos.push(`adiada ${t.adiamentos}×`);
  if (t.top3) motivos.push('Vital 3');
  // Pesos ajustáveis em ⚙️ Configurações (padrão 25/25/20/15/15).
  const P = ctx.cfg || {};
  const peso = (v, max, w) => (w == null ? v : Math.round((v * w) / max));
  const camadas = {
    alinhamento: peso(alinhamento, 25, P.pesoAlinhamento),
    eisenhower: peso(QUADRANTES[quadrante].pontos, 25, P.pesoEisenhower),
    impacto: peso(impacto, 20, P.pesoImpacto),
    energia: peso(energia, 15, P.pesoEnergia),
    resistencia: peso(resistencia, 15, P.pesoResistencia),
  };
  const daSemana = t.semana_inicio === ctx.segunda;
  let camada = 4;
  if (prazo && prazo <= today) camada = 0;
  else if (daSemana && t.camada_semana === 'central') camada = 2;
  else if (daSemana && t.camada_semana === 'secundaria') camada = 4;
  else if ((daSemana && t.camada_semana === 'vital') || importante) camada = 3;
  if (camada === 2) motivos.unshift('🏆 tarefa central');
  const score = camadas.alinhamento + camadas.eisenhower + camadas.impacto + camadas.energia + camadas.resistencia + (t.top3 ? 5 : 0);
  return {
    _id: t.id,
    titulo: t.titulo,
    vital: !!t.vital,
    top3: !!t.top3,
    prazo,
    atrasada,
    horario: t.horario,
    minutos: t.tempo_esperado || null,
    energia: exige,
    trava: t.trava,
    adiamentos: t.adiamentos || 0,
    primeiroPasso: t.primeiro_passo,
    projeto: t.projeto,
    meta: t.meta,
    quadrante,
    quadranteInfo: QUADRANTES[quadrante],
    camada,
    camadaInfo: CAMADAS_SEMANA[camada],
    camadas,
    score,
    sapo: importante && resistencia >= 8,
    motivos,
  };
}

async function carregarDia(owner, dia) {
  return (
    (await qs(
      `SELECT dia::text AS dia, passos, intencao, sentir, vitais, estresse_manha, estresse_noite, ansiedade_manha, ansiedade_noite, motivacao, foco,
              energia, checkpoint, vitorias, aprendizado, amanha, nota_performance FROM aln_execucao_dia WHERE owner_email = $1 AND dia = $2`,
      [owner, dia]
    ))[0] || null
  );
}

async function upsertDia(owner, dia, campos) {
  const cols = Object.keys(campos);
  if (!cols.length) return;
  await q(
    `INSERT INTO aln_execucao_dia (owner_email, dia, ${cols.join(', ')}) VALUES ($1, $2, ${cols.map((_, i) => `$${i + 3}`).join(', ')})
     ON CONFLICT (owner_email, dia) DO UPDATE SET ${cols.map((c) => `${c} = EXCLUDED.${c}`).join(', ')}, updated_at = NOW()`,
    [owner, dia, ...cols.map((c) => campos[c])]
  );
}

async function marcarPassoAuto(owner, dia, chave) {
  await q(
    `INSERT INTO aln_execucao_dia (owner_email, dia, passos) VALUES ($1, $2, ARRAY[$3]::text[])
     ON CONFLICT (owner_email, dia) DO UPDATE SET passos = (SELECT ARRAY(SELECT DISTINCT unnest(aln_execucao_dia.passos || ARRAY[$3]::text[]))),
       updated_at = NOW()`,
    [owner, dia, chave]
  );
}

export const alinhamentoAcaoQueries = {
  // Sequência de check-ins matinais: dias seguidos até hoje (ou até ontem, se hoje ainda está pendente).
  'alinhamento:checkinStreak': async (req) => {
    const owner = await dono(req);
    const today = todayStr();
    const rows = await qs(
      `SELECT dia::text AS dia FROM aln_execucao_dia
        WHERE owner_email = $1 AND dia >= $2::date AND dia <= $3::date
          AND (estresse_manha IS NOT NULL OR ansiedade_manha IS NOT NULL OR energia IS NOT NULL OR motivacao IS NOT NULL
               OR COALESCE(BTRIM(intencao), '') <> '' OR COALESCE(BTRIM(sentir), '') <> '')`,
      [owner, addDaysStr(today, -364), today]
    );
    const feitos = new Set(rows.map((r) => r.dia));
    const feitoHoje = feitos.has(today);
    let atual = 0;
    for (let d = feitoHoje ? today : addDaysStr(today, -1); feitos.has(d); d = addDaysStr(d, -1)) atual++;
    let melhor = 0;
    let corrida = 0;
    for (let i = 364; i >= 0; i--) {
      if (feitos.has(addDaysStr(today, -i))) melhor = Math.max(melhor, ++corrida);
      else corrida = 0;
    }
    const pulosRows = await qs(
      `SELECT dia::text AS dia, motivo, vezes FROM aln_checkin_pulos
        WHERE owner_email = $1 AND dia >= $2::date AND dia <= $3::date ORDER BY dia DESC`,
      [owner, addDaysStr(today, -29), today]
    );
    const pulou = new Set(pulosRows.map((r) => r.dia));
    const ultimos7 = [];
    for (let i = 6; i >= 0; i--) {
      const dia = addDaysStr(today, -i);
      ultimos7.push({ dia, feito: feitos.has(dia), pulou: !feitos.has(dia) && pulou.has(dia) });
    }
    // Dias em que pulou e não fez depois: é o padrão que importa.
    const diasPulados30 = pulosRows.filter((r) => !feitos.has(r.dia)).length;
    return {
      atual,
      melhor: Math.max(melhor, atual),
      feitoHoje,
      total: feitos.size,
      ultimos7,
      pulos30: diasPulados30,
      pulosRecentes: pulosRows.slice(0, 5).map((r) => ({ dia: r.dia, motivo: r.motivo || '', vezes: Number(r.vezes) || 1 })),
    };
  },

  // Check-ins e pulos dos 7 dias a partir de `inicio` (revisão semanal).
  'alinhamento:checkinSemana': async (req, args) => {
    const owner = await dono(req);
    const inicio = /^\d{4}-\d{2}-\d{2}$/.test(String(args?.inicio || '')) ? String(args.inicio) : segundaDe(todayStr());
    const fim = addDaysStr(inicio, 6);
    const [feitosRows, pulosRows] = await Promise.all([
      qs(
        `SELECT dia::text AS dia FROM aln_execucao_dia
          WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date
            AND (estresse_manha IS NOT NULL OR ansiedade_manha IS NOT NULL OR energia IS NOT NULL OR motivacao IS NOT NULL
                 OR COALESCE(BTRIM(intencao), '') <> '' OR COALESCE(BTRIM(sentir), '') <> '')`,
        [owner, inicio, fim]
      ),
      qs(
        `SELECT dia::text AS dia, motivo, vezes FROM aln_checkin_pulos
          WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date`,
        [owner, inicio, fim]
      ),
    ]);
    const feitos = new Set(feitosRows.map((r) => r.dia));
    const pulos = new Map(pulosRows.map((r) => [r.dia, r]));
    const hoje = todayStr();
    const dias = [];
    for (let i = 0; i < 7; i++) {
      const dia = addDaysStr(inicio, i);
      const p = pulos.get(dia);
      dias.push({
        dia,
        futuro: dia > hoje,
        feito: feitos.has(dia),
        pulou: !!p,
        motivo: p?.motivo || '',
        vezes: p ? Number(p.vezes) || 1 : 0,
      });
    }
    return { inicio, dias, feitos: dias.filter((d) => d.feito).length, passados: dias.filter((d) => !d.futuro).length };
  },

  'alinhamento:zonaAcao': async (req, args) => {
    const owner = await dono(req);
    const today = todayStr();
    const periodo = periodoAtual(args?.periodo);
    const de7 = addDaysStr(today, -6);
    const [cal, exec, metas, projetos, tarefas, diaRow, dias7, feitas7, capRow, blocos7, fechHoje, diarioHoje, fatores, ciclo] = await Promise.all([
      alinhamentoZonaHubQueries['alinhamento:calendarioVital'](req, { dias: 7 }).catch(() => ({ dias: [] })),
      alinhamentoProjetoQueries['alinhamento:painelExecucao'](req, {}).catch(() => null),
      qs(
        `SELECT id, titulo, progresso, foco, prazo::text AS prazo, alvo::float8 AS alvo, atual::float8 AS atual, unidade FROM aln_goals
          WHERE owner_email = $1 AND atingida_em IS NULL ORDER BY foco DESC, prazo NULLS LAST, created_at DESC LIMIT 12`,
        [owner]
      ),
      qs(`SELECT id, titulo, icone, foco FROM aln_projects WHERE owner_email = $1 AND status IN ('planejado','em_andamento')`, [owner]),
      qs(
        `SELECT t.id, t.titulo, t.vital, t.top3, t.prioridade, t.data_prevista::text AS data_prevista, t.data_inicio::text AS data_inicio,
                t.data_fim::text AS data_fim, t.tempo_esperado, t.energia, t.trava, t.adiamentos, t.primeiro_passo, t.horario, t.project_id,
                t.goal_id, t.batalha_id, t.vision_id, t.identity_id, t.pillar_id, p.titulo AS projeto, g.titulo AS meta,
                t.camada_semana, t.semana_inicio::text AS semana_inicio
           FROM aln_tasks t LEFT JOIN aln_projects p ON p.id = t.project_id LEFT JOIN aln_goals g ON g.id = t.goal_id
          WHERE t.owner_email = $1 AND COALESCE(t.diaria, FALSE) = FALSE AND t.feita_em IS NULL AND COALESCE(t.status, '') <> 'cancelado'
            AND (t.top3 OR t.vital OR t.batalha_id IS NOT NULL OR p.foco OR g.foco
                 OR COALESCE(t.data_prevista, t.data_inicio, t.data_fim) <= $2::date
                 OR (t.semana_inicio = $3::date AND t.camada_semana IN ('central','vital')))
          ORDER BY t.top3 DESC, COALESCE(t.data_fim, t.data_prevista, t.data_inicio) NULLS LAST LIMIT 80`,
        [owner, addDaysStr(today, 1), segundaDe(today)]
      ),
      carregarDia(owner, today),
      qs(
        `SELECT dia::text AS dia, passos, vitais, estresse_manha, estresse_noite, ansiedade_manha, ansiedade_noite, motivacao, foco
           FROM aln_execucao_dia WHERE owner_email = $1 AND dia >= $2::date ORDER BY dia`,
        [owner, de7]
      ),
      qs(
        `SELECT id, vital, top3, feita_em::text AS feita_em, titulo FROM aln_tasks
          WHERE owner_email = $1 AND COALESCE(diaria, FALSE) = FALSE AND feita_em >= $2::date`,
        [owner, de7]
      ),
      qs('SELECT capacidade FROM aln_user_settings WHERE owner_email = $1', [owner]),
      qs(
        `SELECT id, task_id, titulo, dia::text AS dia, inicio, fim, minutos, protegido, interrupcoes FROM aln_blocos
          WHERE owner_email = $1 AND dia >= $2::date ORDER BY inicio`,
        [owner, de7]
      ),
      qs('SELECT funcionou, melhorar, insight, nota FROM aln_fechamentos WHERE owner_email = $1 AND dia = $2', [owner, today]),
      qs(
        `SELECT id, olhos, obstaculos, palavras, nota FROM aln_diario_performance WHERE owner_email = $1 AND dia = $2
          ORDER BY (titulo = 'Performance do dia') DESC, created_at DESC LIMIT 1`,
        [owner, today]
      ),
      qs(
        `SELECT id, nome, quadrante FROM aln_fatores_performance WHERE owner_email = $1 AND quadrante <> 'nao_controlo' ORDER BY ordem, nome`,
        [owner]
      ),
      qs(
        `SELECT id, titulo, inicio::text AS inicio, fim::text AS fim FROM aln_ciclos
          WHERE owner_email = $1 AND status = 'ativo' AND inicio <= $2::date AND fim >= $2::date ORDER BY inicio DESC LIMIT 1`,
        [owner, today]
      ),
    ]);

    // ── Priorização em camadas ──
    const cfg = await getConfig(owner);
    const ctx = {
      cfg,
      segunda: segundaDe(today),
      today,
      periodo,
      metasFoco: new Set(metas.filter((m) => m.foco).map((m) => m.id)),
      projetosFoco: new Set(projetos.filter((p) => p.foco).map((p) => p.id)),
    };
    // Ordem: camada (0 → 4); dentro da camada, os critérios de desempate (score).
    const ranking = tarefas.map((t) => priorizar(t, ctx)).sort((a, b) => a.camada - b.camada || b.score - a.score);
    const cap = capRow[0]?.capacidade || null;
    const capacidadeMin = cap ? ['manha', 'tarde', 'noite'].reduce((a, k) => a + (Number(cap[k]) || 0), 0) : null;
    const habitosMin = exec?.carga?.habitosMin || 0;
    let livre = capacidadeMin != null ? Math.max(0, capacidadeMin - habitosMin) : null;
    const sugestao = [];
    for (const r of ranking) {
      if (sugestao.length >= 3) break;
      if (r.camada === 4 || r.quadrante === 'q4') continue;
      if (livre != null && r.minutos && r.minutos > livre) continue;
      sugestao.push(r._id);
      if (livre != null && r.minutos) livre -= r.minutos;
    }
    const sapo = ranking.find((r) => r.sapo && sugestao.includes(r._id)) || ranking.find((r) => r.sapo) || null;
    const naoFazer = ranking.filter((r) => r.quadrante === 'q4').slice(0, 8).map((r) => r._id);

    // ── Vital 3 do dia ──
    const vital3 = ranking.filter((r) => r.top3);
    const vitaisHoje = new Set(diaRow?.vitais || []);
    const vencidasHoje = feitas7.filter((t) => t.feita_em === today && (t.top3 || vitaisHoje.has(t.id)));

    // ── 6 Passos Vitais (automáticos + manuais) ──
    const blocosHoje = blocos7.filter((b) => b.dia === today);
    const blocoAberto = blocosHoje.find((b) => !b.fim) || null;
    const habitos = ((cal?.dias?.[0] || {}).itens || []).filter((i) => i.tipo === 'habito');
    const feitos = new Set(diaRow?.passos || []);
    const escolhidas = vital3.length + vencidasHoje.length;
    if (escolhidas >= 3 || (escolhidas >= 1 && vitaisHoje.size)) feitos.add('vitais');
    if (vital3.length && vital3.every((v) => v.horario)) feitos.add('blocos');
    if (blocosHoje.some((b) => b.fim)) feitos.add('proteger');
    if (escolhidas && !vital3.length && habitos.every((h) => h.feito)) feitos.add('registrar');
    if (diarioHoje.length || diaRow?.nota_performance) feitos.add('refletir');
    if (fechHoje.length) feitos.add('vitorias');
    const passos = PASSOS.map((p) => ({ ...p, feito: feitos.has(p.chave) }));
    const proximo = passos.find((p) => !p.feito) || null;

    // ── Indicadores (7 dias) ──
    const vitaisPlanejadas = dias7.reduce((a, d) => a + (d.vitais?.length || 0), 0);
    const vitaisFeitas = dias7.reduce((a, d) => a + (d.vitais || []).filter((id) => feitas7.some((t) => t.id === id)).length, 0);
    const batalhas7 = feitas7.filter((t) => t.vital || t.top3).length;
    const diasCompletos = dias7.filter((d) => (d.passos?.length || 0) >= 5).length;
    const diasComExecucao = new Set(feitas7.map((t) => t.feita_em)).size;
    const notas = (k) => dias7.map((d) => d[k]).filter((v) => v != null);
    const estresseManha = media(notas('estresse_manha'));
    const estresseNoite = media(notas('estresse_noite'));
    const ansiedadeManha = media(notas('ansiedade_manha'));
    const ansiedadeNoite = media(notas('ansiedade_noite'));
    // Sequência: dias seguidos (até hoje) com 4+ passos.
    const ok = (d) => (dias7.find((x) => x.dia === d)?.passos?.length || 0) >= 4;
    let sequencia = ok(today) ? 1 : 0;
    for (let i = 1; i < 7 && ok(addDaysStr(today, -i)); i++) sequencia += 1;
    const encerrados = blocos7.filter((b) => b.fim);
    const protegidos = encerrados.filter((b) => b.protegido === 'sim').length + encerrados.filter((b) => b.protegido === 'parcial').length * 0.5;
    const blocosPct = encerrados.length ? Math.round((protegidos / encerrados.length) * 100) : null;
    const interrup = encerrados.length ? media(encerrados.map((b) => b.interrupcoes || 0)) : null;
    const minutosFoco = encerrados.reduce((a, b) => a + (b.minutos || 0), 0);
    const vitalPct = pct(vitaisFeitas, vitaisPlanejadas);
    const focoTaxa = vitalPct == null ? blocosPct : blocosPct == null ? vitalPct : Math.round((vitalPct + blocosPct) / 2);
    const indicadores = [
      { chave: 'foco', emoji: '🎯', titulo: 'Foco', valor: focoTaxa, unidade: '%', detalhe: `Vital 3 ${vitaisFeitas}/${vitaisPlanejadas} · blocos protegidos ${blocosPct ?? '—'}%${media(notas('foco')) != null ? ` · nota ${media(notas('foco'))}/5` : ''}` },
      { chave: 'blocos', emoji: '🛡', titulo: 'Blocos protegidos', valor: blocosPct, unidade: '%', detalhe: `${encerrados.length} bloco(s) · ${Math.round(minutosFoco / 60 * 10) / 10}h de foco${interrup != null ? ` · ${interrup} interrupção(ões)/bloco` : ''}` },
      { chave: 'motivacao', emoji: '🔥', titulo: 'Motivação', valor: media(notas('motivacao')) != null ? Math.round((media(notas('motivacao')) / 5) * 100) : null, unidade: '%', detalhe: `sequência de ${sequencia} dia(s) executando os passos` },
      { chave: 'consistencia', emoji: '📆', titulo: 'Consistência', valor: Math.round((diasCompletos / 7) * 100), unidade: '%', detalhe: `${diasCompletos}/7 dias com 5+ passos · ${diasComExecucao}/7 dias com entrega` },
      { chave: 'performance', emoji: '🏆', titulo: 'Performance', valor: Math.min(100, Math.round((batalhas7 / cfg.metaBatalhasSemana) * 100)), unidade: '%', detalhe: `${batalhas7} batalha(s) vital(is) vencida(s) em 7 dias (alvo ${cfg.metaBatalhasSemana})` },
      { chave: 'estresse', emoji: '🌡', titulo: 'Estresse', valor: estresseNoite ?? estresseManha, unidade: '/5', menorMelhor: true,
        detalhe: estresseManha != null && estresseNoite != null ? `manhã ${estresseManha} → noite ${estresseNoite}` : 'registre de manhã e à noite' },
      { chave: 'ansiedade', emoji: '🫁', titulo: 'Ansiedade', valor: ansiedadeNoite ?? ansiedadeManha, unidade: '/5', menorMelhor: true,
        detalhe: ansiedadeManha != null && ansiedadeNoite != null ? `manhã ${ansiedadeManha} → noite ${ansiedadeNoite}` : 'registre de manhã e à noite' },
    ];

    const mensagens = [];
    if (exec?.carga?.acima) mensagens.push(`⚠️ ${exec.carga.mensagem}`);
    if (vital3.length > 3) mensagens.push('Mais de 3 batalhas abertas no Vital 3: foco é dizer não.');
    if (!vital3.length && !vencidasHoje.length) mensagens.push('🎯 Escolha o seu Vital 3: as camadas já sugerem as 3 batalhas do dia.');
    if (blocoAberto) mensagens.push(`🛡 Bloco em andamento: "${blocoAberto.titulo}". Proteja: sem notificações até encerrar.`);
    if (sapo && !vencidasHoje.length) mensagens.push(`🐸 Coma o sapo: comece por "${sapo.titulo}"${sapo.primeiroPasso ? ` → ${sapo.primeiroPasso}` : ''}.`);
    if (estresseManha != null && estresseManha >= 4) mensagens.push('🫁 Estresse alto na semana: reduza o dia ao Vital 3 e faça pausas de respiração entre blocos.');

    const hojeCal = cal?.dias?.[0] || { itens: [] };
    // ── Planejamento semanal: tarefa central fixada + blocos de hoje ──
    const segunda = segundaDe(today);
    const [semRow, blocosSemHoje] = await Promise.all([
      qs(
        `SELECT s.tarefa_central_id, s.resultado, s.planejado_em, t.titulo, t.feita_em::text AS feita_em FROM aln_semanas s
           LEFT JOIN aln_tasks t ON t.id = s.tarefa_central_id WHERE s.owner_email = $1 AND s.inicio = $2`,
        [owner, segunda]
      ),
      qs(
        `SELECT id, horario, minutos, camada, feito FROM aln_blocos_semana WHERE owner_email = $1 AND dia = $2 ORDER BY horario NULLS LAST`,
        [owner, today]
      ),
    ]);
    const sr = semRow[0];
    const semana = {
      inicio: segunda,
      planejada: !!sr?.planejado_em,
      central: sr?.tarefa_central_id
        ? { _id: sr.tarefa_central_id, titulo: sr.titulo, resultado: sr.resultado, feita: !!sr.feita_em, blocosHoje: blocosSemHoje.filter((b) => b.camada === 'central').map(toConvex) }
        : null,
      livresHoje: blocosSemHoje.filter((b) => b.camada === 'livre').map(toConvex),
    };
    if (!semana.planejada && !semana.central) mensagens.push('🎯 Semana sem planejamento: defina a Tarefa Central e agende os não negociáveis primeiro.');
    // ── Cada dia conta para os macrociclos: semana atual do ciclo de 12 semanas ──
    let macro = null;
    if (ciclo[0]) {
      const c = ciclo[0];
      const semana = Math.min(12, Math.floor((Date.parse(today) - Date.parse(c.inicio)) / 86400000 / 7) + 1);
      const ini = addDaysStr(c.inicio, (semana - 1) * 7);
      const fim = addDaysStr(ini, 6);
      const plan = await qs(
        `SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE feita_em IS NOT NULL)::int AS feitas FROM aln_tasks
          WHERE owner_email = $1 AND COALESCE(diaria, FALSE) = FALSE AND COALESCE(status, '') <> 'cancelado'
            AND COALESCE(data_prevista, data_inicio) BETWEEN $2::date AND $3::date`,
        [owner, ini, fim]
      );
      const p = plan[0] || { total: 0, feitas: 0 };
      macro = { cicloId: c.id, titulo: c.titulo, semana, execucaoSemana: pct(p.feitas, p.total), planejadas: p.total, feitas: p.feitas };
    }
    return {
      hoje: today,
      periodo,
      execucao: {
        passos,
        proximo,
        concluidos: passos.filter((p) => p.feito).length,
        dia: diaRow ? toConvex(diaRow) : null,
        blocosHoje: blocosHoje.map(toConvex),
        blocoAberto: blocoAberto ? toConvex(blocoAberto) : null,
        fechamento: fechHoje[0] ? toConvex(fechHoje[0]) : null,
        diario: diarioHoje[0] ? toConvex(diarioHoje[0]) : null,
        fatores: fatores.map(toConvex),
      },
      macro,
      priorizacao: {
        camadas: CAMADAS.map((c) => ({ ...c, max: cfg[`peso${c.chave[0].toUpperCase()}${c.chave.slice(1)}`] ?? c.max })),
        camadasSemana: CAMADAS_SEMANA,
        quadrantes: QUADRANTES,
        ranking: ranking.slice(0, 30),
        sugestao,
        sapo: sapo?._id || null,
        naoFazer,
        capacidadeMin,
        habitosMin,
        livreMin: livre,
      },
      vital3,
      semana,
      vencidasHoje: vencidasHoje.map((t) => ({ _id: t.id, titulo: t.titulo })),
      calendario: cal?.dias || [],
      habitosHoje: (hojeCal.itens || []).filter((i) => i.tipo === 'habito'),
      planos: exec
        ? {
            foco: (exec.projetosFoco || []).map((p) => ({
              _id: p._id,
              titulo: p.titulo,
              icone: p.icone,
              progresso: p.stats?.progresso ?? 0,
              proximaAcao: p.stats?.proximaAcao || null,
              batalhas: (p.batalhas || []).slice(0, 3).map((b) => ({ _id: b._id, titulo: b.titulo, progresso: b.progresso ?? null })),
            })),
            ativos: (exec.ativos || []).filter((p) => !p.foco).slice(0, 8),
            alertas: exec.alertas || [],
            carga: exec.carga || null,
          }
        : { foco: [], ativos: [], alertas: [], carga: null },
      metas: metas.map((m) => ({ ...toConvex(m), diasRestantes: m.prazo ? Math.round((Date.parse(m.prazo) - Date.parse(today)) / 86400000) : null })),
      indicadores,
      mensagens,
    };
  },
};

export const alinhamentoAcaoMutations = {
  // Registra que o usuário dispensou o bloqueio do check-in matinal hoje (com o motivo dado).
  'alinhamento:registrarPuloCheckin': async (req, args) => {
    const owner = await dono(req);
    const motivo = texto(args?.motivo);
    if (!motivo || motivo.length < 10) throw httpError('Informe o motivo (mín. 10 caracteres).', 400);
    await q(
      `INSERT INTO aln_checkin_pulos (owner_email, dia, motivo) VALUES ($1, $2, $3)
       ON CONFLICT (owner_email, dia) DO UPDATE SET motivo = EXCLUDED.motivo, vezes = aln_checkin_pulos.vezes + 1, updated_at = NOW()`,
      [owner, todayStr(), motivo]
    );
    return { ok: true };
  },

  // Define o Vital 3 do dia (máx. 3): marca top3 nas escolhidas, desmarca as outras abertas e registra no dia.
  'alinhamento:definirVital3': async (req, args) => {
    const owner = await dono(req);
    const ids = [...new Set((Array.isArray(args?.ids) ? args.ids : []).map(String))].filter((x) => /^[0-9a-f-]{36}$/i.test(x)).slice(0, 3);
    await q(`UPDATE aln_tasks SET top3 = FALSE WHERE owner_email = $1 AND top3 AND feita_em IS NULL AND NOT (id = ANY($2::uuid[]))`, [owner, ids]);
    if (ids.length) {
      await q(
        `UPDATE aln_tasks SET top3 = TRUE, data_prevista = CASE WHEN data_prevista IS NULL OR data_prevista > $3::date THEN $3::date ELSE data_prevista END
          WHERE owner_email = $1 AND id = ANY($2::uuid[])`,
        [owner, ids, todayStr()]
      );
    }
    await upsertDia(owner, todayStr(), { vitais: ids });
    if (ids.length) await marcarPassoAuto(owner, todayStr(), 'vitais');
    return { success: true, total: ids.length };
  },

  // Time-blocking: horário (HH:MM) para a batalha hoje.
  'alinhamento:blocarHorario': async (req, args) => {
    const owner = await dono(req);
    const h = args?.horario ? String(args.horario) : null;
    if (h && !HORA.test(h)) throw httpError('Horário inválido (use HH:MM).');
    await q(
      `UPDATE aln_tasks SET horario = $1, data_prevista = COALESCE(LEAST(data_prevista, $2::date), $2::date) WHERE id = $3 AND owner_email = $4`,
      [h, todayStr(), args.id, owner]
    );
    // Passo 2 (blocos de tempo) conclui quando toda batalha do Vital 3 aberta já tem horário.
    if (h) {
      const sem = await q(
        `SELECT 1 FROM aln_tasks WHERE owner_email = $1 AND top3 AND feita_em IS NULL AND NOT diaria AND horario IS NULL LIMIT 1`,
        [owner]
      );
      if (!sem.length) await marcarPassoAuto(owner, todayStr(), 'blocos');
    }
    return { success: true };
  },

  // Renegociar: adia para amanhã (conta adiamento) e tira do Vital 3.
  'alinhamento:adiarBatalha': async (req, args) => {
    const owner = await dono(req);
    const r = await q(
      `UPDATE aln_tasks SET data_prevista = $1::date, top3 = FALSE, adiamentos = COALESCE(adiamentos, 0) + 1, horario = NULL
        WHERE id = $2 AND owner_email = $3 RETURNING adiamentos`,
      [addDaysStr(todayStr(), 1), args?.id, owner]
    );
    if (!r[0]) throw httpError('Tarefa não encontrada.', 404);
    return { adiamentos: r[0].adiamentos };
  },

  'alinhamento:marcarPasso': async (req, args) => {
    const owner = await dono(req);
    if (!CHAVES_PASSO.includes(args?.passo)) throw httpError('Passo inválido.');
    const today = todayStr();
    if (args.feito === false) {
      await q(`UPDATE aln_execucao_dia SET passos = array_remove(passos, $3), updated_at = NOW() WHERE owner_email = $1 AND dia = $2`, [owner, today, args.passo]);
    } else {
      await marcarPassoAuto(owner, today, args.passo);
    }
    return { success: true };
  },

  // Registro do dia: intenção, notas de estado (1–5), checkpoint e fechamento.
  'alinhamento:salvarExecucaoDia': async (req, args) => {
    const owner = await dono(req);
    const today = todayStr();
    const campos = {};
    const txt = { intencao: 'intencao', sentir: 'sentir', checkpoint: 'checkpoint', vitorias: 'vitorias', aprendizado: 'aprendizado', amanha: 'amanha' };
    for (const [k, col] of Object.entries(txt)) if (args?.[k] !== undefined) campos[col] = texto(args[k]);
    const nums = {
      estresseManha: 'estresse_manha', estresseNoite: 'estresse_noite', ansiedadeManha: 'ansiedade_manha', ansiedadeNoite: 'ansiedade_noite',
      motivacao: 'motivacao', foco: 'foco', energia: 'energia',
    };
    for (const [k, col] of Object.entries(nums)) if (args?.[k] !== undefined) campos[col] = nota(args[k]);
    await upsertDia(owner, today, campos);
    return { success: true };
  },

  // Passo 3 · Proteja os blocos: inicia um bloco de foco (fecha qualquer outro aberto).
  'alinhamento:iniciarBloco': async (req, args) => {
    const owner = await dono(req);
    const today = todayStr();
    await q(
      `UPDATE aln_blocos SET fim = NOW(), minutos = GREATEST(1, ROUND(EXTRACT(EPOCH FROM (NOW() - inicio)) / 60)) WHERE owner_email = $1 AND fim IS NULL`,
      [owner]
    );
    let titulo = texto(args?.titulo);
    let taskId = null;
    if (args?.taskId) {
      const t = (await q('SELECT id, titulo FROM aln_tasks WHERE id = $1 AND owner_email = $2', [args.taskId, owner]))[0];
      if (t) {
        taskId = t.id;
        titulo = titulo || t.titulo;
      }
    }
    const r = await q('INSERT INTO aln_blocos (owner_email, task_id, titulo, dia) VALUES ($1, $2, $3, $4) RETURNING id', [
      owner,
      taskId,
      (titulo || 'Bloco de foco').slice(0, 255),
      today,
    ]);
    return { id: r[0].id };
  },

  // Encerra o bloco com a autoavaliação: protegido (sim/parcial/nao) e interrupções.
  'alinhamento:encerrarBloco': async (req, args) => {
    const owner = await dono(req);
    const prot = ['sim', 'parcial', 'nao'].includes(args?.protegido) ? args.protegido : null;
    const r = await q(
      `UPDATE aln_blocos SET fim = COALESCE(fim, NOW()), minutos = GREATEST(1, ROUND(EXTRACT(EPOCH FROM (COALESCE(fim, NOW()) - inicio)) / 60)),
         protegido = $1, interrupcoes = $2, nota = $3 WHERE id = $4 AND owner_email = $5 RETURNING minutos`,
      [prot, args.interrupcoes == null ? null : Math.max(0, Math.min(50, Number(args.interrupcoes) || 0)), texto(args.nota), args.id, owner]
    );
    if (!r[0]) throw httpError('Bloco não encontrado.', 404);
    await marcarPassoAuto(owner, todayStr(), 'proteger');
    return { minutos: r[0].minutos };
  },

  // Passo 4 · Registro de tarefa que entrou fora do plano (já feita hoje).
  'alinhamento:registrarImprevisto': async (req, args) => {
    const owner = await dono(req);
    const titulo = texto(args?.titulo);
    if (!titulo) throw httpError('Descreva o que entrou fora do plano.');
    const min = Number(args.minutos) > 0 ? Math.min(600, Math.round(Number(args.minutos))) : null;
    await q(
      `INSERT INTO aln_tasks (owner_email, titulo, vital, diaria, status, feita_em, data_prevista, tempo_esperado, minutos, fora_plano, tipo_tarefa)
       VALUES ($1, $2, FALSE, FALSE, 'feito', $3, $3, $4, COALESCE($4, 0), TRUE, 'tarefa')`,
      [owner, titulo.slice(0, 255), todayStr(), min]
    );
    return { success: true };
  },

  // Passo 5 · Reflita: nota de performance + Diário de Performance (palavras por fator controlável).
  'alinhamento:refletirDia': async (req, args) => {
    const owner = await dono(req);
    const today = todayStr();
    const np = args?.notaPerformance == null ? null : Math.max(1, Math.min(10, Math.round(Number(args.notaPerformance))));
    await upsertDia(owner, today, {
      nota_performance: np,
      foco: nota(args.foco),
      estresse_noite: nota(args.estresseNoite),
      ansiedade_noite: nota(args.ansiedadeNoite),
    });
    const min = (await q('SELECT COALESCE(SUM(minutos), 0)::int AS m FROM aln_blocos WHERE owner_email = $1 AND dia = $2 AND fim IS NOT NULL', [owner, today]))[0].m;
    const existente = (await q(`SELECT id FROM aln_diario_performance WHERE owner_email = $1 AND dia = $2 AND titulo = 'Performance do dia' LIMIT 1`, [owner, today]))[0];
    const temTexto = [args.olhos, args.obstaculos, args.notaTexto].some((v) => texto(v)) || Object.values(args.palavras || {}).some((v) => texto(v));
    if (temTexto || min) {
      await alinhamentoPlanosMutations['alinhamento:salvarDiario'](req, {
        id: existente?.id,
        dia: today,
        titulo: 'Performance do dia',
        horas: min ? Math.round((min / 60) * 100) / 100 : null,
        olhos: args.olhos,
        obstaculos: args.obstaculos,
        palavras: args.palavras || {},
        nota: [np ? `Nota ${np}/10` : null, texto(args.notaTexto)].filter(Boolean).join(' · ') || null,
      });
    }
    await marcarPassoAuto(owner, today, 'refletir');
    return { success: true };
  },
};
