// ============================================================
// alinhamento_habval_routes.js — Triforce: Horizonte 3 · Habilidades Valiosas 🧠
//   "Quais habilidades você precisa adquirir para alcançar seus objetivos mais profundos?"
//   🛠️ Hard Skills (técnicas, da profissão) × 💛 Soft Skills (comportamentais, o modo de executar),
//   agrupadas pelo campo primário de atuação de cada ID, e onde cada habilidade é aplicada
//   (metas, hábitos e tarefas vitais) — uma habilidade valiosa melhora o desempenho na execução.
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const texto = (v) => String(v ?? '').trim() || null;

// Aplicação de cada habilidade: metas, hábitos e tarefas vitais ligados + execuções em 30 dias.
async function aplicacoes(owner) {
  const desde = addDaysStr(todayStr(), -29);
  const rows = await q(
    `SELECT s.id,
            (CASE WHEN s.goal_id IS NOT NULL THEN 1 ELSE 0 END) AS metas,
            (SELECT COUNT(*)::int FROM aln_tasks t WHERE t.skill_id = s.id AND t.diaria) AS habitos,
            (SELECT COUNT(*)::int FROM aln_tasks t WHERE t.skill_id = s.id AND NOT t.diaria) AS tarefas,
            (SELECT COUNT(*)::int FROM aln_task_checkins c JOIN aln_tasks t ON t.id = c.task_id
              WHERE t.skill_id = s.id AND c.dia >= $2::date)
          + (SELECT COUNT(*)::int FROM aln_tasks t WHERE t.skill_id = s.id AND NOT t.diaria AND t.feita_em >= $2::date) AS feitos30
       FROM aln_skills s WHERE s.owner_email = $1`,
    [owner, desde]
  );
  return new Map(rows.map((r) => [r.id, { metas: r.metas, habitos: r.habitos, tarefas: r.tarefas, feitos30: r.feitos30 }]));
}

