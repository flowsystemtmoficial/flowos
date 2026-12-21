// ============================================================
// db_auto.js — Pool de Conexão PostgreSQL para o AutoFlow
// FlowOS — Servidor TCP J16
// ============================================================
import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const { Pool } = pg;

// Só neste pool: NUMERIC (1700) vira número e DATE (1082) fica 'AAAA-MM-DD',
// que é o formato que o app espera. Os outros pools seguem o padrão do driver.
const types = {
  getTypeParser(oid, format) {
    if (oid === 1700) return (value) => Number(value);
    if (oid === 1082) return (value) => value;
    return pg.types.getTypeParser(oid, format);
  },
};

// Pool de conexão com o db_autoflow
const autoPool = new Pool({
  types,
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
