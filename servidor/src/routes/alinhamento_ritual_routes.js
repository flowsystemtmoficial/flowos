// ============================================================
// alinhamento_ritual_routes.js — Triforce: Horizonte 5 · Rotinas de Pré-Performance (rituais mentais) 🎬
//   Uma rotina prepara a mente para performar: transição fluida do planejar para o executar.
//   Criada pelas 6 perguntas (destino, mente, sentimento, gatilhos, inspiração, pistas do pico),
//   executada em fluxo e avaliada com "mente pronta?" — se não, refaça ou ajuste a rotina.
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const texto = (v) => String(v ?? '').trim() || null;
const CAMPOS = ['titulo', 'icone', 'destino', 'mente', 'sentimento', 'gatilhos', 'inspiracao', 'inspiracaoLink', 'pistas'];
const COL = { inspiracaoLink: 'inspiracao_link' };

// Passos curtos do ritual: [{ texto, segundos? }] (máx. 12).
function normalizarPassos(raw) {
  const lista = Array.isArray(raw) ? raw : [];
  return lista
    .map((p) => (typeof p === 'string' ? { texto: p } : p || {}))
    .map((p) => ({
      texto: texto(p.texto),
      segundos: p.segundos == null || p.segundos === '' ? null : Math.max(5, Math.min(1800, Math.round(Number(p.segundos) || 0))),
    }))
    .filter((p) => p.texto)
    .slice(0, 12);
}

// Estatísticas: execuções, % de "mente pronta" (30 dias) e tarefas/hábitos ligados.
async function listar(owner, id = null) {
  const desde = addDaysStr(todayStr(), -29);
  const rows = await q(
    `SELECT r.*,
            (SELECT COUNT(*)::int FROM aln_ritual_execucoes e WHERE e.ritual_id = r.id) AS execucoes,
            (SELECT COUNT(*)::int FROM aln_ritual_execucoes e WHERE e.ritual_id = r.id AND e.dia >= $2::date) AS execucoes30,
            (SELECT COUNT(*)::int FROM aln_ritual_execucoes e WHERE e.ritual_id = r.id AND e.dia >= $2::date AND e.pronta) AS prontas30,
            (SELECT MAX(dia)::text FROM aln_ritual_execucoes e WHERE e.ritual_id = r.id) AS ultima,
            (SELECT COUNT(*)::int FROM aln_tasks t WHERE t.ritual_id = r.id) AS ligadas
       FROM aln_rituais r WHERE r.owner_email = $1 ${id ? 'AND r.id = $3' : ''}
      ORDER BY r.ativo DESC, r.created_at`,
    id ? [owner, desde, id] : [owner, desde]
  );
  return rows.map((r) => {
    const pct = r.execucoes30 ? Math.round((r.prontas30 / r.execucoes30) * 100) : null;
    return {
      ...toConvex(r),
      passos: Array.isArray(r.passos) ? r.passos : [],
      prontaPct: pct,
      // A rotina não está levando a mente para onde precisa: ajuste, estenda ou encurte.
      alerta: pct != null && r.execucoes30 >= 3 && pct < 60 ? 'Mente pronta em menos de 60% das vezes: ajuste a rotina (estenda, encurte ou troque o gatilho).' : null,
    };
  });
}

export const alinhamentoRitualQueries = {
  'alinhamento:listRituais': async (req) => {
    const owner = await requireOwner(req);
    return { rituais: await listar(owner) };
  },

  'alinhamento:getRitual': async (req, args) => {
    const owner = await requireOwner(req);
    const r = (await listar(owner, args.id))[0];
    if (!r) throw httpError('Ritual não encontrado.', 404);
    const [historico, ligadas] = await Promise.all([
      q(
        `SELECT e.id, e.dia::text AS dia, e.pronta, e.nota, t.titulo AS tarefa FROM aln_ritual_execucoes e
           LEFT JOIN aln_tasks t ON t.id = e.task_id WHERE e.ritual_id = $1 ORDER BY e.created_at DESC LIMIT 20`,
        [r._id]
      ),
      q('SELECT id, titulo, diaria FROM aln_tasks WHERE ritual_id = $1 AND owner_email = $2 ORDER BY created_at', [r._id, owner]),
    ]);
    return { ritual: r, historico: historico.map(toConvex), ligadas: ligadas.map(toConvex) };
  },
};

export const alinhamentoRitualMutations = {
  // { id?, titulo, icone?, destino?, mente?, sentimento?, gatilhos?, inspiracao?, inspiracaoLink?, pistas?, passos: [{texto, segundos?}], ativo? }
  'alinhamento:salvarRitual': async (req, args) => {
    const owner = await requireOwner(req);
    const v = Object.fromEntries(CAMPOS.map((k) => [k, texto(args[k])]));
    if (!v.titulo) throw httpError('Dê um nome ao ritual.');
    if (v.inspiracaoLink && !/^https?:\/\/\S+$/i.test(v.inspiracaoLink)) throw httpError('Link de inspiração inválido.');
    const passos = JSON.stringify(normalizarPassos(args.passos));
    const ativo = args.ativo !== false;
    const cols = CAMPOS.map((k) => COL[k] || k);
    const vals = CAMPOS.map((k) => v[k]);
    if (args.id) {
      const set = cols.map((c, i) => `${c} = $${i + 3}`).join(', ');
      const r = await q(
        `UPDATE aln_rituais SET ${set}, passos = $${cols.length + 3}::jsonb, ativo = $${cols.length + 4}, updated_at = NOW()
          WHERE id = $1 AND owner_email = $2 RETURNING id`,
        [args.id, owner, ...vals, passos, ativo]
      );
      if (!r[0]) throw httpError('Ritual não encontrado.', 404);
      return { id: r[0].id };
    }
    const ph = cols.map((_, i) => `$${i + 2}`).join(', ');
    const r = await q(
      `INSERT INTO aln_rituais (owner_email, ${cols.join(', ')}, passos, ativo)
       VALUES ($1, ${ph}, $${cols.length + 2}::jsonb, $${cols.length + 3}) RETURNING id`,
      [owner, ...vals, passos, ativo]
    );
    return { id: r[0].id };
  },

  'alinhamento:excluirRitual': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_rituais WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },

  // Fim do ritual: { ritualId, taskId?, pronta, nota? }. Mente não pronta → refazer ou alterar a rotina.
  'alinhamento:registrarRitual': async (req, args) => {
    const owner = await requireOwner(req);
    const r = await q('SELECT id FROM aln_rituais WHERE id = $1 AND owner_email = $2', [args.ritualId, owner]);
    if (!r[0]) throw httpError('Ritual não encontrado.', 404);
    let taskId = null;
    if (args.taskId) {
      const t = await q('SELECT id FROM aln_tasks WHERE id = $1 AND owner_email = $2', [args.taskId, owner]);
      taskId = t[0]?.id || null;
    }
    await q(
      'INSERT INTO aln_ritual_execucoes (owner_email, ritual_id, task_id, dia, pronta, nota) VALUES ($1, $2, $3, $4, $5, $6)',
      [owner, r[0].id, taskId, todayStr(), args.pronta === true, texto(args.nota)]
    );
    return { success: true };
  },
};
