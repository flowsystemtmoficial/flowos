// ============================================================
// db_fitflow.js — Pool de Conexão PostgreSQL para o FitFlow
// FlowOS — Servidor TCP J16
// ============================================================
import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const { Pool } = pg;

// Pool de conexão com o db_fitflow
const fitflowPool = new Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL,
  max: parseInt(process.env.DB_POOL_MAX || '10'),
  idleTimeoutMillis: parseInt(process.env.DB_POOL_IDLE_TIMEOUT || '30000'),
  connectionTimeoutMillis: parseInt(process.env.DB_POOL_CONNECTION_TIMEOUT || '2000'),
});

fitflowPool.on('error', (err) => {
  console.error('[FitflowDB] Unexpected error on idle client:', err.message);
});

fitflowPool.on('connect', () => {
  console.log('[FitflowDB] New connection established to db_fitflow');
});

export { fitflowPool };
