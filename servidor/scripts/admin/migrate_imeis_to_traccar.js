#!/usr/bin/env node
// ============================================================
// migrate_imeis_to_traccar.js — Script de Migração (one-shot)
// FlowOS / SentinelaGPS
// ============================================================
//
// Lê todos os rastreadores do PostgreSQL e registra cada IMEI
// no Traccar via API REST. Executar UMA VEZ após o deploy.
//
// Uso (na VPS):
//   node scripts/migrate_imeis_to_traccar.js
//
// Pré-requisitos:
//   - .env configurado com GUARDIAN_DATABASE_URL e TRACCAR_*
//   - Traccar já rodando (docker compose up -d traccar)
//   - Node.js API rodando (pm2 status server)
// ============================================================

import dotenv from 'dotenv';
import pg from 'pg';

dotenv.config();

const { Pool } = pg;

const pool = new Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL,
});

const TRACCAR_API = process.env.TRACCAR_API_URL || 'http://localhost:8082';
const TRACCAR_USER = process.env.TRACCAR_ADMIN_USER || 'admin';
const TRACCAR_PASS = process.env.TRACCAR_ADMIN_PASS || 'admin';
const AUTH_HEADER = 'Basic ' + Buffer.from(`${TRACCAR_USER}:${TRACCAR_PASS}`).toString('base64');

async function checkTraccarHealth() {
  try {
    const res = await fetch(`${TRACCAR_API}/api/server`);
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    console.log('✅ Traccar API respondendo');
    return true;
  } catch (err) {
    console.error('❌ Traccar não está respondendo:', err.message);
    console.error('   Verifique: docker compose ps traccar');
    return false;
  }
}

async function getExistingTraccarDevices() {
  const res = await fetch(`${TRACCAR_API}/api/devices?all=true`, {
    headers: { Authorization: AUTH_HEADER },
  });
  if (!res.ok) throw new Error(`Erro ao listar devices do Traccar: HTTP ${res.status}`);
  const devices = await res.json();
  // Cria um Map de IMEI → deviceId para lookup rápido
  const map = new Map();
  for (const d of devices) {
    map.set(d.uniqueId, d.id);
  }
  return map;
}

async function registerDevice(imei, name) {
  const res = await fetch(`${TRACCAR_API}/api/devices`, {
    method: 'POST',
    headers: { Authorization: AUTH_HEADER, 'Content-Type': 'application/json' },
    body: JSON.stringify({ name, uniqueId: imei }),
  });
  if (!res.ok) {
    const text = await res.text();
    throw new Error(`HTTP ${res.status}: ${text}`);
  }
  return await res.json();
}

async function main() {
  console.log('');
  console.log('╔══════════════════════════════════════════════════════════╗');
  console.log('║   FlowOS — Migração de IMEIs para o Traccar             ║');
  console.log('╚══════════════════════════════════════════════════════════╝');
  console.log('');
  console.log(`Traccar API: ${TRACCAR_API}`);
  console.log(`PostgreSQL:  ${process.env.GUARDIAN_DATABASE_URL?.replace(/:([^@]+)@/, ':***@')}`);
  console.log('');

  // 1. Verifica saúde do Traccar
  const traccarOk = await checkTraccarHealth();
  if (!traccarOk) process.exit(1);

  // 2. Busca todos os IMEIs do banco
  const { rows: trackers } = await pool.query(`
    SELECT t.imei, t.model, t.manufacturer,
           v.brand, v.model AS v_model, v.plate, v.color
    FROM gt_trackers t
    LEFT JOIN gt_vehicles v ON v.id = t.vehicle_id
    WHERE t.imei IS NOT NULL AND t.imei != ''
    ORDER BY t.created_at ASC
  `);

  console.log(`📋 ${trackers.length} rastreadores encontrados no banco`);
  if (trackers.length === 0) {
    console.log('   Nenhum rastreador para migrar.');
    process.exit(0);
  }

  // 3. Busca devices já registrados no Traccar
  console.log('🔍 Verificando devices já existentes no Traccar...');
  const existingDevices = await getExistingTraccarDevices();
  console.log(`   ${existingDevices.size} devices já registrados no Traccar`);
  console.log('');

  // 4. Registra cada IMEI
  const results = { success: 0, skipped: 0, failed: 0 };

  for (const t of trackers) {
    const deviceName = t.plate
      ? `${t.brand || ''} ${t.v_model || ''} (${t.plate})`.trim()
      : `${t.manufacturer || ''} ${t.model || ''} ${t.imei}`.trim();

    if (existingDevices.has(t.imei)) {
      console.log(`  ⏭️  IMEI ${t.imei} — já registrado (ID: ${existingDevices.get(t.imei)}) → pulando`);
      results.skipped++;
      continue;
    }

    try {
      const device = await registerDevice(t.imei, deviceName);
      console.log(`  ✅ IMEI ${t.imei} registrado no Traccar (ID: ${device.id}) — "${deviceName}"`);
      results.success++;
    } catch (err) {
      console.error(`  ❌ IMEI ${t.imei} FALHOU: ${err.message}`);
      results.failed++;
    }

    // Pequena pausa para não sobrecarregar a API do Traccar
    await new Promise(r => setTimeout(r, 200));
  }

  // 5. Relatório final
  console.log('');
  console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
  console.log('📊 Resultado da migração:');
  console.log(`   ✅ Registrados:  ${results.success}`);
  console.log(`   ⏭️  Já existiam: ${results.skipped}`);
  console.log(`   ❌ Falhas:       ${results.failed}`);
  console.log(`   📋 Total:        ${trackers.length}`);
  console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');

  if (results.failed > 0) {
    console.log('');
    console.log('⚠️  Alguns IMEIs não foram migrados. Verifique os erros acima.');
    process.exit(1);
  }

  console.log('');
  console.log('🎉 Migração concluída com sucesso!');
  console.log('   Os rastreadores se conectarão ao Traccar na porta 5000.');

  await pool.end();
}

main().catch(err => {
  console.error('Erro fatal:', err);
  pool.end();
  process.exit(1);
});
