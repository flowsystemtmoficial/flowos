// ============================================================
// alinhamento_trimestre_routes.js — Triforce: Planejamento Trimestral (12 semanas) 📅
//   1. Liste os projetos/planos de ação por ordem de prioridade no trimestre
//   2. Calcule a expectativa: quantas semanas cada projeto precisa para dar bons resultados
//   3. Decida qual projeto recebe o foco em cada semana (matriz Projetos × S1…S12) e proteja os blocos
//   🚨 Não crie projetos demais em um trimestre.  ↔ Revisão de Ciclos: planejado × executado por semana.
// ============================================================
import { getConfig } from './alinhamento_config_routes.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, todayStr } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);
const UUID = /^[0-9a-f-]{36}$/i;
const pct = (a, b) => (b ? Math.round((a / b) * 100) : null);

export const MAX_PROJETOS_TRIMESTRE = 6;
export const MAX_FOCO_SEMANA = 3;

const schemaReady = (async () => {
  try {
    for (let i = 0; i < 30; i++) {
      const t = await alinhamentoPool.query("SELECT to_regclass('aln_ciclos') AS c, to_regclass('aln_projects') AS p");
      if (t.rows[0].c && t.rows[0].p) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    await alinhamentoPool.query(`
      CREATE TABLE IF NOT EXISTS aln_ciclo_projetos (
        owner_email VARCHAR(255) NOT NULL,
        ciclo_id UUID NOT NULL REFERENCES aln_ciclos(id) ON DELETE CASCADE,
        project_id UUID NOT NULL REFERENCES aln_projects(id) ON DELETE CASCADE,
        ordem INTEGER NOT NULL DEFAULT 0,
        expectativa_min SMALLINT,
        expectativa_max SMALLINT,
        semanas_foco SMALLINT[] NOT NULL DEFAULT '{}',
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (ciclo_id, project_id)
      );
      CREATE INDEX IF NOT EXISTS idx_aln_ciclo_projetos_owner ON aln_ciclo_projetos(owner_email, ciclo_id, ordem);
    `);
    for (let i = 0; i < 30; i++) {
      const t = await alinhamentoPool.query("SELECT to_regclass('aln_blocos_semana') AS b");
      if (t.rows[0].b) break;
      await new Promise((r) => setTimeout(r, 500));
    }
    await alinhamentoPool.query('ALTER TABLE aln_blocos_semana ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES aln_projects(id) ON DELETE SET NULL');
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar Planejamento Trimestral:', err.message);
  }
})();

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

export async function cicloAtivo(owner, data = todayStr()) {
  return (
    (await qs(
      `SELECT id, titulo, inicio::text AS inicio, fim::text AS fim, status, nota FROM aln_ciclos
        WHERE owner_email = $1 AND status = 'ativo' AND inicio <= $2::date AND fim >= $2::date ORDER BY inicio DESC LIMIT 1`,
      [owner, data]
    ))[0] || null
  );
}

export const semanaDoCiclo = (ciclo, data) => Math.floor((Date.parse(data) - Date.parse(ciclo.inicio)) / 86400000 / 7) + 1;

// Projetos com foco planejado numa semana do ciclo (usado pelo Planejamento Semanal e pela cascata).
export async function projetosFocoSemana(owner, data = todayStr()) {
  const c = await cicloAtivo(owner, data);
  if (!c) return { ciclo: null, semana: null, projetos: [] };
  const n = semanaDoCiclo(c, data);
  const rows = await qs(
    `SELECT p.id, p.titulo, p.icone, cp.ordem FROM aln_ciclo_projetos cp JOIN aln_projects p ON p.id = cp.project_id
      WHERE cp.owner_email = $1 AND cp.ciclo_id = $2 AND $3 = ANY(cp.semanas_foco) ORDER BY cp.ordem`,
    [owner, c.id, n]
  );
  return { ciclo: c, semana: n, projetos: rows.map(toConvex) };
}

async function assertCiclo(owner, id) {
  const c = (await q('SELECT id, inicio::text AS inicio, fim::text AS fim FROM aln_ciclos WHERE id = $1 AND owner_email = $2', [id, owner]))[0];
  if (!c) throw httpError('Ciclo não encontrado.', 404);
  return c;
}

const expectativa = (r) => Number(r.expectativa_max || r.expectativa_min || 0);

export async function aderenciaCiclo(owner, ciclo) {
  const d = await montar(owner, ciclo);
  return d.aderencia;
}

async function montar(owner, c) {
  const { maxFocoSemana: MAX_FOCO_SEMANA, maxProjetosTrimestre: MAX_PROJETOS_TRIMESTRE } = await getConfig(owner);
  const today = todayStr();
  const atual = today < c.inicio ? 0 : Math.min(12, semanaDoCiclo(c, today));
  const semanas = Array.from({ length: 12 }, (_, i) => {
    const ini = addDaysStr(c.inicio, i * 7);
    return { n: i + 1, inicio: ini, fim: addDaysStr(ini, 6), passada: addDaysStr(ini, 6) < today, atual: i + 1 === atual };
  });
  const [rows, candidatos, metas, tarefas, blocos] = await Promise.all([
    qs(
      `SELECT cp.project_id, cp.ordem, cp.expectativa_min, cp.expectativa_max, cp.semanas_foco, p.titulo, p.icone, p.status, p.prazo::text AS prazo
         FROM aln_ciclo_projetos cp JOIN aln_projects p ON p.id = cp.project_id
        WHERE cp.owner_email = $1 AND cp.ciclo_id = $2 ORDER BY cp.ordem, p.titulo`,
      [owner, c.id]
    ),
    qs(
      `SELECT id, titulo, icone, status, horas_estimadas::float8 AS horas_estimadas, foco FROM aln_projects
        WHERE owner_email = $1 AND status IN ('ideia','planejado','em_andamento','pausado')
          AND id NOT IN (SELECT project_id FROM aln_ciclo_projetos WHERE ciclo_id = $2)
        ORDER BY foco DESC, prioridade NULLS LAST, titulo`,
      [owner, c.id]
    ),
    qs(`SELECT id, titulo, progresso FROM aln_goals WHERE owner_email = $1 AND ciclo_id = $2`, [owner, c.id]),
    qs(
      `SELECT project_id, feita_em::text AS feita_em, COALESCE(data_prevista, data_inicio)::text AS plan FROM aln_tasks
        WHERE owner_email = $1 AND project_id IS NOT NULL AND COALESCE(diaria, FALSE) = FALSE AND COALESCE(status, '') <> 'cancelado'
          AND (feita_em BETWEEN $2::date AND $3::date OR COALESCE(data_prevista, data_inicio) BETWEEN $2::date AND $3::date)`,
      [owner, c.inicio, c.fim]
    ),
    qs(
      `SELECT COALESCE(b.project_id, t.project_id) AS project_id, b.dia::text AS dia, b.feito FROM aln_blocos_semana b
         LEFT JOIN aln_tasks t ON t.id = b.task_id WHERE b.owner_email = $1 AND b.dia BETWEEN $2::date AND $3::date`,
      [owner, c.inicio, c.fim]
    ),
  ]);

  // Execução por projeto × semana: feito (entregas/blocos), parcial, nada.
  const execucao = (pid, s) => {
    const feitas = tarefas.filter((t) => t.project_id === pid && t.feita_em && t.feita_em >= s.inicio && t.feita_em <= s.fim).length;
    const plan = tarefas.filter((t) => t.project_id === pid && t.plan && t.plan >= s.inicio && t.plan <= s.fim).length;
    const bl = blocos.filter((b) => b.project_id === pid && b.dia >= s.inicio && b.dia <= s.fim);
    const blFeitos = bl.filter((b) => b.feito).length;
    if (!feitas && !blFeitos) return 'nada';
    if ((plan && feitas < plan / 2) || (bl.length && blFeitos < bl.length && !feitas)) return 'parcial';
    return 'feito';
  };

  const projetos = rows.map((r) => {
    const foco = (r.semanas_foco || []).map(Number).sort((a, b) => a - b);
    const celulas = semanas.map((s) => {
      const planejada = foco.includes(s.n);
      const ex = s.passada || s.atual ? execucao(r.project_id, s) : null;
      return { semana: s.n, planejada, execucao: ex };
    });
    const exp = expectativa(r);
    return {
      _id: r.project_id,
      titulo: r.titulo,
      icone: r.icone,
      status: r.status,
      ordem: r.ordem,
      expectativaMin: r.expectativa_min,
      expectativaMax: r.expectativa_max,
      expectativa: exp || null,
      tipo: exp >= 10 ? 'longo' : 'curto',
      semanasFoco: foco,
      celulas,
      faltamSemanas: exp ? Math.max(0, exp - foco.length) : null,
      cumpridas: celulas.filter((x) => x.planejada && x.execucao === 'feito').length,
      atrasado: exp ? celulas.filter((x) => x.execucao === 'feito').length < Math.min(exp, celulas.filter((x) => x.planejada && (semanas[x.semana - 1].passada)).length) : false,
    };
  });

  // Carga e alertas (🚨 não crie projetos demais).
  const focoPorSemana = semanas.map((s) => projetos.filter((p) => p.semanasFoco.includes(s.n)).length);
  const somaExp = projetos.reduce((a, p) => a + (p.expectativa || 0), 0);
  const capacidade = 12 * MAX_FOCO_SEMANA;
  const alertas = [];
  if (projetos.length > MAX_PROJETOS_TRIMESTRE) alertas.push(`🚨 ${projetos.length} projetos no trimestre (sugestão: até ${MAX_PROJETOS_TRIMESTRE}). Adie os últimos da lista.`);
  if (somaExp > capacidade) alertas.push(`🚨 As expectativas somam ${somaExp} semanas de foco para ${capacidade} disponíveis (${MAX_FOCO_SEMANA} por semana).`);
  const lotadas = focoPorSemana.map((n, i) => ({ n, s: i + 1 })).filter((x) => x.n > MAX_FOCO_SEMANA);
  if (lotadas.length) alertas.push(`⚠️ Semanas com foco demais: ${lotadas.map((x) => `S${x.s} (${x.n})`).join(', ')}.`);
  const semFoco = projetos.filter((p) => !p.semanasFoco.length);
  if (semFoco.length) alertas.push(`📌 Sem semanas de foco: ${semFoco.map((p) => p.titulo).join(', ')}.`);
  const semExp = projetos.filter((p) => !p.expectativa);
  if (semExp.length) alertas.push(`⏱ Sem expectativa de tempo: ${semExp.map((p) => p.titulo).join(', ')}.`);
  const adiar = [];
  let acumulado = 0;
  for (const p of projetos) {
    acumulado += p.expectativa || 0;
    if (acumulado > capacidade || projetos.indexOf(p) >= MAX_PROJETOS_TRIMESTRE) adiar.push(p.titulo);
  }

  // Aderência (revisão de ciclos): semanas de foco planejadas e já vividas × cumpridas.
  const planejadasPassadas = projetos.reduce((a, p) => a + p.celulas.filter((x) => x.planejada && semanas[x.semana - 1].passada).length, 0);
  const cumpridasPassadas = projetos.reduce(
    (a, p) => a + p.celulas.filter((x) => x.planejada && semanas[x.semana - 1].passada && x.execucao === 'feito').length,
    0
  );

  return {
    ciclo: { _id: c.id, titulo: c.titulo, inicio: c.inicio, fim: c.fim, nota: c.nota ?? null },
    semanaAtual: atual,
    semanas,
    projetos,
    candidatos: candidatos.map(toConvex),
    metas: metas.map(toConvex),
    carga: { somaExpectativas: somaExp, capacidade, focoPorSemana, maxFocoSemana: MAX_FOCO_SEMANA, maxProjetos: MAX_PROJETOS_TRIMESTRE },
    alertas,
    adiar,
    aderencia: { planejadas: planejadasPassadas, cumpridas: cumpridasPassadas, pct: pct(cumpridasPassadas, planejadasPassadas) },
    atrasados: projetos.filter((p) => p.atrasado).map((p) => p.titulo),
  };
}

export const alinhamentoTrimestreQueries = {
  // { cicloId? } — sem id: ciclo ativo de hoje.
  'alinhamento:planejamentoTrimestral': async (req, args) => {
    const owner = await dono(req);
    const ciclos = await qs(
      `SELECT id, titulo, inicio::text AS inicio, fim::text AS fim, status FROM aln_ciclos WHERE owner_email = $1 ORDER BY inicio DESC LIMIT 12`,
      [owner]
    );
    let c = null;
    if (args?.cicloId && UUID.test(String(args.cicloId))) {
      c = (await qs(`SELECT id, titulo, inicio::text AS inicio, fim::text AS fim, status, nota FROM aln_ciclos WHERE id = $1 AND owner_email = $2`, [args.cicloId, owner]))[0] || null;
    }
    c = c || (await cicloAtivo(owner)) || (ciclos[0] ? (await qs(`SELECT id, titulo, inicio::text AS inicio, fim::text AS fim, status, nota FROM aln_ciclos WHERE id = $1`, [ciclos[0].id]))[0] : null);
    if (!c) return { ciclo: null, ciclos: [] };
    return { ...(await montar(owner, c)), ciclos: ciclos.map(toConvex) };
  },
};

export const alinhamentoTrimestreMutations = {
  // { cicloId, projectId, expectativaMin?, expectativaMax? }
  'alinhamento:adicionarProjetoTrimestre': async (req, args) => {
    const owner = await dono(req);
    const c = await assertCiclo(owner, args?.cicloId);
    const p = (await q('SELECT id FROM aln_projects WHERE id = $1 AND owner_email = $2', [args.projectId, owner]))[0];
    if (!p) throw httpError('Plano não encontrado.', 404);
    const min = args.expectativaMin ? Math.max(1, Math.min(12, Number(args.expectativaMin))) : null;
    const max = args.expectativaMax ? Math.max(1, Math.min(12, Number(args.expectativaMax))) : min;
    await q(
      `INSERT INTO aln_ciclo_projetos (owner_email, ciclo_id, project_id, ordem, expectativa_min, expectativa_max)
       VALUES ($1, $2::uuid, $3, (SELECT COALESCE(MAX(ordem), 0) + 1 FROM aln_ciclo_projetos WHERE ciclo_id = $2::uuid), $4, $5)
       ON CONFLICT (ciclo_id, project_id) DO NOTHING`,
      [owner, c.id, p.id, min, max]
    );
    await q('UPDATE aln_projects SET ciclo_id = $1 WHERE id = $2', [c.id, p.id]);
    return { success: true };
  },

  'alinhamento:removerProjetoTrimestre': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM aln_ciclo_projetos WHERE owner_email = $1 AND ciclo_id = $2 AND project_id = $3', [owner, args?.cicloId, args?.projectId]);
    await qs('UPDATE aln_projects SET ciclo_id = NULL WHERE id = $1 AND owner_email = $2 AND ciclo_id = $3', [args?.projectId, owner, args?.cicloId]);
    return { success: true };
  },

  // { cicloId, ids: [projectId em ordem de prioridade] }
  'alinhamento:ordenarProjetosTrimestre': async (req, args) => {
    const owner = await dono(req);
    const ids = (Array.isArray(args?.ids) ? args.ids : []).filter((x) => UUID.test(String(x)));
    for (let i = 0; i < ids.length; i++) {
      await q('UPDATE aln_ciclo_projetos SET ordem = $1, updated_at = NOW() WHERE owner_email = $2 AND ciclo_id = $3 AND project_id = $4', [
        i + 1,
        owner,
        args.cicloId,
        ids[i],
      ]);
    }
    return { success: true };
  },

  'alinhamento:salvarExpectativa': async (req, args) => {
    const owner = await dono(req);
    const min = args?.min ? Math.max(1, Math.min(12, Number(args.min))) : null;
    const max = args?.max ? Math.max(1, Math.min(12, Number(args.max))) : min;
    await q(
      'UPDATE aln_ciclo_projetos SET expectativa_min = $1, expectativa_max = $2, updated_at = NOW() WHERE owner_email = $3 AND ciclo_id = $4 AND project_id = $5',
      [min, max && min && max < min ? min : max, owner, args.cicloId, args.projectId]
    );
    return { success: true };
  },

  // Liga/desliga o foco do projeto numa semana (1–12).
  'alinhamento:alternarFocoSemana': async (req, args) => {
    const owner = await dono(req);
    const n = Number(args?.semana);
    if (!(n >= 1 && n <= 12)) throw httpError('Semana inválida.');
    await q(
      `UPDATE aln_ciclo_projetos SET semanas_foco = CASE WHEN $1 = ANY(semanas_foco) THEN array_remove(semanas_foco, $1::smallint)
         ELSE array_append(semanas_foco, $1::smallint) END, updated_at = NOW()
        WHERE owner_email = $2 AND ciclo_id = $3 AND project_id = $4`,
      [n, owner, args.cicloId, args.projectId]
    );
    return { success: true };
  },

  // Distribui as semanas de foco pela ordem de prioridade (mantém as semanas já vividas), até 3 projetos por semana.
  'alinhamento:sugerirDistribuicao': async (req, args) => {
    const owner = await dono(req);
    const { maxFocoSemana: MAX_FOCO_SEMANA } = await getConfig(owner);
    const c = await assertCiclo(owner, args?.cicloId);
    const today = todayStr();
    const atual = today < c.inicio ? 1 : Math.min(12, semanaDoCiclo(c, today));
    const rows = await q(
      'SELECT project_id, expectativa_min, expectativa_max, semanas_foco FROM aln_ciclo_projetos WHERE owner_email = $1 AND ciclo_id = $2 ORDER BY ordem',
      [owner, c.id]
    );
    const ocupacao = Array(13).fill(0);
    const plano = rows.map((r) => {
      const passadas = (r.semanas_foco || []).map(Number).filter((s) => s < atual);
      for (const s of passadas) ocupacao[s] += 1;
      return { r, semanas: passadas };
    });
    for (const p of plano) {
      const exp = expectativa(p.r) || 4;
      let faltam = Math.max(0, exp - p.semanas.length);
      // Projetos longos ficam o trimestre todo; curtos ocupam as primeiras semanas livres em sequência.
      for (let s = atual; s <= 12 && faltam > 0; s++) {
        if (ocupacao[s] < MAX_FOCO_SEMANA) {
          p.semanas.push(s);
          ocupacao[s] += 1;
          faltam -= 1;
        }
      }
    }
    for (const p of plano) {
      await q('UPDATE aln_ciclo_projetos SET semanas_foco = $1, updated_at = NOW() WHERE ciclo_id = $2 AND project_id = $3', [
        [...new Set(p.semanas)].sort((a, b) => a - b),
        c.id,
        p.r.project_id,
      ]);
    }
    return { success: true };
  },
};
