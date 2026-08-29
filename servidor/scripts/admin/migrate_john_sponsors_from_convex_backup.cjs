#!/usr/bin/env node
/**
 * Migra patrocinadores e planos do backup Convex (pagina/backup) para o CT John Top Team.
 *
 * Uso (na VPS, com backup em /root/servidor_tcp/../pagina/backup ou via BACKUP_DIR):
 *   node scripts/admin/migrate_john_sponsors_from_convex_backup.cjs
 *   node scripts/admin/migrate_john_sponsors_from_convex_backup.cjs --dry-run
 *
 * Variáveis:
 *   FITFLOW_DATABASE_URL — conexão Postgres (db_fitflow)
 *   BACKUP_DIR — pasta do backup Convex (default: ../../pagina/backup relativo ao repo)
 *   UPLOADS_BASE_URL — default https://api.fgaos.com.br
 */

const fs = require('fs');
const path = require('path');
const { Pool } = require('pg');

require('dotenv').config({ path: path.join(__dirname, '../../.env') });

const ORG_ID = '133cd55a-1590-4884-9dc6-f442e84d54aa';
const CONVEX_CT_ID = 'jd72a3w8bekb1q1dk6x22e910s86ks59';
const UPLOADS_BASE_URL = process.env.UPLOADS_BASE_URL || 'https://api.fgaos.com.br';
const SERVER_ROOT = process.env.FGAOS_SERVER_ROOT || path.join(__dirname, '../..');
const UPLOADS_DIR = path.join(SERVER_ROOT, 'public/uploads');

const dryRun = process.argv.includes('--dry-run');

function resolveBackupDir() {
  if (process.env.BACKUP_DIR) return process.env.BACKUP_DIR;
  const candidates = [
    path.join(SERVER_ROOT, '../pagina/backup'),
    path.join(SERVER_ROOT, 'pagina/backup'),
    path.join(__dirname, '../../../pagina/backup'),
  ];
  for (const dir of candidates) {
    if (fs.existsSync(path.join(dir, 'sponsors/documents.jsonl'))) return dir;
  }
  throw new Error('Backup não encontrado. Defina BACKUP_DIR.');
}

function readJsonl(filePath) {
  return fs
    .readFileSync(filePath, 'utf8')
    .trim()
    .split('\n')
    .filter(Boolean)
    .map((line) => JSON.parse(line));
}

function findStorageFile(storageDir, storageId) {
  if (!storageId) return null;
  const files = fs.readdirSync(storageDir).filter((f) => f.startsWith(`${storageId}.`));
  return files[0] || null;
}

function buildFileUrl(filename) {
  return `${UPLOADS_BASE_URL}/uploads/${filename}`;
}

function sqlStr(value) {
  if (value === null || value === undefined || value === '') return 'NULL';
  return `'${String(value).replace(/'/g, "''")}'`;
}

async function ensureSchema(pool) {
  const statements = [
    `ALTER TABLE sponsors ADD COLUMN IF NOT EXISTS tv_logo_url VARCHAR(512)`,
    `ALTER TABLE sponsors ADD COLUMN IF NOT EXISTS display_order INTEGER NOT NULL DEFAULT 0`,
    `ALTER TABLE sponsors ADD COLUMN IF NOT EXISTS show_on_fight_card BOOLEAN NOT NULL DEFAULT TRUE`,
    `ALTER TABLE sponsor_plans ADD COLUMN IF NOT EXISTS display_order INTEGER NOT NULL DEFAULT 0`,
  ];
  for (const sql of statements) {
    if (dryRun) {
      console.log('[dry-run]', sql);
    } else {
      await pool.query(sql);
    }
  }
}

