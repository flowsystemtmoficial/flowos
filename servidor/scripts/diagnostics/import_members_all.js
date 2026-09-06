import pg from 'pg';
import dotenv from 'dotenv';
import fs from 'fs';
import readline from 'readline';
import crypto from 'crypto';

dotenv.config({ path: new URL('../../.env', import.meta.url).pathname });

const { Pool } = pg;

const BACKUP_DIR = '/home/dass/Desktop/fgaos/backup';
const OUTPUT_LOG = '/home/dass/Desktop/fgaos/servidor/scratch/import_members_all_log.txt';

const pool = new Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL,
  max: 10,
  connectionTimeoutMillis: 10000,
});

function log(msg) {
  const line = `[${new Date().toISOString()}] ${msg}`;
  fs.appendFileSync(OUTPUT_LOG, line + '\n');
  process.stdout.write(line + '\n');
}

function sanitizeSlug(str) {
  return str
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/(^-|-$)+/g, '');
}

function parseBirthDate(bd) {
  if (!bd || typeof bd !== 'string' || bd.trim() === '') return null;
  try {
    let clean = bd.trim().replace(/\//g, '-');
    const parts = clean.split('-');
    if (parts.length === 3) {
      if (parts[0].length === 4) {
        // Formato YYYY-MM-DD
      } else if (parts[2].length === 4) {
        // Formato DD-MM-YYYY
        clean = `${parts[2]}-${parts[1].padStart(2, '0')}-${parts[0].padStart(2, '0')}`;
      }
    }
    const d = new Date(clean);
    if (!isNaN(d.getTime())) {
      return d.toISOString().split('T')[0];
    }
  } catch (e) {}
  return null;
}

function parseTimestamp(ts, fallback = new Date()) {
  if (!ts) return fallback;
  try {
    const d = new Date(typeof ts === 'number' ? ts : Number(ts));
    if (!isNaN(d.getTime())) return d;
  } catch (e) {}
  return fallback;
}

async function readBackupTable(name) {
  const path = `${BACKUP_DIR}/${name}/documents.jsonl`;
  const rows = [];
  if (!fs.existsSync(path)) {
    log(`Aviso: Arquivo de backup não encontrado em ${path}`);
    return rows;
  }
  const fileStream = fs.createReadStream(path);
  const rl = readline.createInterface({ input: fileStream, crlfDelay: Infinity });
  for await (const line of rl) {
    if (!line.trim()) continue;
    try {
      rows.push(JSON.parse(line));
    } catch (e) {
      log(`Erro ao fazer parse da linha no backup ${name}: ${e.message}`);
    }
  }
  return rows;
}

async function main() {
  fs.writeFileSync(OUTPUT_LOG, '');
  log('========== INÍCIO DA IMPORTAÇÃO EM LOTE ==========');

  try {
    log('1. Carregando dados do backup na memória...');
    let ctsBackup = await readBackupTable('cts');
    let plansBackup = await readBackupTable('plans');
    let categoriesBackup = await readBackupTable('categories');
    let backupMembers = await readBackupTable('members');

    // Filtrar dados apenas para a organização do John (Johntopteam)
    const TARGET_CTID = 'jd72a3w8bekb1q1dk6x22e910s86ks59';
    if (TARGET_CTID) {
      log(`   Filtrando dados apenas para o ctId da organização Johntopteam: ${TARGET_CTID}`);
      ctsBackup = ctsBackup.filter(ct => ct._id === TARGET_CTID);
      plansBackup = plansBackup.filter(p => p.ctId === TARGET_CTID);
      categoriesBackup = categoriesBackup.filter(c => c.ctId === TARGET_CTID);
      backupMembers = backupMembers.filter(m => m.ctId === TARGET_CTID);
    }

    log(`   Organizações no backup (filtradas): ${ctsBackup.length}`);
    log(`   Planos no backup (filtrados):        ${plansBackup.length}`);
    log(`   Categorias no backup (filtradas):    ${categoriesBackup.length}`);
    log(`   Membros no backup (filtrados):       ${backupMembers.length}`);

    // Criar mapa de organizações do backup
    const ctsBackupMap = new Map();
    for (const ct of ctsBackup) {
      ctsBackupMap.set(ct._id, ct);
    }

    // Identificar todos os ctIds únicos presentes nos membros
    const ctIdsInMembers = [...new Set(backupMembers.map(m => m.ctId).filter(Boolean))];
    log(`   Total de ctIds distintos referenciados em membros: ${ctIdsInMembers.length}`);

    log('\n2. Mapeando/Criando Organizações no Postgres...');
    const orgMap = new Map(); // convexCtId -> postgresOrgId
    const existingOrgsRes = await pool.query('SELECT id, name, slug, ct_code FROM organizations');
    const existingOrgsByCtCode = new Map();
    for (const row of existingOrgsRes.rows) {
      existingOrgsByCtCode.set(row.ct_code, row.id);
    }

    for (const ctId of ctIdsInMembers) {
      const ctBackup = ctsBackupMap.get(ctId);
      let ctCode, orgName, slug, ownerName, email, phone, createdAt;

      if (ctBackup) {
        ctCode = ctBackup.ctCode || ctId.slice(-12);
        orgName = ctBackup.name || `CT Convex ${ctId.slice(-6)}`;
        slug = ctBackup.subdomain || sanitizeSlug(orgName);
        ownerName = ctBackup.ownerName || null;
        email = ctBackup.email || null;
        phone = ctBackup.phone || null;
        createdAt = parseTimestamp(ctBackup.createdAt);
      } else {
        // CT órfão (membros referenciam um ctId que não está em cts.jsonl)
        ctCode = ctId.slice(-12);
        orgName = `CT Convex ${ctId.slice(-6)}`;
        slug = `ct-convex-${ctId.slice(-12)}`;
        ownerName = 'Convex Imported';
        email = null;
        phone = null;
        createdAt = new Date();
      }

      // Limitar ctCode para 20 caracteres (limite do varchar(20) no prisma)
      if (ctCode.length > 20) {
        ctCode = ctCode.slice(-20);
      }

      if (existingOrgsByCtCode.has(ctCode)) {
        const orgId = existingOrgsByCtCode.get(ctCode);
        orgMap.set(ctId, orgId);
        log(`   [EXISTE] Org: "${orgName}" (ctCode: ${ctCode}) → ID: ${orgId}`);
      } else {
        const orgUuid = crypto.randomUUID();
        let finalSlug = slug;
        
        // Garantir que o slug seja único no Postgres
        const existingSlugsRes = await pool.query('SELECT id FROM organizations WHERE slug = $1', [finalSlug]);
        if (existingSlugsRes.rows.length > 0) {
          finalSlug = `${slug}-${ctId.slice(-4)}`;
        }

        await pool.query(
          `INSERT INTO organizations
           (id, name, slug, owner_name, email, phone, status, ct_code, created_at)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
          [orgUuid, orgName, finalSlug, ownerName, email, phone, 'active', ctCode, createdAt]
        );

        orgMap.set(ctId, orgUuid);
        existingOrgsByCtCode.set(ctCode, orgUuid);
        log(`   [CRIADA] Org: "${orgName}" (ctCode: ${ctCode}, slug: ${finalSlug}) → ID: ${orgUuid}`);
      }
    }

    log('\n3. Mapeando/Criando Planos no Postgres...');
    const planMap = new Map(); // convexPlanId -> postgresPlanId
    const existingPlansRes = await pool.query('SELECT id, organization_id, name FROM fit_plans');
    const existingPlansMap = new Map(); // "orgId:name" -> planId
    for (const row of existingPlansRes.rows) {
      existingPlansMap.set(`${row.organization_id}:${row.name.toLowerCase().trim()}`, row.id);
    }

    for (const bp of plansBackup) {
      const orgId = orgMap.get(bp.ctId);
      if (!orgId) continue;

      const name = (bp.name || '').trim();
      if (!name) continue;

      const key = `${orgId}:${name.toLowerCase()}`;
      if (existingPlansMap.has(key)) {
        const planId = existingPlansMap.get(key);
        planMap.set(bp._id, planId);
      } else {
        const planUuid = crypto.randomUUID();
        const priceCents = typeof bp.amount === 'number' ? Math.round(bp.amount * 100) : 0;
        
        let durationDays = 30;
        if (bp.type === 'daily') durationDays = 1;
        else if (bp.type === 'quarterly') durationDays = 90;
        else if (bp.type === 'semiannual') durationDays = 180;
        else if (bp.type === 'annual') durationDays = 365;

        const active = bp.active !== false;
        const createdAt = parseTimestamp(bp.createdAt);

        await pool.query(
          `INSERT INTO fit_plans
           (id, organization_id, name, price_cents, duration_days, features, active, created_at)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
          [planUuid, orgId, name, priceCents, durationDays, [], active, createdAt]
        );

        planMap.set(bp._id, planUuid);
        existingPlansMap.set(key, planUuid);
        log(`   [CRIADO] Plano: "${name}" para Org ID: ${orgId} → ID: ${planUuid}`);
      }
    }

    log('\n4. Mapeando/Criando Categorias no Postgres...');
    const categoryMap = new Map(); // convexCategoryId -> postgresCategoryId
    const existingCatsRes = await pool.query('SELECT id, organization_id, name FROM categories');
    const existingCatsMap = new Map(); // "orgId:name" -> catId
    for (const row of existingCatsRes.rows) {
      existingCatsMap.set(`${row.organization_id}:${row.name.toLowerCase().trim()}`, row.id);
    }

    for (const bc of categoriesBackup) {
      const orgId = orgMap.get(bc.ctId);
      if (!orgId) continue;

      const name = (bc.name || '').trim();
      if (!name) continue;

      const key = `${orgId}:${name.toLowerCase()}`;
      if (existingCatsMap.has(key)) {
        const catId = existingCatsMap.get(key);
        categoryMap.set(bc._id, catId);
      } else {
        const catUuid = crypto.randomUUID();
        const active = bc.active !== false;
        const createdAt = parseTimestamp(bc.createdAt);

        await pool.query(
          `INSERT INTO categories
           (id, organization_id, name, active, created_at)
           VALUES ($1, $2, $3, $4, $5)`,
          [catUuid, orgId, name, active, createdAt]
        );

        categoryMap.set(bc._id, catUuid);
        existingCatsMap.set(key, catUuid);
        log(`   [CRIADA] Categoria: "${name}" para Org ID: ${orgId} → ID: ${catUuid}`);
      }
    }

    log('\n5. Preparando cache de membros existentes para evitar duplicados por organização...');
    const existingMembersRes = await pool.query('SELECT organization_id, LOWER(email) as email, phone, name FROM members');
    const existingEmailsByOrg = new Map();
    const existingPhonesByOrg = new Map();
    const existingNamesByOrg = new Map();

    for (const row of existingMembersRes.rows) {
      const orgId = row.organization_id;
      if (!existingEmailsByOrg.has(orgId)) {
        existingEmailsByOrg.set(orgId, new Set());
        existingPhonesByOrg.set(orgId, new Set());
        existingNamesByOrg.set(orgId, new Set());
      }
      if (row.email) existingEmailsByOrg.get(orgId).add(row.email.toLowerCase().trim());
      if (row.phone) existingPhonesByOrg.get(orgId).add(row.phone.replace(/\D/g, '').slice(-11));
      if (row.name) existingNamesByOrg.get(orgId).add(row.name.toLowerCase().trim());
    }

    log('\n6. Importando Membros...');
    let created = 0, skipped = 0, errors = 0;

    for (let i = 0; i < backupMembers.length; i++) {
      const m = backupMembers[i];
      const ctId = m.ctId;
      const orgId = orgMap.get(ctId);

      if (!orgId) {
        skipped++;
        log(`   [SKIP ${i + 1}/${backupMembers.length}] ${m.name || m._id} → Sem organização para ctId: ${ctId}`);
        continue;
      }

      const name = (m.name || '').trim();
      if (!name) {
        skipped++;
        log(`   [SKIP ${i + 1}/${backupMembers.length}] Sem nome (id: ${m._id})`);
        continue;
      }

      const email = (m.email || '').trim().toLowerCase() || null;
      const phone = (m.phone || '').replace(/\D/g, '').slice(-11) || null;

      const orgEmails = existingEmailsByOrg.get(orgId) || new Set();
      const orgPhones = existingPhonesByOrg.get(orgId) || new Set();
      const orgNames = existingNamesByOrg.get(orgId) || new Set();

      // Verificar duplicados na mesma organização (por email ou por nome)
      if (email && orgEmails.has(email)) {
        skipped++;
        log(`   [SKIP ${i + 1}/${backupMembers.length}] ${name} → Email duplicado na Org (${email})`);
        continue;
      }

      const nameKey = name.toLowerCase().trim();
      if (orgNames.has(nameKey)) {
        skipped++;
        log(`   [SKIP ${i + 1}/${backupMembers.length}] ${name} → Nome duplicado na Org`);
        continue;
      }

      try {
        const planId = m.planId && planMap.has(m.planId) ? planMap.get(m.planId) : null;
        const categoryId = m.categoryId && categoryMap.has(m.categoryId) ? categoryMap.get(m.categoryId) : null;

        const birthDate = parseBirthDate(m.birthDate);
        const enrollmentDate = parseTimestamp(m.createdAt || m._creationTime);
        const createdAt = parseTimestamp(m.createdAt || m._creationTime);
        const updatedAt = parseTimestamp(m.updatedAt || m._creationTime);

        const roles = Array.isArray(m.roles) && m.roles.length > 0 ? m.roles : ['student'];
        const studentStatus = m.studentStatus || 'active';
        const status = studentStatus === 'active' ? 'active' : (studentStatus || 'active');

        const monthlyAmount = typeof m.monthlyAmount === 'number' ? Math.round(m.monthlyAmount * 100) : null;
        const discountAmount = typeof m.discountAmount === 'number' ? Math.round(m.discountAmount * 100) : null;
        const finalAmount = typeof m.finalAmount === 'number' ? Math.round(m.finalAmount * 100) : null;
        const dueDay = typeof m.dueDay === 'number' ? Math.round(m.dueDay) : null;

        const photoUrl = m.imageStorageId
          ? `https://storage.googleapis.com/convex-backup/${m.imageStorageId}`
          : (m.avatarUrl || null);

        let notes = m.notes || '';
        if (m.guardianName) notes += `\nResponsável: ${m.guardianName}`;
        if (m.guardianPhone) notes += `\nTel Responsável: ${m.guardianPhone}`;
        if (m.cpf) notes += `\nCPF (backup): ${m.cpf}`;
        notes = notes.trim() || null;

        const memberUuid = crypto.randomUUID();

        const values = [
          memberUuid,
          orgId,
          name,
          email,
          phone,
          m.cpf ? m.cpf.replace(/\D/g, '').slice(0, 14) : null,
          birthDate,
          enrollmentDate,
          status,
          planId,
          categoryId,
          photoUrl,
          notes,
          roles,
          monthlyAmount,
          discountAmount,
          finalAmount,
          dueDay,
          m.paymentStatus || 'pending',
          createdAt,
          updatedAt,
        ];

        await pool.query(
          `INSERT INTO members
           (id, organization_id, name, email, phone, cpf, birth_date, enrollment_date, status,
            plan_id, category_id, photo_url, notes, roles, monthly_amount, discount_amount,
            final_amount, due_day, payment_status, created_at, updated_at)
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21)`,
          values
        );

        created++;
        if (email) orgEmails.add(email);
        if (phone) orgPhones.add(phone);
        orgNames.add(name.toLowerCase().trim());

        if (!existingEmailsByOrg.has(orgId)) {
          existingEmailsByOrg.set(orgId, orgEmails);
          existingPhonesByOrg.set(orgId, orgPhones);
          existingNamesByOrg.set(orgId, orgNames);
        }

        log(`   [OK ${i + 1}/${backupMembers.length}] ${name} importado para Org: ${orgId}`);
      } catch (err) {
        errors++;
        log(`   [ERRO ${i + 1}/${backupMembers.length}] Erro ao importar ${name}: ${err.message}`);
      }
    }

    log('\n========== RESUMO GERAL ==========');
    log(`Total de membros no backup: ${backupMembers.length}`);
    log(`Importados com sucesso:     ${created}`);
    log(`Pulados (já existentes):    ${skipped}`);
    log(`Erros durante inserção:     ${errors}`);
    log(`Log detalhado salvo em:     ${OUTPUT_LOG}`);

  } catch (err) {
    log('ERRO FATAL: ' + err.message);
    log(err.stack);
  } finally {
    await pool.end();
  }
}

main().catch(e => log('UNCAUGHT: ' + e.message));
