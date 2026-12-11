// ============================================================
// db_auto.js — Pool de Conexão PostgreSQL para o AutoFlow
// FlowOS — Servidor TCP J16
// ============================================================
import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const { Pool } = pg;

// Pool de conexão com o db_autoflow
const autoPool = new Pool({
  connectionString: process.env.AUTOFLOW_DATABASE_URL,
  max: parseInt(process.env.DB_POOL_MAX || '10'),
  idleTimeoutMillis: parseInt(process.env.DB_POOL_IDLE_TIMEOUT || '30000'),
  connectionTimeoutMillis: parseInt(process.env.DB_POOL_CONNECTION_TIMEOUT || '2000'),
});

autoPool.on('error', (err) => {
  console.error('[AutoflowDB] Unexpected error on idle client:', err.message);
});

autoPool.on('connect', () => {
  console.log('[AutoflowDB] New connection established to db_autoflow');
});

export { autoPool };
