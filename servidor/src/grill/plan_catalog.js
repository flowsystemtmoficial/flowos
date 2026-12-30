// Catálogo de planos da ChefGrowth: rascunho no painel; publicado vale no site e na cobrança (./plan_prices.js).
import { cleanPlanCatalogInput } from '../imobgrowth/core.js';
import { GRILL_PLAN_AMOUNT } from '../grill_plans.js';

const rows = [
  ['mesas', 'Mesas e comandas'], ['comanda-rapida', 'Comanda rápida'], ['cardapio', 'Cardápio com categorias e itens'],
  ['caixa', 'Caixa no PDV Windows: abertura e fechamento'], ['balcao', 'Balcão'], ['garcom', 'App do Garçom'], ['gestao', 'Painel de Gestão na web'],
  ['financeiro', 'Financeiro e relatórios'], ['estoque', 'Controle de estoque'], ['fiado', 'Controle de fiado'], ['equipe', 'Equipe por função'],
].map(([id, label]) => ({ id, moduleId: null, label }));
const including = (count) => Object.fromEntries(rows.map((r, i) => [r.id, i < count]));
const plan = (id, name, audience, monthlyPrice, items, popular = false) =>
  ({ id, name, audience, monthlyPrice, setupPrice: 0, setupNote: 'Pagamento por Pix.', popular, items });

/** Ponto de partida do editor: o que o site já mostra hoje. */
export const DEFAULT_GRILL_CATALOG = {
  version: 1,
  yearlyDiscount: 0,
  rows,
  plans: [
    plan('basic', 'Essencial', 'Para começar com salão e caixa.', GRILL_PLAN_AMOUNT.basic, including(5)),
    plan('premium', 'Profissional', 'Para salão, caixa e gestão trabalhando juntos.', GRILL_PLAN_AMOUNT.premium, including(rows.length), true),
  ],
  addons: [],
};

export function createGrillCatalog({ grillPool, requireAdmin, ready }) {
  const readRow = async () => (await grillPool.query('SELECT * FROM grill_plan_catalog WHERE id = 1')).rows[0] ?? null;

  const state = (row) => ({
    draft: row?.draft ?? row?.published ?? DEFAULT_GRILL_CATALOG,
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
      'grill:adminGetPlanCatalog': async (req) => {
        await admit(req);
        return state(await readRow());
      },
    },
    mutations: {
      'grill:adminPublishPlanCatalog': async (req, args = {}) => {
        const admin = await admit(req);
        const current = args.catalog === undefined ? await readRow() : null;
        const catalog = cleanPlanCatalogInput(args.catalog ?? current?.draft ?? current?.published ?? DEFAULT_GRILL_CATALOG);
        const invalid = (message) => Object.assign(new Error(message), { statusCode: 400 });
        // A cobrança usa os planos `basic` e `premium`, só mensal.
        if (!['basic', 'premium'].every((id) => catalog.plans.some((p) => p.id === id && p.monthlyPrice > 0))) {
          throw invalid('Publique os planos "basic" e "premium" com mensalidade maior que zero.');
        }
        if (catalog.yearlyDiscount) throw invalid('O GrillFlow não tem cobrança anual: deixe o desconto anual em 0%.');
        await grillPool.query(
          `INSERT INTO grill_plan_catalog (id, draft, published, published_at, published_by, updated_at)
           VALUES (1, $1::jsonb, $1::jsonb, NOW(), $2, NOW())
           ON CONFLICT (id) DO UPDATE SET draft = EXCLUDED.draft, published = EXCLUDED.published,
             published_at = NOW(), published_by = EXCLUDED.published_by, updated_at = NOW()`,
          [JSON.stringify(catalog), admin.email ?? null],
        );
        return state(await readRow());
      },
    },
    /** Versão publicada para o site (null enquanto nada foi publicado). */
    async publicPlans() {
      await ready();
      const row = await readRow();
      if (!row?.published) return null;
      return { ...row.published, publishedAt: new Date(row.published_at).toISOString() };
    },
  };
}
