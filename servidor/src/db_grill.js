// ============================================================
// db_grill.js — Pool de Conexão PostgreSQL para o GrillFlow
// FlowOS — Servidor TCP J16
// ============================================================
import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const { Pool } = pg;

// Pool de conexão com o db_grillflow
const grillPool = new Pool({
  connectionString: process.env.GRILLFLOW_DATABASE_URL,
  max: parseInt(process.env.DB_POOL_MAX || '10'),
  idleTimeoutMillis: parseInt(process.env.DB_POOL_IDLE_TIMEOUT || '30000'),
  connectionTimeoutMillis: parseInt(process.env.DB_POOL_CONNECTION_TIMEOUT || '2000'),
});

grillPool.on('error', (err) => {
  console.error('[GrillDB] Unexpected error on idle client:', err.message);
});

grillPool.on('connect', () => {
  console.log('[GrillDB] New connection established to db_grillflow');
});

export { grillPool };
