// ============================================================
// db_financeiro.js — Pool de Conexão PostgreSQL para o Financeiro APP
// FlowOS — Servidor TCP J16
// ============================================================
import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const { Pool } = pg;

// Banco dedicado (db_financeiro) quando FINANCEIRO_DATABASE_URL estiver configurada.
// Enquanto o banco não for provisionado na VPS, cai no db_guardian — as tabelas
// usam prefixo fin_* justamente para permitir migrar depois sem colisão.
const connectionString = process.env.FINANCEIRO_DATABASE_URL || process.env.GUARDIAN_DATABASE_URL;

const financeiroPool = new Pool({
  connectionString,
  max: parseInt(process.env.DB_POOL_MAX || '10'),
  idleTimeoutMillis: parseInt(process.env.DB_POOL_IDLE_TIMEOUT || '30000'),
  connectionTimeoutMillis: parseInt(process.env.DB_POOL_CONNECTION_TIMEOUT || '2000'),
});

financeiroPool.on('error', (err) => {
  console.error('[FinanceiroDB] Unexpected error on idle client:', err.message);
});

if (!process.env.FINANCEIRO_DATABASE_URL) {
  console.warn('[FinanceiroDB] FINANCEIRO_DATABASE_URL ausente — usando GUARDIAN_DATABASE_URL (tabelas fin_*).');
}

export { financeiroPool };
