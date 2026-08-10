// ============================================================
// db_barber.js — Pool de Conexão PostgreSQL para o BarberFlow
// FlowOS — Servidor TCP J16
// ============================================================
import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const { Pool } = pg;

// Pool de conexão com o db_barberflow
const barberPool = new Pool({
  connectionString: process.env.BARBERFLOW_DATABASE_URL,
  max: parseInt(process.env.DB_POOL_MAX || '10'),
  idleTimeoutMillis: parseInt(process.env.DB_POOL_IDLE_TIMEOUT || '30000'),
  connectionTimeoutMillis: parseInt(process.env.DB_POOL_CONNECTION_TIMEOUT || '2000'),
});

barberPool.on('error', (err) => {
  console.error('[BarberDB] Unexpected error on idle client:', err.message);
});

barberPool.on('connect', () => {
  console.log('[BarberDB] New connection established to db_barberflow');
});

export { barberPool };
