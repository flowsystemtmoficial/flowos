// ============================================================
// db_alinhamento.js — Pool de Conexão PostgreSQL para o Alinhamento APP
// FlowOS — Servidor TCP J16
// ============================================================
import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const { Pool } = pg;

// Banco dedicado (db_alinhamento) quando ALINHAMENTO_DATABASE_URL estiver configurada.
// Enquanto o banco não for provisionado na VPS, cai no db_guardian — as tabelas
// usam prefixo aln_* justamente para permitir migrar depois sem colisão.
const connectionString = process.env.ALINHAMENTO_DATABASE_URL || process.env.GUARDIAN_DATABASE_URL;

const alinhamentoPool = new Pool({
  connectionString,
  max: parseInt(process.env.DB_POOL_MAX || '10'),
  idleTimeoutMillis: parseInt(process.env.DB_POOL_IDLE_TIMEOUT || '30000'),
  connectionTimeoutMillis: parseInt(process.env.DB_POOL_CONNECTION_TIMEOUT || '2000'),
});

alinhamentoPool.on('error', (err) => {
  console.error('[AlinhamentoDB] Unexpected error on idle client:', err.message);
});

if (!process.env.ALINHAMENTO_DATABASE_URL) {
  console.warn('[AlinhamentoDB] ALINHAMENTO_DATABASE_URL ausente — usando GUARDIAN_DATABASE_URL (tabelas aln_*).');
}

export { alinhamentoPool };
