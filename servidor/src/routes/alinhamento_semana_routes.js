// ============================================================
// alinhamento_semana_routes.js — Triforce: Planejamento Semanal com Camadas de Priorização 🎯
//   Ajuste o foco usando prioridade singular por camadas (de dentro para fora):
//     0 🚨 Urgentes: resolva primeiro para focar com tranquilidade
//     1 💎 Não negociáveis (hábitos valiosos): agende primeiro, de segunda a sexta
//     2 🏆 Tarefa Central da semana: UM resultado principal, com blocos na agenda
//     3 ✅ Tarefas Vitais: importantes, gerenciadas por semana (até 5)
//     4 ⏳ Blocos livres para as tarefas secundárias
// ============================================================
import { getConfig } from './alinhamento_config_routes.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, todayStr, optionalDate } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';
import { projetosFocoSemana } from './alinhamento_trimestre_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);
const texto = (v, max = 5000) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
};
const UUID = /^[0-9a-f-]{36}$/i;
const HORA = /^([01]\d|2[0-3]):[0-5]\d$/;
const pct = (a, b) => (b ? Math.round((a / b) * 100) : null);
const MAX_VITAIS = 5;

export const CAMADAS_SEMANA = [
  { n: 0, chave: 'urgente', emoji: '🚨', titulo: 'Tarefas Urgentes', regra: 'Resolva primeiro para focar na tarefa central com tranquilidade.', cor: '#E11D48' },
  { n: 1, chave: 'nao_negociavel', emoji: '💎', titulo: 'Não Negociáveis', regra: 'Hábitos valiosos: agende primeiro, de segunda a sexta.', cor: '#EA580C' },
  { n: 2, chave: 'central', emoji: '🏆', titulo: 'Tarefa Central', regra: 'O principal resultado que você quer entregar na semana.', cor: '#1F7A68' },
  { n: 3, chave: 'vital', emoji: '✅', titulo: 'Tarefas Vitais', regra: 'Importantes, gerenciadas semanalmente (até 5).', cor: '#14B8A6' },
  { n: 4, chave: 'secundaria', emoji: '⏳', titulo: 'Tarefas Secundárias', regra: 'Só nos blocos livres reservados para elas.', cor: '#EAB308' },
];

