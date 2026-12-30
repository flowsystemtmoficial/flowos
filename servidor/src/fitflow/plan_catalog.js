// Catálogo de planos do FightGrowth: rascunho no painel; o publicado vale para o site.
// Não muda a cobrança das academias, que segue o contrato de cada uma.
import { cleanPlanCatalogInput } from '../imobgrowth/core.js';

const rows = [
  ['alunos', 'Alunos, turmas e graduação'], ['mensalidades', 'Mensalidades e cobrança'], ['app', 'App da academia e do aluno'],
  ['loja', 'Loja'], ['eventos', 'Eventos e campeonatos'], ['painel', 'Painel web e relatórios'],
].map(([id, label]) => ({ id, moduleId: null, label }));

/** Ponto de partida do editor. Preço zero = "sob consulta" até o dono definir. */
export const DEFAULT_FIT_CATALOG = {
  version: 1,
  yearlyDiscount: 0,
  rows,
  plans: [{
    id: 'basico', name: 'FightGrowth', audience: 'Academias de artes marciais.', monthlyPrice: 0, setupPrice: 0,
    setupNote: 'Sob consulta.', popular: true, items: Object.fromEntries(rows.map((r) => [r.id, true])),
  }],
  addons: [],
};

export function createFitCatalog({ fitflowPool, requireAdmin, ready }) {
  const readRow = async () => (await fitflowPool.query('SELECT * FROM fit_plan_catalog WHERE id = 1')).rows[0] ?? null;

  const state = (row) => ({
    draft: row?.draft ?? row?.published ?? DEFAULT_FIT_CATALOG,
    published: row?.published ?? null,
    publishedAt: row?.published_at ? new Date(row.published_at).toISOString() : null,
    publishedBy: row?.published_by ?? null,
    updatedAt: row?.updated_at ? new Date(row.updated_at).toISOString() : null,
  });

  async function admit(req) {
    const admin = await requireAdmin(req);
    await ready();
    return admin;
  }

  return {
    queries: {
      'fit:adminGetPlanCatalog': async (req) => {
        await admit(req);
        return state(await readRow());
      },
    },
    mutations: {
      'fit:adminPublishPlanCatalog': async (req, args = {}) => {
        const admin = await admit(req);
        const current = args.catalog === undefined ? await readRow() : null;
        const catalog = cleanPlanCatalogInput(args.catalog ?? current?.draft ?? current?.published ?? DEFAULT_FIT_CATALOG);
        await fitflowPool.query(
          `INSERT INTO fit_plan_catalog (id, draft, published, published_at, published_by, updated_at)
           VALUES (1, $1::jsonb, $1::jsonb, NOW(), $2, NOW())
           ON CONFLICT (id) DO UPDATE SET draft = EXCLUDED.draft, published = EXCLUDED.published,
             published_at = NOW(), published_by = EXCLUDED.published_by, updated_at = NOW()`,
          [JSON.stringify(catalog), admin.email ?? null],
        );
        return state(await readRow());
      },
    },
  };
}
