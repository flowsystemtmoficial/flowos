// ImobGrowth — converte um lead do CRM de prospecção (gt_leads) em cliente (ig_tenants) com teste grátis.

import { cleanTenantSlug, imobError } from './core.js';
import { ymd } from './billing.js';

export const DEFAULT_TRIAL_DAYS = 7;
const MAX_TRIAL_DAYS = 60;

const cut = (v, n) => (v == null || String(v).trim() === '' ? null : String(v).trim().slice(0, n));

/** Slug a partir do nome; cai em "corretor" se o nome só tiver símbolos ou for curto demais. */
export function slugForLead(name) {
  try {
    return cleanTenantSlug(name);
  } catch {
    return 'corretor';
  }
}

/**
 * [lead] = linha de gt_leads. Idempotente: se já existe cliente com este source_lead_id, devolve ele.
 * Cria o cliente com trial e marca o lead como "cliente". Retorna { tenant, alreadyConverted }.
 */
export async function convertLeadToTenant({ db, lead, adminEmail, trialDays = DEFAULT_TRIAL_DAYS, now = new Date() }) {
  if (!lead) throw imobError('Lead não encontrado.', 404);
  const days = Number.isFinite(Number(trialDays)) ? Math.round(Number(trialDays)) : DEFAULT_TRIAL_DAYS;
  if (days < 0 || days > MAX_TRIAL_DAYS) throw imobError(`O teste grátis deve ter de 0 a ${MAX_TRIAL_DAYS} dias.`);

  const markWon = () =>
    db.query(`UPDATE gt_leads SET status = 'cliente', updated_at = NOW() WHERE id = $1`, [lead.id]);

  const existing = await db.query('SELECT * FROM ig_tenants WHERE source_lead_id = $1 LIMIT 1', [lead.id]);
  if (existing.rows[0]) {
    await markWon();
    return { tenant: existing.rows[0], alreadyConverted: true };
  }

  const name = cut(lead.name, 160);
  if (!name) throw imobError('O lead não tem nome.');
  const trial = new Date(now.getFullYear(), now.getMonth(), now.getDate() + days);
  const base = slugForLead(name).slice(0, 52);

  for (let n = 0; n < 6; n += 1) {
    const slug = n === 0 ? base : `${base}-${n + 1}`;
    try {
      const res = await db.query(
        `INSERT INTO ig_tenants
           (slug, name, owner_name, email, whatsapp, city, trial_ends_at, source_lead_id, created_by)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9) RETURNING *`,
        [
          slug,
          name,
          cut(lead.owner_name, 160),
          cut(lead.email, 255),
          cut(lead.whatsapp || lead.phone, 40),
          cut(lead.city, 120),
          days > 0 ? ymd(trial) : null,
          lead.id,
          adminEmail,
        ],
      );
      await markWon();
      return { tenant: res.rows[0], alreadyConverted: false };
    } catch (err) {
      if (err?.code !== '23505') throw err;
      // Colisão de slug: tenta o próximo sufixo. Colisão de source_lead_id: outra chamada converteu primeiro.
      if (String(err.constraint || err.detail || '').includes('source_lead_id')) {
        const again = await db.query('SELECT * FROM ig_tenants WHERE source_lead_id = $1 LIMIT 1', [lead.id]);
        if (again.rows[0]) {
          await markWon();
          return { tenant: again.rows[0], alreadyConverted: true };
        }
      }
    }
  }
  throw imobError('Não foi possível gerar um endereço (slug) livre. Crie o cliente manualmente.', 409);
}
