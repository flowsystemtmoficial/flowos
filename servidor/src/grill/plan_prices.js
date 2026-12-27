// Mensalidade cobrada do GrillFlow: a publicada em Precificação; antes da primeira publicação, ../grill_plans.js.
import { GRILL_PLAN_AMOUNT } from '../grill_plans.js';

export async function currentGrillPrices(grillPool) {
  let published;
  try {
    published = (await grillPool.query('SELECT published FROM grill_plan_catalog WHERE id = 1')).rows[0]?.published;
  } catch (err) {
    // 42P01: a tabela ainda não existe. Outro erro interrompe: cobrança não usa preço antigo às cegas.
    if (err?.code !== '42P01') throw err;
  }
  const price = (id) => {
    const value = Number(published?.plans?.find((p) => p.id === id)?.monthlyPrice);
    return value > 0 ? value : GRILL_PLAN_AMOUNT[id];
  };
  return { basic: price('basic'), premium: price('premium') };
}