const schemaReady = (async () => {
  try {
    for (let i = 0; i < 30; i++) {
      const t = await alinhamentoPool.query("SELECT to_regclass('aln_tasks') AS t");
      if (t.rows[0].t) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    await alinhamentoPool.query(`
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS nao_negociavel BOOLEAN NOT NULL DEFAULT FALSE;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS camada_semana VARCHAR(12);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS semana_inicio DATE;
      CREATE TABLE IF NOT EXISTS aln_semanas (
        owner_email VARCHAR(255) NOT NULL,
        inicio DATE NOT NULL,
        tarefa_central_id UUID REFERENCES aln_tasks(id) ON DELETE SET NULL,
        resultado TEXT,
        planejado_em TIMESTAMPTZ,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (owner_email, inicio)
      );
      CREATE TABLE IF NOT EXISTS aln_blocos_semana (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        semana_inicio DATE NOT NULL,
        dia DATE NOT NULL,
        horario VARCHAR(5),
        minutos INTEGER NOT NULL DEFAULT 60,
        camada VARCHAR(12) NOT NULL,
        task_id UUID REFERENCES aln_tasks(id) ON DELETE CASCADE,
        feito BOOLEAN NOT NULL DEFAULT FALSE,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_blocos_semana ON aln_blocos_semana(owner_email, semana_inicio, dia);
    `);
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar Planejamento Semanal:', err.message);
  }
})();

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

// Segunda-feira da semana de uma data (YYYY-MM-DD).
export function segundaDe(dia) {
  const d = new Date(`${dia}T12:00:00Z`);
  const dow = (d.getUTCDay() + 6) % 7; // 0 = segunda
  return addDaysStr(dia, -dow);
}

function inicioSemana(arg) {
  const hoje = todayStr();
  if (arg === 'proxima') return addDaysStr(segundaDe(hoje), 7);
  if (arg && /^\d{4}-\d{2}-\d{2}$/.test(String(arg))) return segundaDe(String(arg));
  return segundaDe(hoje);
}

const diaIdx = (dia, inicio) => Math.round((Date.parse(dia) - Date.parse(inicio)) / 86400000);
const fixosDe = (h) => new Set(String(h.dias_fixos || '').split(',').filter((x) => x !== '').map(Number));

const TASK_COLS = `t.id, t.titulo, t.vital, t.top3, t.prioridade, t.data_prevista::text AS data_prevista, t.data_inicio::text AS data_inicio,
  t.data_fim::text AS data_fim, t.tempo_esperado, t.horario, t.feita_em::text AS feita_em, t.status, t.camada_semana,
  t.semana_inicio::text AS semana_inicio, t.project_id, t.goal_id, t.batalha_id, t.adiamentos, p.titulo AS projeto, g.titulo AS meta`;
const TASK_FROM = `aln_tasks t LEFT JOIN aln_projects p ON p.id = t.project_id LEFT JOIN aln_goals g ON g.id = t.goal_id`;

function tarefaOut(t) {
  return {
    _id: t.id,
    titulo: t.titulo,
    vital: !!t.vital,
    prazo: t.data_fim || t.data_prevista || t.data_inicio || null,
    dataPrevista: t.data_prevista,
    horario: t.horario,
    minutos: t.tempo_esperado || null,
    feita: !!t.feita_em,
    camada: t.camada_semana,
    contexto: [t.projeto, t.meta].filter(Boolean).join(' · ') || null,
    adiamentos: t.adiamentos || 0,
  };
}

// Visão completa da semana (usada pela tela e pela Zona de Ação).
export async function montarSemana(owner, inicio) {
  const { maxVitaisSemana: MAX_VITAIS } = await getConfig(owner);
  const today = todayStr();
  const fim = addDaysStr(inicio, 6);
  const dias = Array.from({ length: 7 }, (_, i) => addDaysStr(inicio, i));
  const [semanaRow, urgentes, habitos, checkins, daSemana, candidatas, blocos, metasFoco] = await Promise.all([
    qs('SELECT tarefa_central_id, resultado, planejado_em FROM aln_semanas WHERE owner_email = $1 AND inicio = $2', [owner, inicio]),
    qs(
      `SELECT ${TASK_COLS} FROM ${TASK_FROM}
        WHERE t.owner_email = $1 AND COALESCE(t.diaria, FALSE) = FALSE AND t.feita_em IS NULL AND COALESCE(t.status, '') <> 'cancelado'
          AND COALESCE(t.data_fim, t.data_prevista, t.data_inicio) <= $2::date
        ORDER BY COALESCE(t.data_fim, t.data_prevista, t.data_inicio) LIMIT 40`,
      [owner, addDaysStr(today, 1)]
    ),
    qs(
      `SELECT id, titulo, nao_negociavel, dias_fixos, horario, minutos, frequencia_semanal FROM aln_tasks
        WHERE owner_email = $1 AND diaria AND COALESCE(ativo, TRUE) ORDER BY nao_negociavel DESC, horario NULLS LAST, titulo`,
      [owner]
    ),
    qs(`SELECT task_id, dia::text AS dia FROM aln_task_checkins WHERE owner_email = $1 AND dia BETWEEN $2::date AND $3::date`, [owner, inicio, fim]),
    qs(
      `SELECT ${TASK_COLS} FROM ${TASK_FROM}
        WHERE t.owner_email = $1 AND t.semana_inicio = $2::date AND t.camada_semana IS NOT NULL AND COALESCE(t.status, '') <> 'cancelado'`,
      [owner, inicio]
    ),
    qs(
      `SELECT ${TASK_COLS} FROM ${TASK_FROM}
        WHERE t.owner_email = $1 AND COALESCE(t.diaria, FALSE) = FALSE AND t.feita_em IS NULL AND COALESCE(t.status, '') <> 'cancelado'
          AND (t.semana_inicio IS DISTINCT FROM $2::date OR t.camada_semana IS NULL)
          AND (t.vital OR t.top3 OR t.batalha_id IS NOT NULL OR p.foco OR g.foco OR t.prioridade = 'alta')
        ORDER BY g.foco DESC NULLS LAST, p.foco DESC NULLS LAST, t.vital DESC, COALESCE(t.data_fim, t.data_prevista) NULLS LAST LIMIT 40`,
      [owner, inicio]
    ),
    qs(
      `SELECT b.id, b.dia::text AS dia, b.horario, b.minutos, b.camada, b.task_id, b.feito, t.titulo FROM aln_blocos_semana b
         LEFT JOIN aln_tasks t ON t.id = b.task_id WHERE b.owner_email = $1 AND b.semana_inicio = $2 ORDER BY b.dia, b.horario NULLS LAST`,
      [owner, inicio]
    ),
    qs(`SELECT id, titulo FROM aln_goals WHERE owner_email = $1 AND foco AND atingida_em IS NULL`, [owner]),
  ]);
  const sem = semanaRow[0] || null;
  // Projetos com foco planejado nesta semana no Planejamento Trimestral: puxam a Tarefa Central e os blocos.
  const trimestre = await projetosFocoSemana(owner, inicio < today ? today : inicio).catch(() => ({ projetos: [], semana: null }));
  const focoIds = new Set(trimestre.projetos.map((p) => p._id));
  candidatas.sort((a, b) => (focoIds.has(b.project_id) ? 1 : 0) - (focoIds.has(a.project_id) ? 1 : 0));
  // Refinamentos aceitos no Ciclo de Resultados voltam para o planejamento (etapa 4 → 1).
  const refinamentos = await qs(
    `SELECT id, texto, tipo, origem FROM aln_refinamentos WHERE owner_email = $1 AND status = 'aceito' ORDER BY updated_at DESC LIMIT 12`,
    [owner]
  );
  const central = daSemana.find((t) => t.camada_semana === 'central') || null;
  const vitais = daSemana.filter((t) => t.camada_semana === 'vital');
  const secundarias = daSemana.filter((t) => t.camada_semana === 'secundaria');
  const feitosCk = new Set(checkins.map((c) => `${c.task_id}:${c.dia}`));

  // Camada 1: não negociáveis com execução da semana (seg–sex por padrão).
  const naoNeg = habitos.filter((h) => h.nao_negociavel);
  const nn = naoNeg.map((h) => {
    const fixos = fixosDe(h);
    const esperados = dias.filter((_, i) => (fixos.size ? fixos.has(i) : i < 5));
    const ate = esperados.filter((d) => d <= today);
    return {
      _id: h.id,
      titulo: h.titulo,
      horario: h.horario,
      minutos: h.minutos || null,
      diasFixos: h.dias_fixos,
      esperados: esperados.length,
      feitos: esperados.filter((d) => feitosCk.has(`${h.id}:${d}`)).length,
      ateHoje: ate.length,
      feitosAteHoje: ate.filter((d) => feitosCk.has(`${h.id}:${d}`)).length,
      dias: esperados,
    };
  });

  const blocosCentral = blocos.filter((b) => b.camada === 'central');
  const blocosLivres = blocos.filter((b) => b.camada === 'livre');

  // Grade seg–dom com as camadas.
  const grade = dias.map((dia, i) => {
    const itens = [];
    for (const u of urgentes) {
      const p = u.data_fim || u.data_prevista || u.data_inicio;
      if ((p < today ? today : p) === dia) itens.push({ camada: 'urgente', id: u.id, titulo: u.titulo, horario: u.horario, feito: false });
    }
    for (const h of nn) if (h.dias.includes(dia)) itens.push({ camada: 'nao_negociavel', id: h._id, titulo: h.titulo, horario: h.horario, minutos: h.minutos, feito: feitosCk.has(`${h._id}:${dia}`) });
    for (const b of blocosCentral) if (b.dia === dia) itens.push({ camada: 'central', id: b.id, blocoId: b.id, titulo: central?.titulo || b.titulo || 'Tarefa Central', horario: b.horario, minutos: b.minutos, feito: b.feito });
    for (const v of vitais) if (v.data_prevista === dia) itens.push({ camada: 'vital', id: v.id, titulo: v.titulo, horario: v.horario, minutos: v.tempo_esperado, feito: !!v.feita_em });
    for (const b of blocosLivres) if (b.dia === dia) itens.push({ camada: 'livre', id: b.id, blocoId: b.id, titulo: 'Bloco livre · secundárias', horario: b.horario, minutos: b.minutos, feito: b.feito });
    const ordem = { urgente: 0, nao_negociavel: 1, central: 2, vital: 3, livre: 4 };
    itens.sort((a, b) => (a.horario || '99').localeCompare(b.horario || '99') || ordem[a.camada] - ordem[b.camada]);
    return { dia, hoje: dia === today, itens };
  });

  // Indicadores da semana.
  const nnEsperados = nn.reduce((a, h) => a + h.ateHoje, 0);
  const nnFeitos = nn.reduce((a, h) => a + h.feitosAteHoje, 0);
  const livresMin = blocosLivres.reduce((a, b) => a + (b.minutos || 0), 0);
  const secMin = secundarias.filter((t) => t.feita_em).reduce((a, t) => a + (t.tempo_esperado || 0), 0);
  const urgentesSemana = (
    await qs(
      `SELECT COUNT(*)::int AS n FROM aln_tasks WHERE owner_email = $1 AND COALESCE(diaria, FALSE) = FALSE
         AND feita_em BETWEEN $2::date AND $3::date AND feita_em >= COALESCE(data_fim, data_prevista, data_inicio)`,
      [owner, inicio, fim]
    )
  )[0]?.n || 0;
  const indicadores = {
    naoNegociaveis: { feitos: nnFeitos, esperados: nnEsperados, pct: pct(nnFeitos, nnEsperados) },
    central: { blocos: blocosCentral.length, feitos: blocosCentral.filter((b) => b.feito).length, entregue: !!central?.feita_em },
    vitais: { total: vitais.length, feitas: vitais.filter((t) => t.feita_em).length },
    secundarias: { minutos: secMin, livresMin, dentroDosLivres: livresMin ? secMin <= livresMin : secMin === 0 },
    urgentes: { abertas: urgentes.length, resolvidasNoLimite: urgentesSemana },
  };

  // Passos do assistente (na ordem das camadas).
  const passos = [
    { n: 0, chave: 'urgente', ok: urgentes.length === 0, resumo: urgentes.length ? `${urgentes.length} urgente(s) em aberto` : 'Nada urgente pendente' },
    { n: 1, chave: 'nao_negociavel', ok: nn.length > 0 && nn.every((h) => h.horario), resumo: `${nn.length} não negociável(is)${nn.some((h) => !h.horario) ? ' · falta horário' : ''}` },
    { n: 2, chave: 'central', ok: !!central && blocosCentral.length > 0, resumo: central ? `${central.titulo} · ${blocosCentral.length} bloco(s)` : 'Escolha UMA tarefa central' },
    { n: 3, chave: 'vital', ok: vitais.length > 0 && vitais.every((v) => v.data_prevista), resumo: `${vitais.length}/${MAX_VITAIS} vitais` },
    { n: 4, chave: 'secundaria', ok: blocosLivres.length > 0, resumo: `${blocosLivres.length} bloco(s) livre(s) · ${secundarias.length} secundária(s)` },
  ];

  return {
    inicio,
    fim,
    hoje: today,
    dias,
    camadas: CAMADAS_SEMANA,
    planejadoEm: sem?.planejado_em || null,
    passos,
    urgentes: urgentes.map(tarefaOut),
    naoNegociaveis: nn,
    habitos: habitos.filter((h) => !h.nao_negociavel).map((h) => ({ _id: h.id, titulo: h.titulo, horario: h.horario, diasFixos: h.dias_fixos })),
    central: central ? { ...tarefaOut(central), resultado: sem?.resultado || null, blocos: blocosCentral.map(toConvex) } : null,
    vitais: vitais.map(tarefaOut),
    secundarias: secundarias.map(tarefaOut),
    blocosLivres: blocosLivres.map(toConvex),
    candidatas: candidatas.map(tarefaOut),
    metasFoco: metasFoco.map(toConvex),
    refinamentos: refinamentos.map(toConvex),
    trimestre: { semana: trimestre.semana, cicloId: trimestre.ciclo?.id || null, projetosFoco: trimestre.projetos },
    grade,
    indicadores,
  };
}

export const alinhamentoSemanaQueries = {
  // { inicio?: 'YYYY-MM-DD' | 'proxima' }
  'alinhamento:planejamentoSemanal': async (req, args) => {
    const owner = await dono(req);
    return montarSemana(owner, inicioSemana(args?.inicio));
  },
};

async function assertTarefa(owner, id) {
  const t = (await q('SELECT id, diaria FROM aln_tasks WHERE id = $1 AND owner_email = $2', [id, owner]))[0];
  if (!t) throw httpError('Tarefa não encontrada.', 404);
  return t;
}

export const alinhamentoSemanaMutations = {
  // Camada 0: { id, acao: hoje | renegociar | eliminar, data? } (concluir usa marcarHoje).
  'alinhamento:resolverUrgente': async (req, args) => {
    const owner = await dono(req);
    await assertTarefa(owner, args?.id);
    const today = todayStr();
    if (args.acao === 'hoje') {
      await q('UPDATE aln_tasks SET data_prevista = $1, data_fim = CASE WHEN data_fim < $1 THEN $1 ELSE data_fim END WHERE id = $2', [today, args.id]);
    } else if (args.acao === 'renegociar') {
      const nova = optionalDate(args.data, 'Data') || addDaysStr(today, (await getConfig(owner)).adiarDias);
      await q(
        `UPDATE aln_tasks SET data_prevista = $1, data_fim = CASE WHEN data_fim IS NOT NULL AND data_fim < $1 THEN $1 ELSE data_fim END,
           adiamentos = COALESCE(adiamentos, 0) + 1, top3 = FALSE WHERE id = $2`,
        [nova, args.id]
      );
    } else if (args.acao === 'eliminar') {
      await q(`UPDATE aln_tasks SET status = 'cancelado', top3 = FALSE WHERE id = $1`, [args.id]);
    } else {
      throw httpError('Ação inválida.');
    }
    return { success: true };
  },

  // Camada 1: { id, naoNegociavel, diasFixos?, horario? } — hábitos.
  'alinhamento:marcarNaoNegociavel': async (req, args) => {
    const owner = await dono(req);
    const t = await assertTarefa(owner, args?.id);
    if (!t.diaria) throw httpError('Só hábitos podem ser não negociáveis.');
    const dias = args.diasFixos != null && /^[0-6](,[0-6])*$/.test(String(args.diasFixos)) ? String(args.diasFixos) : null;
    const h = args.horario && HORA.test(String(args.horario)) ? String(args.horario) : null;
    await q(
      `UPDATE aln_tasks SET nao_negociavel = $1,
         dias_fixos = COALESCE($2, CASE WHEN $1 AND (dias_fixos IS NULL OR dias_fixos = '') THEN '0,1,2,3,4' ELSE dias_fixos END),
         horario = COALESCE($3, horario) WHERE id = $4`,
      [args.naoNegociavel !== false, dias, h, args.id]
    );
    return { success: true };
  },

  // Camada 2: UMA tarefa central por semana. { inicio?, taskId? | titulo, resultado?, goalId? }
  'alinhamento:definirTarefaCentral': async (req, args) => {
    const owner = await dono(req);
    const inicio = inicioSemana(args?.inicio);
    let id = args?.taskId && UUID.test(String(args.taskId)) ? String(args.taskId) : null;
    if (id) await assertTarefa(owner, id);
    else {
      const titulo = texto(args?.titulo, 255);
      if (!titulo) throw httpError('Escolha ou escreva a tarefa central.');
      const goal = args.goalId && UUID.test(String(args.goalId)) ? String(args.goalId) : null;
      const r = await q(
        `INSERT INTO aln_tasks (owner_email, titulo, vital, diaria, status, goal_id, data_fim, tipo_tarefa) VALUES ($1,$2,TRUE,FALSE,'a_fazer',$3,$4,'tarefa') RETURNING id`,
        [owner, titulo, goal, addDaysStr(inicio, 6)]
      );
      id = r[0].id;
    }
    await q(`UPDATE aln_tasks SET camada_semana = NULL WHERE owner_email = $1 AND semana_inicio = $2 AND camada_semana = 'central' AND id <> $3`, [owner, inicio, id]);
    await q(`UPDATE aln_tasks SET camada_semana = 'central', semana_inicio = $1, vital = TRUE WHERE id = $2`, [inicio, id]);
    await q(
      `INSERT INTO aln_semanas (owner_email, inicio, tarefa_central_id, resultado) VALUES ($1,$2,$3,$4)
       ON CONFLICT (owner_email, inicio) DO UPDATE SET tarefa_central_id = EXCLUDED.tarefa_central_id,
         resultado = COALESCE(EXCLUDED.resultado, aln_semanas.resultado), updated_at = NOW()`,
      [owner, inicio, id, texto(args.resultado)]
    );
    return { id };
  },

  // Camadas 2 e 4: blocos na agenda. { inicio?, dia, horario?, minutos?, camada: central | livre }
  'alinhamento:agendarBloco': async (req, args) => {
    const owner = await dono(req);
    const inicio = inicioSemana(args?.inicio);
    const camada = args?.camada === 'livre' ? 'livre' : 'central';
    const dia = optionalDate(args.dia, 'Dia');
    if (!dia || dia < inicio || dia > addDaysStr(inicio, 6)) throw httpError('Dia fora da semana.');
    let taskId = null;
    let projectId = args.projectId && UUID.test(String(args.projectId)) ? String(args.projectId) : null;
    if (camada === 'central') {
      taskId = (await q(`SELECT tarefa_central_id FROM aln_semanas WHERE owner_email = $1 AND inicio = $2`, [owner, inicio]))[0]?.tarefa_central_id || null;
      if (!taskId) throw httpError('Defina a tarefa central antes de agendar blocos.');
      projectId = projectId || (await q('SELECT project_id FROM aln_tasks WHERE id = $1', [taskId]))[0]?.project_id || null;
    }
    const h = args.horario && HORA.test(String(args.horario)) ? String(args.horario) : null;
    const cfg = await getConfig(owner);
    const min = Math.max(15, Math.min(480, Number(args.minutos) || (camada === 'central' ? cfg.blocoCentralMin : cfg.blocoPadraoMin)));
    const r = await q(
      `INSERT INTO aln_blocos_semana (owner_email, semana_inicio, dia, horario, minutos, camada, task_id, project_id)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING id`,
      [owner, inicio, dia, h, min, camada, taskId, projectId]
    );
    return { id: r[0].id };
  },

  'alinhamento:removerBloco': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM aln_blocos_semana WHERE id = $1 AND owner_email = $2', [args?.id, owner]);
    return { success: true };
  },

  'alinhamento:marcarBlocoSemana': async (req, args) => {
    const owner = await dono(req);
    await q('UPDATE aln_blocos_semana SET feito = $1 WHERE id = $2 AND owner_email = $3', [args?.feito !== false, args?.id, owner]);
    return { success: true };
  },

  // Camada 3: { inicio?, itens: [{ id, dia }] } — até 5 vitais da semana, cada uma com um dia.
  'alinhamento:definirVitaisSemana': async (req, args) => {
    const owner = await dono(req);
    const { maxVitaisSemana: MAX_VITAIS } = await getConfig(owner);
    const inicio = inicioSemana(args?.inicio);
    const fim = addDaysStr(inicio, 6);
    const itens = (Array.isArray(args?.itens) ? args.itens : []).filter((i) => i && UUID.test(String(i.id))).slice(0, MAX_VITAIS);
    const ids = itens.map((i) => String(i.id));
    await q(
      `UPDATE aln_tasks SET camada_semana = NULL WHERE owner_email = $1 AND semana_inicio = $2 AND camada_semana = 'vital' AND NOT (id = ANY($3::uuid[]))`,
      [owner, inicio, ids]
    );
    for (const i of itens) {
      const dia = i.dia && /^\d{4}-\d{2}-\d{2}$/.test(String(i.dia)) && i.dia >= inicio && i.dia <= fim ? String(i.dia) : null;
      await q(
        `UPDATE aln_tasks SET camada_semana = 'vital', semana_inicio = $1, data_prevista = COALESCE($2::date, data_prevista)
          WHERE id = $3 AND owner_email = $4 AND COALESCE(camada_semana, '') <> 'central'`,
        [inicio, dia, i.id, owner]
      );
    }
    return { total: itens.length };
  },

  // Camada 4: { inicio?, id? | titulo } — manda para a lista de secundárias (fora do foco).
  'alinhamento:classificarSecundaria': async (req, args) => {
    const owner = await dono(req);
    const inicio = inicioSemana(args?.inicio);
    if (args?.id) {
      await assertTarefa(owner, args.id);
      await q(`UPDATE aln_tasks SET camada_semana = 'secundaria', semana_inicio = $1, top3 = FALSE WHERE id = $2`, [inicio, args.id]);
      return { id: args.id };
    }
    const titulo = texto(args?.titulo, 255);
    if (!titulo) throw httpError('Descreva a tarefa secundária.');
    const r = await q(
      `INSERT INTO aln_tasks (owner_email, titulo, vital, diaria, status, camada_semana, semana_inicio, tipo_tarefa)
       VALUES ($1,$2,FALSE,FALSE,'a_fazer','secundaria',$3,'tarefa') RETURNING id`,
      [owner, titulo, inicio]
    );
    return { id: r[0].id };
  },

  'alinhamento:tirarDaSemana': async (req, args) => {
    const owner = await dono(req);
    await q(`UPDATE aln_tasks SET camada_semana = NULL WHERE id = $1 AND owner_email = $2`, [args?.id, owner]);
    return { success: true };
  },

  'alinhamento:concluirPlanejamento': async (req, args) => {
    const owner = await dono(req);
    const inicio = inicioSemana(args?.inicio);
    await q(
      `INSERT INTO aln_semanas (owner_email, inicio, planejado_em) VALUES ($1,$2,NOW())
       ON CONFLICT (owner_email, inicio) DO UPDATE SET planejado_em = NOW(), updated_at = NOW()`,
      [owner, inicio]
    );
    return { success: true };
  },
};
