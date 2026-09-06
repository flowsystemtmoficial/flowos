import pg from 'pg';
import dotenv from 'dotenv';
import fs from 'fs';
import readline from 'readline';

dotenv.config({ path: new URL('../../.env', import.meta.url).pathname });

const { Pool } = pg;

const BACKUP_MEMBERS = '/home/dass/Desktop/fgaos/backup/members/documents.jsonl';
const JOHN_CTID = 'jd72a3w8bekb1q1dk6x22e910s86ks59';
const JOHN_EMAIL = 'herisonchess@gmail.com';
const OUTPUT_LOG = '/home/dass/Desktop/fgaos/servidor/scratch/import_members_log.txt';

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

function parseBirthDate(bd) {
  if (!bd || typeof bd !== 'string' || bd.trim() === '') return null;
  try {
    let clean = bd.trim().replace(/\//g, '-');
    const parts = clean.split('-');
    if (parts.length === 3) {
      if (parts[0].length === 4) {
      } else if (parts[2].length === 4) {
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

function parseCreatedAt(ts) {
  if (!ts) return new Date();
  try {
    const d = new Date(typeof ts === 'number' ? ts : Number(ts));
    if (!isNaN(d.getTime())) return d;
  } catch (e) {}
  return new Date();
}

async function loadBackupMembers() {
  const members = [];
  const fileStream = fs.createReadStream(BACKUP_MEMBERS);
  const rl = readline.createInterface({ input: fileStream, crlfDelay: Infinity });
  for await (const line of rl) {
    if (!line.trim()) continue;
    try {
      const obj = JSON.parse(line);
      if (obj.ctId === JOHN_CTID) {
        members.push(obj);
      }
    } catch (e) {}
  }
  return members;
}

async function findJohnOrganization() {
  const res = await pool.query(
    `SELECT u.id as user_id, u.name, u.email, u.role, u.organization_id,
            o.name as org_name, o.slug, o.ct_code
     FROM users u
     LEFT JOIN organizations o ON o.id = u.organization_id
     WHERE u.email ILIKE $1 OR u.name ILIKE $2
     LIMIT 1`,
    [JOHN_EMAIL, '%John Herison%']
  );
  if (res.rows.length === 0) {
    const res2 = await pool.query(
      `SELECT id, name, slug, owner_name, ct_code FROM organizations
       WHERE owner_name ILIKE '%John%' OR owner_name ILIKE '%Herison%' OR name ILIKE '%John%'
       LIMIT 1`
    );
    if (res2.rows.length === 0) return null;
    return { organization_id: res2.rows[0].id, org_name: res2.rows[0].name, org: res2.rows[0] };
  }
  return { ...res.rows[0], org: res.rows[0] };
}

async function getPlanMap(orgId, backupMembers) {
  const plans = await pool.query(
    'SELECT id, name FROM fit_plans WHERE organization_id = $1',
    [orgId]
  );
  const planIdsBackup = [...new Set(backupMembers.filter(m => m.planId).map(m => m.planId))];
  const plansTable = await readBackupTable('plans');
  const backupPlans = plansTable.filter(p => planIdsBackup.includes(p._id));
  const map = new Map();
  for (const bp of backupPlans) {
    const match = plans.rows.find(p => p.name.toLowerCase().trim() === (bp.name || '').toLowerCase().trim());
    if (match) map.set(bp._id, match.id);
  }
  if (plans.rows.length > 0 && map.size === 0) {
    const defaultPlan = plans.rows[0];
    planIdsBackup.forEach(pid => map.set(pid, defaultPlan.id));
  }
  return map;
}

async function getCategoryMap(orgId, backupMembers) {
  const cats = await pool.query(
    'SELECT id, name FROM categories WHERE organization_id = $1',
    [orgId]
  );
  const catIdsBackup = [...new Set(backupMembers.filter(m => m.categoryId).map(m => m.categoryId))];
  const catsTable = await readBackupTable('categories');
  const backupCats = catsTable.filter(c => catIdsBackup.includes(c._id));
  const map = new Map();
  for (const bc of backupCats) {
    const match = cats.rows.find(c => c.name.toLowerCase().trim() === (bc.name || '').toLowerCase().trim());
    if (match) map.set(bc._id, match.id);
  }
  return map;
}

async function readBackupTable(name) {
  const path = `/home/dass/Desktop/fgaos/backup/${name}/documents.jsonl`;
  const rows = [];
  if (!fs.existsSync(path)) return rows;
  const fileStream = fs.createReadStream(path);
  const rl = readline.createInterface({ input: fileStream, crlfDelay: Infinity });
  for await (const line of rl) {
    if (!line.trim()) continue;
    try { rows.push(JSON.parse(line)); } catch (e) {}
  }
  return rows;
}

async function importMember(m, orgId, planMap, categoryMap, existingEmails, existingPhones, existingNames) {
  const name = (m.name || '').trim();
  if (!name) return { status: 'skipped', reason: 'sem nome' };

  const email = (m.email || '').trim().toLowerCase() || null;
  const phone = (m.phone || '').replace(/\D/g, '').slice(-11) || null;

  if (email && existingEmails.has(email)) {
    return { status: 'skipped', reason: 'email duplicado', email };
  }

  const planId = m.planId && planMap.has(m.planId) ? planMap.get(m.planId) : null;
  const categoryId = m.categoryId && categoryMap.has(m.categoryId) ? categoryMap.get(m.categoryId) : null;

  const birthDate = parseBirthDate(m.birthDate);
  const createdAt = parseCreatedAt(m.createdAt);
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

  const values = [
    orgId,
    name,
    email,
    phone || null,
    m.cpf ? m.cpf.replace(/\D/g, '').slice(0, 14) : null,
    birthDate,
    createdAt,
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
  ];

  const res = await pool.query(
    `INSERT INTO members
     (organization_id, name, email, phone, cpf, birth_date, enrollment_date, status,
      plan_id, category_id, photo_url, notes, roles, monthly_amount, discount_amount,
      final_amount, due_day, payment_status)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18)
     RETURNING id, name`,
    values
  );
  return { status: 'created', id: res.rows[0].id, name: res.rows[0].name };
}

async function main() {
  fs.writeFileSync(OUTPUT_LOG, '');
  log('========== INÍCIO DA IMPORTAÇÃO ==========');

  try {
    log('1. Carregando membros do backup...');
    const backupMembers = await loadBackupMembers();
    log(`   Encontrados ${backupMembers.length} membros no ctId do John`);

    log('2. Buscando organização do John...');
    const john = await findJohnOrganization();
    if (!john) {
      log('   ERRO: Não encontrei John no banco. Verifique se o usuário foi criado.');
      return;
    }
    const orgId = john.organization_id;
    log(`   Organização: ${john.org_name || john.org?.name} (id: ${orgId})`);
    log(`   Usuário John: ${john.name} <${john.email}> (user_id: ${john.user_id || 'n/a'})`);

    log('3. Verificando membros existentes...');
    const existing = await pool.query(
      'SELECT LOWER(email) as email, phone, name FROM members WHERE organization_id = $1',
      [orgId]
    );
    const existingEmails = new Set(existing.rows.filter(r => r.email).map(r => r.email));
    const existingPhones = new Set(existing.rows.filter(r => r.phone).map(r => r.phone.replace(/\D/g, '').slice(-11)));
    const existingNames = new Set(existing.rows.map(r => r.name.toLowerCase().trim()));
    log(`   Membros atuais na organização: ${existing.rows.length}`);

    log('4. Mapeando planos e categorias...');
    const planMap = await getPlanMap(orgId, backupMembers);
    const categoryMap = await getCategoryMap(orgId, backupMembers);
    log(`   Planos mapeados: ${planMap.size}`);
    log(`   Categorias mapeadas: ${categoryMap.size}`);

    log('5. Importando membros...');
    let created = 0, skipped = 0, errors = 0;
    for (let i = 0; i < backupMembers.length; i++) {
      const m = backupMembers[i];
      try {
        const result = await importMember(m, orgId, planMap, categoryMap, existingEmails, existingPhones, existingNames);
        if (result.status === 'created') {
          created++;
          if (m.email) existingEmails.add(m.email.toLowerCase());
          log(`   [OK ${i + 1}/${backupMembers.length}] ${result.name}`);
        } else {
          skipped++;
          log(`   [SKIP ${i + 1}/${backupMembers.length}] ${m.name || m._id} → ${result.reason}`);
        }
      } catch (err) {
        errors++;
        log(`   [ERRO ${i + 1}/${backupMembers.length}] ${m.name || m._id} → ${err.message}`);
      }
    }

    log('');
    log('========== RESUMO ==========');
    log(`Total no backup:     ${backupMembers.length}`);
    log(`Criados com sucesso: ${created}`);
    log(`Pulados (existentes):${skipped}`);
    log(`Com erros:           ${errors}`);

    const after = await pool.query(
      'SELECT COUNT(*) as total FROM members WHERE organization_id = $1',
      [orgId]
    );
    log(`Total na organização agora: ${after.rows[0].total}`);
    log('Log completo salvo em: ' + OUTPUT_LOG);

  } catch (err) {
    log('ERRO FATAL: ' + err.message);
    log(err.stack);
  } finally {
    await pool.end();
  }
}

main().catch(e => log('UNCAUGHT: ' + e.message));
