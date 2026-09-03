#!/usr/bin/env node
/**
 * Seed lifecycle + billing inicial para CTs FitFlow conhecidos.
 * Uso: node servidor/scripts/admin/seed_fitflow_ct_lifecycle.js
 */
import pg from 'pg';
import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.join(__dirname, '../../.env') });

const fitflowPool = new pg.Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL,
});

async function upsertOrgLifecycle(slug, patch) {
  const res = await fitflowPool.query(
    'SELECT id, name FROM organizations WHERE slug = $1 OR subdomain = $1 LIMIT 1',
    [slug]
  );
  if (!res.rows[0]) {
    console.warn(`[seed] CT não encontrado: ${slug}`);
    return null;
  }
  const orgId = res.rows[0].id;
  const sets = [];
  const vals = [];
  let i = 1;
  for (const [k, v] of Object.entries(patch)) {
    sets.push(`${k} = $${i++}`);
    vals.push(v);
  }
  vals.push(orgId);
  await fitflowPool.query(
    `UPDATE organizations SET ${sets.join(', ')} WHERE id = $${i}`,
    vals
  );
  console.log(`[seed] ${slug} (${res.rows[0].name}) atualizado.`);
  return orgId;
}

async function clearFgaInvoices(orgId) {
  await fitflowPool.query(
    `DELETE FROM fit_invoices
     WHERE organization_id = $1 AND invoice_type IN ('setup', 'monthly')`,
    [orgId]
  );
}

async function main() {
  await fitflowPool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"');

  const johnId = await upsertOrgLifecycle('ctjhowntopteam', {
    lifecycle_status: 'partnership',
    status: 'active',
    setup_fee_cents: 0,
    contracted_monthly_cents: 0,
    billing_day: null,
    adhesion_paid_at: null,
    lifecycle_notes: 'Contrato de parceria FGA — sem adesão nem mensalidade.',
  });
  if (johnId) await clearFgaInvoices(johnId);

  await upsertOrgLifecycle('lobomauteam', {
    lifecycle_status: 'closed',
    status: 'inactive',
    closed_at: new Date(),
    lifecycle_notes: 'CT encerrado — não distribuir APK nem ativar suporte.',
  });

  // OPEN ITAPIPOCA: org de inscrições do evento, não é CT FGA.
  await upsertOrgLifecycle('opemitapipoca', {
    business_type: 'event',
    lifecycle_status: 'event',
    status: 'active',
    contracted_monthly_cents: 0,
    setup_fee_cents: 0,
    lifecycle_notes: 'Evento OPEN ITAPIPOCA — fora do billing de CTs.',
  });

  // Fallback interno de desenvolvimento — não é CT comercial.
  await upsertOrgLifecycle('padrao', {
    business_type: 'system',
    lifecycle_status: 'system',
    status: 'active',
    contracted_monthly_cents: 0,
    setup_fee_cents: 0,
    lifecycle_notes: 'Organização fallback interna — fora do billing de CTs.',
  });

  console.log('[seed] Concluído.');
  await fitflowPool.end();
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