export const alinhamentoHabvalQueries = {
  // Hard × Soft por campo de atuação (ID), aplicação de cada habilidade e alertas de equilíbrio.
  'alinhamento:habilidadesValiosas': async (req) => {
    const owner = await requireOwner(req);
    const [skills, ids, apl] = await Promise.all([
      q(`SELECT id, nome, tipo, status, identity_id FROM aln_skills WHERE owner_email = $1 ORDER BY nome`, [owner]),
      q('SELECT id, titulo, icone, campo_atuacao FROM aln_identities WHERE owner_email = $1 ORDER BY created_at', [owner]),
      aplicacoes(owner),
    ]);
    const ref = (s) => ({ _id: s.id, nome: s.nome, status: s.status });
    const grupos = ids.map((i) => {
      const doId = skills.filter((s) => s.identity_id === i.id);
      return {
        identityId: i.id,
        titulo: i.titulo,
        icone: i.icone,
        campoAtuacao: i.campo_atuacao,
        hard: doId.filter((s) => s.tipo === 'hard').map(ref),
        soft: doId.filter((s) => s.tipo === 'soft').map(ref),
        semTipo: doId.filter((s) => !s.tipo).length,
      };
    });
    const alertas = [];
    for (const g of grupos) {
      if (g.hard.length && !g.soft.length) {
        alertas.push(`${g.icone || '👤'} ${g.titulo}: só hard skills — quais soft skills (liderança, empatia, coragem…) ditam como você executa?`);
      } else if (g.soft.length && !g.hard.length) {
        alertas.push(`${g.icone || '👤'} ${g.titulo}: só soft skills — quais habilidades técnicas do seu campo de atuação faltam?`);
      }
    }
    const semTipo = skills.filter((s) => !s.tipo).length;
    if (semTipo) alertas.push(`🏷️ ${semTipo} habilidade(s) sem tipo: classifique como Hard ou Soft.`);
    const ativas = skills.filter((s) => s.status === 'ativa');
    const semUso = ativas.filter((s) => {
      const a = apl.get(s.id);
      return !a || a.metas + a.habitos + a.tarefas === 0;
    });
    if (semUso.length) {
      alertas.push(
        `🎯 ${semUso.length} habilidade(s) ativa(s) sem aplicação em metas, hábitos ou tarefas vitais: uma habilidade valiosa melhora a execução.`
      );
    }
    return {
      grupos,
      resumo: {
        hard: skills.filter((s) => s.tipo === 'hard').length,
        soft: skills.filter((s) => s.tipo === 'soft').length,
        semTipo,
      },
      aplicacao: Object.fromEntries([...apl.entries()]),
      alertas,
    };
  },

  // Onde a habilidade é aplicada: meta, hábitos e tarefas vitais que ela exercita.
  'alinhamento:aplicacaoHabilidade': async (req, args) => {
    const owner = await requireOwner(req);
    const s = (await q('SELECT id, goal_id FROM aln_skills WHERE id = $1 AND owner_email = $2', [args.id, owner]))[0];
    if (!s) throw httpError('Habilidade não encontrada.', 404);
    const desde = addDaysStr(todayStr(), -29);
    const [metas, tarefas] = await Promise.all([
      s.goal_id
        ? q('SELECT id, titulo, progresso, atingida_em::text AS atingida_em FROM aln_goals WHERE id = $1', [s.goal_id])
        : [],
      q(
        `SELECT t.id, t.titulo, t.diaria, t.vital, t.feita_em::text AS feita_em,
                (SELECT COUNT(*)::int FROM aln_task_checkins c WHERE c.task_id = t.id AND c.dia >= $2::date) AS feitos30
           FROM aln_tasks t WHERE t.skill_id = $1 AND t.owner_email = $3 ORDER BY t.diaria DESC, t.created_at DESC LIMIT 40`,
        [s.id, desde, owner]
      ),
    ]);
    const habitos = tarefas.filter((t) => t.diaria);
    const unicas = tarefas.filter((t) => !t.diaria);
    return {
      metas: metas.map(toConvex),
      habitos: habitos.map(toConvex),
      tarefas: unicas.map(toConvex),
      feitos30:
        habitos.reduce((a, h) => a + h.feitos30, 0) + unicas.filter((t) => t.feita_em && t.feita_em >= desde).length,
    };
  },

  // Habilidades necessárias para um projeto: ligadas a ele ou às suas metas.
  'alinhamento:habilidadesNecessarias': async (req, args) => {
    const owner = await requireOwner(req);
    const rows = await q(
      `SELECT s.id, s.nome, s.tipo, s.status, s.horas::float8 AS horas FROM aln_skills s
        WHERE s.owner_email = $1 AND (s.project_id = $2
           OR s.goal_id IN (SELECT g.id FROM aln_goals g WHERE g.project_id = $2 AND g.owner_email = $1))
        ORDER BY s.status, s.nome`,
      [owner, args.projectId]
    );
    const hard = rows.filter((r) => r.tipo === 'hard').length;
    const soft = rows.filter((r) => r.tipo === 'soft').length;
    let alerta = null;
    if (!rows.length) alerta = 'Nenhuma habilidade ligada: quais habilidades você precisa adquirir para vencer este projeto?';
    else if (!soft) alerta = 'Só habilidades técnicas: que soft skill vai ditar como você executa este projeto?';
    else if (!hard) alerta = 'Só soft skills: qual habilidade técnica este projeto exige?';
    return { habilidades: rows.map(toConvex), alerta };
  },
};

export const alinhamentoHabvalMutations = {
  // Campo primário de atuação de um ID (ex.: "CEO de uma empresa da educação").
  'alinhamento:salvarCampoAtuacao': async (req, args) => {
    const owner = await requireOwner(req);
    const r = await q('UPDATE aln_identities SET campo_atuacao = $1 WHERE id = $2 AND owner_email = $3 RETURNING id', [
      texto(args.campoAtuacao),
      args.identityId,
      owner,
    ]);
    if (!r[0]) throw httpError('ID não encontrado.', 404);
    return { success: true };
  },
};
