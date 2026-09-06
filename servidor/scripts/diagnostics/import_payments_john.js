import pg from 'pg';
import dotenv from 'dotenv';
import fs from 'fs';
import readline from 'readline';
import crypto from 'crypto';

dotenv.config({ path: new URL('../../.env', import.meta.url).pathname });

const { Pool } = pg;

const BACKUP_DIR = '/home/dass/Desktop/fgaos/backup';
const OUTPUT_LOG = '/home/dass/Desktop/fgaos/servidor/scratch/import_payments_log.txt';
const JOHN_CTID = 'jd72a3w8bekb1q1dk6x22e910s86ks59';
const JOHN_EMAIL = 'herisonchess@gmail.com';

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
    return { organization_id: res2.rows[0].id, org_name: res2.rows[0].name };
  }
  return res.rows[0];
}

async function main() {
  fs.writeFileSync(OUTPUT_LOG, '');
  log('========== INÍCIO DA IMPORTAÇÃO DE FATURAS ==========');

  try {
    // 1. Encontrar a Organização do John
    log('1. Buscando organização do John...');
    const john = await findJohnOrganization();
    if (!john) {
      log('   ERRO: Não encontrei John ou sua organização no banco.');
      return;
    }
    const orgId = john.organization_id;
    log(`   Organização: ${john.org_name} (id: ${orgId})`);

    // 2. Carregar Membros do Backup
    log('2. Carregando membros do backup...');
    const backupMembers = await readBackupTable('members');
    const johnBackupMembers = backupMembers.filter(m => m.ctId === JOHN_CTID);
    log(`   Membros do John no backup: ${johnBackupMembers.length}`);

    // 3. Carregar Membros do Postgres
    log('3. Buscando membros no Postgres...');
    const pgMembersRes = await pool.query(
      'SELECT id, name, LOWER(email) as email, phone FROM members WHERE organization_id = $1',
      [orgId]
    );
    const pgMembers = pgMembersRes.rows;
    log(`   Membros no Postgres: ${pgMembers.length}`);

    // 4. Criar Mapeamento de IDs (ConvexMemberId -> PostgresMemberId)
    log('4. Mapeando membros do backup para o Postgres...');
    const mapConvexIdToPostgresId = new Map();
    let mappedCount = 0;

    for (const bm of johnBackupMembers) {
      const email = bm.email ? bm.email.toLowerCase().trim() : null;
      const name = bm.name ? bm.name.toLowerCase().trim() : '';
      const phone = bm.phone ? bm.phone.replace(/\D/g, '').slice(-11) : null;

      let match = null;

      // Match por Email
      if (email) {
        match = pgMembers.find(pm => pm.email === email);
      }

      // Match por Nome (caso não tenha e-mail ou não deu match por e-mail)
      if (!match && name) {
        match = pgMembers.find(pm => pm.name.toLowerCase().trim() === name);
      }

      // Match por Telefone (último recurso)
      if (!match && phone) {
        match = pgMembers.find(pm => pm.phone && pm.phone.replace(/\D/g, '').slice(-11) === phone);
      }

      if (match) {
        mapConvexIdToPostgresId.set(bm._id, match.id);
        mappedCount++;
      } else {
        log(`   [AVISO] Membro do backup não localizado no Postgres: "${bm.name}" (ID: ${bm._id})`);
      }
    }
    log(`   Membros mapeados com sucesso: ${mappedCount} de ${johnBackupMembers.length}`);

    // 5. Carregar Pagamentos do Backup
    log('5. Carregando faturas do backup...');
    const backupPayments = await readBackupTable('payments');
    const johnBackupPayments = backupPayments.filter(p => p.ctId === JOHN_CTID);
    log(`   Faturas do John no backup: ${johnBackupPayments.length}`);

    // 6. Carregar Pagamentos Existentes no Postgres para Evitar Duplicados
    log('6. Carregando faturas existentes do Postgres...');
    const pgPaymentsRes = await pool.query(
      'SELECT id, member_id, reference_month, type, expected_amount, due_date FROM payments WHERE organization_id = $1',
      [orgId]
    );
    
    const existingKeys = new Set();
    for (const row of pgPaymentsRes.rows) {
      const dateStr = new Date(row.due_date).toISOString().split('T')[0];
      const key = `${row.member_id}:${row.reference_month}:${row.type}:${row.expected_amount}:${dateStr}`;
      existingKeys.add(key);
    }
    log(`   Faturas existentes no Postgres: ${pgPaymentsRes.rows.length}`);

    // 7. Importar Pagamentos
    log('7. Importando faturas...');
    let created = 0, skipped = 0, errors = 0;

    for (let i = 0; i < johnBackupPayments.length; i++) {
      const p = johnBackupPayments[i];
      const convexMemberId = p.memberId || p.studentId;

      if (!convexMemberId) {
        skipped++;
        log(`   [SKIP ${i + 1}/${johnBackupPayments.length}] Fatura ${p._id} sem memberId/studentId.`);
        continue;
      }

      const postgresMemberId = mapConvexIdToPostgresId.get(convexMemberId);
      if (!postgresMemberId) {
        skipped++;
        log(`   [SKIP ${i + 1}/${johnBackupPayments.length}] Aluno do backup (ID: ${convexMemberId}) não correspondido no Postgres. Fatura: ${p._id}`);
        continue;
      }

      // Sanitizar referenceMonth para no máximo 7 caracteres (ex: "2026-05-23" -> "2026-05")
      let referenceMonth = p.referenceMonth;
      if (typeof referenceMonth === 'string') {
        referenceMonth = referenceMonth.trim();
        if (referenceMonth.length > 7) {
          referenceMonth = referenceMonth.slice(0, 7);
        }
      } else {
        referenceMonth = p.dueDate ? p.dueDate.slice(0, 7) : new Date().toISOString().slice(0, 7);
      }

      const expectedAmountCents = Math.round(p.expectedAmount * 100);
      const paidAmountCents = Math.round((p.paidAmount || 0) * 100);
      const dueDateStr = p.dueDate; // Formato YYYY-MM-DD

      // Chave de duplicidade
      const key = `${postgresMemberId}:${referenceMonth}:${p.type}:${expectedAmountCents}:${dueDateStr}`;

      if (existingKeys.has(key)) {
        skipped++;
        log(`   [SKIP ${i + 1}/${johnBackupPayments.length}] Fatura duplicada (Aluno: ${postgresMemberId}, Referência: ${referenceMonth}, Valor: R$ ${p.expectedAmount})`);
        continue;
      }

      try {
        const paymentUuid = crypto.randomUUID();
        const dueDate = new Date(`${dueDateStr}T12:00:00Z`); // Garante o dia correto
        const paidAt = p.paidAt ? new Date(p.paidAt) : null;
        const createdAt = parseTimestamp(p.createdAt || p._creationTime);
        const updatedAt = parseTimestamp(p.updatedAt || p._creationTime);

        const values = [
          paymentUuid,
          orgId,
          postgresMemberId,
          referenceMonth,
          p.type || 'monthly',
          expectedAmountCents,
          paidAmountCents,
          dueDate,
          paidAt,
          p.paymentMethod || null,
          p.status || 'pending',
          p.mercadopagoPaymentId || null,
          p.mercadopagoQrCode || null,
          p.mercadopagoQrCodeBase64 || null,
          p.mercadopagoTicketUrl || null,
          p.notes || null,
          createdAt,
          updatedAt
        ];

        await pool.query(
          `INSERT INTO payments
           (id, organization_id, member_id, reference_month, type, expected_amount, paid_amount,
            due_date, paid_at, payment_method, status, mercadopago_payment_id, mercadopago_qr_code,
            mercadopago_qr_code_base64, mercadopago_ticket_url, notes, created_at, updated_at)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18)`,
          values
        );

        existingKeys.add(key);
        created++;
        log(`   [OK ${i + 1}/${johnBackupPayments.length}] Fatura criada para Aluno ID: ${postgresMemberId} (Mês: ${referenceMonth}, Vencimento: ${dueDateStr})`);
      } catch (err) {
        errors++;
        log(`   [ERRO ${i + 1}/${johnBackupPayments.length}] Erro ao inserir fatura ${p._id}: ${err.message}`);
      }
    }

    log('');
    log('========== RESUMO GERAL ==========');
    log(`Total de faturas no backup do John: ${johnBackupPayments.length}`);
    log(`Importadas com sucesso:             ${created}`);
    log(`Puladas (duplicadas/não pareadas):  ${skipped}`);
    log(`Com erro na inserção:              ${errors}`);
    log(`Log completo salvo em:              ${OUTPUT_LOG}`);

  } catch (err) {
    log('ERRO FATAL: ' + err.message);
    log(err.stack);
  } finally {
    await pool.end();
  }
}

main().catch(e => log('UNCAUGHT: ' + e.message));
