// ============================================================
// alinhamento_assistente_routes.js — Triforce: 🤖 Tri, o assistente flutuante
//   Um chat guiado (sem IA externa) que cria: ID pessoal · meta anual · hábito · tarefa vital.
//   ID pessoal e meta anual SÓ são criados por aqui. Este endpoint entrega ao chat as opções das perguntas.
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, todayStr } from './alinhamento_routes.js';
import { pilares } from './alinhamento_metas_planner_routes.js';
import { TIPOS_META, FONTES, schemaTipos } from './alinhamento_tipos_meta_routes.js';

const qs = (sql, params) =>
  alinhamentoPool
    .query(sql, params)
    .then((r) => r.rows)
    .catch(() => []);

export const alinhamentoAssistenteQueries = {
  'alinhamento:assistenteOpcoes': async (req) => {
    await schemaTipos;
    const owner = await requireOwner(req);
    const ano = todayStr().slice(0, 4);
    const [pils, forcas, metas, habitos, planos, visoes, identidades] = await Promise.all([
      pilares(owner).catch(() => []),
      qs('SELECT id, forca FROM aln_pillars WHERE owner_email = $1', [owner]),
      qs(
        `SELECT id, titulo, tipo_meta, pillar_id FROM aln_goals WHERE owner_email = $1 AND parent_id IS NULL AND atingida_em IS NULL
           AND (data_alvo IS NULL OR data_alvo >= $2::date) ORDER BY foco DESC, created_at DESC LIMIT 40`,
        [owner, `${ano}-01-01`]
      ),
      qs(`SELECT id, titulo, mau_habito FROM aln_tasks WHERE owner_email = $1 AND diaria AND ativo IS NOT FALSE ORDER BY titulo`, [owner]),
      qs(`SELECT id, titulo, icone FROM aln_projects WHERE owner_email = $1 AND status NOT IN ('concluido','cancelado') ORDER BY titulo`, [owner]),
      qs(`SELECT id, titulo, tipo FROM aln_visions WHERE owner_email = $1 AND ativa IS NOT FALSE ORDER BY titulo`, [owner]),
      qs(`SELECT id, titulo, icone FROM aln_identities WHERE owner_email = $1 ORDER BY created_at`, [owner]),
    ]);
    return {
      ano: Number(ano),
      pilares: pils.map((p) => ({ _id: p.id, titulo: p.nome, icone: p.emoji, forca: forcas.find((f) => f.id === p.id)?.forca || null })),
      metas: metas.map(toConvex),
      habitos: habitos.map(toConvex),
      planos: planos.map(toConvex),
      visoes: visoes.map(toConvex),
      identidades: identidades.map(toConvex),
      tipos: TIPOS_META,
      fontes: FONTES,
    };
  },
};