async function main() {
  const backupDir = resolveBackupDir();
  const storageDir = path.join(backupDir, '_storage');
  const sponsors = readJsonl(path.join(backupDir, 'sponsors/documents.jsonl')).filter(
    (s) => s.ctId === CONVEX_CT_ID
  );
  const plans = readJsonl(path.join(backupDir, 'sponsorPlans/documents.jsonl')).filter(
    (p) => p.ctId === CONVEX_CT_ID
  );

  sponsors.sort((a, b) => (a.order ?? 0) - (b.order ?? 0));
  plans.sort((a, b) => (a.order ?? 0) - (b.order ?? 0));

  console.log(`Backup: ${backupDir}`);
  console.log(`Patrocinadores: ${sponsors.length} | Planos: ${plans.length}`);
  console.log(`Org: ${ORG_ID} | dry-run: ${dryRun}`);

  if (!process.env.FITFLOW_DATABASE_URL) {
    throw new Error('FITFLOW_DATABASE_URL não configurada');
  }

  const pool = new Pool({ connectionString: process.env.FITFLOW_DATABASE_URL });

  try {
    const orgCheck = await pool.query(
      'SELECT id, subdomain FROM organizations WHERE id = $1',
      [ORG_ID]
    );
    if (!orgCheck.rows.length) {
      throw new Error(`Organização ${ORG_ID} não encontrada`);
    }
    console.log(`CT: ${orgCheck.rows[0].subdomain}`);

    await ensureSchema(pool);

    const existingSponsors = await pool.query(
      'SELECT COUNT(*)::int AS count FROM sponsors WHERE organization_id = $1',
      [ORG_ID]
    );
    const existingPlans = await pool.query(
      'SELECT COUNT(*)::int AS count FROM sponsor_plans WHERE organization_id = $1',
      [ORG_ID]
    );

    if (existingSponsors.rows[0].count > 0 || existingPlans.rows[0].count > 0) {
      console.log(
        `Já existem ${existingSponsors.rows[0].count} patrocinadores e ${existingPlans.rows[0].count} planos. Abortando para evitar duplicatas.`
      );
      console.log('Para reexecutar, remova os registros desta org primeiro.');
      return;
    }

    let copied = 0;
    let skipped = 0;
    const storageIds = new Set();

    for (const s of sponsors) {
      if (s.logoStorageId) storageIds.add(s.logoStorageId);
      if (s.tvLogoStorageId) storageIds.add(s.tvLogoStorageId);
    }

    if (!fs.existsSync(UPLOADS_DIR)) {
      fs.mkdirSync(UPLOADS_DIR, { recursive: true });
    }

    for (const storageId of storageIds) {
      const srcFile = findStorageFile(storageDir, storageId);
      if (!srcFile) {
        console.warn(`⚠️  Arquivo não encontrado no backup: ${storageId}`);
        continue;
      }
      const dest = path.join(UPLOADS_DIR, srcFile);
      if (fs.existsSync(dest)) {
        skipped++;
        continue;
      }
      if (dryRun) {
        console.log(`[dry-run] copiar ${srcFile} -> ${dest}`);
      } else {
        fs.copyFileSync(path.join(storageDir, srcFile), dest);
      }
      copied++;
    }
    console.log(`Imagens: ${copied} copiadas, ${skipped} já existiam`);

    for (const plan of plans) {
      const amountCents = Math.round(Number(plan.amount) * 100);
      const benefits = `{${(plan.benefits || [])
        .map((b) => `"${String(b).replace(/"/g, '\\"')}"`)
        .join(',')}}`;

      const sql = `INSERT INTO sponsor_plans (id, organization_id, name, amount, active, benefits, display_order, created_at)
        VALUES (uuid_generate_v4(), '${ORG_ID}', ${sqlStr(plan.name)}, ${amountCents}, ${plan.active !== false}, '${benefits}'::text[], ${Math.round(plan.order ?? 0)}, NOW())`;

      if (dryRun) {
        console.log('[dry-run]', sql);
      } else {
        await pool.query(sql);
        console.log(`✓ Plano: ${plan.name} (R$ ${plan.amount})`);
      }
    }

    for (const s of sponsors) {
      const logoFile = findStorageFile(storageDir, s.logoStorageId);
      const tvFile = s.tvLogoStorageId
        ? findStorageFile(storageDir, s.tvLogoStorageId)
        : null;

      const logoUrl = logoFile ? buildFileUrl(logoFile) : null;
      const tvLogoUrl = tvFile ? buildFileUrl(tvFile) : null;
      const email = s.email?.trim() || null;
      const phone = s.phone?.trim() || null;
      const website = s.website?.trim() || null;

      const sql = `INSERT INTO sponsors (
          id, organization_id, name, email, phone, website,
          logo_url, tv_logo_url, show_on_site, show_on_tv, show_on_fight_card,
          display_order, status, created_at
        ) VALUES (
          uuid_generate_v4(), '${ORG_ID}', ${sqlStr(s.name)}, ${sqlStr(email)}, ${sqlStr(phone)}, ${sqlStr(website)},
          ${sqlStr(logoUrl)}, ${sqlStr(tvLogoUrl)}, ${s.showOnSite !== false}, ${s.showOnTv !== false}, ${s.showOnFightCard !== false},
          ${Math.round(s.order ?? 0)}, ${sqlStr(s.status || 'active')}, NOW()
        )`;

      if (dryRun) {
        console.log('[dry-run]', s.name);
      } else {
        await pool.query(sql);
        console.log(`✓ Patrocinador: ${s.name}`);
      }
    }

    const finalSponsors = dryRun
      ? sponsors.length
      : (await pool.query('SELECT COUNT(*)::int AS count FROM sponsors WHERE organization_id = $1', [ORG_ID])).rows[0].count;
    const finalPlans = dryRun
      ? plans.length
      : (await pool.query('SELECT COUNT(*)::int AS count FROM sponsor_plans WHERE organization_id = $1', [ORG_ID])).rows[0].count;

    console.log('');
    console.log(`Concluído: ${finalSponsors} patrocinadores, ${finalPlans} planos.`);
  } finally {
    await pool.end();
  }
}

main().catch((err) => {
  console.error('Erro:', err.message);
  process.exit(1);
});
