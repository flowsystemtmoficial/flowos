import pg from 'pg';
import dotenv from 'dotenv';
import { readFile } from 'node:fs/promises';

dotenv.config();
export const communicationsConfigured = () => Boolean(process.env.COMMUNICATIONS_DATABASE_URL);
export const communicationsPool = new pg.Pool({
  connectionString: process.env.COMMUNICATIONS_DATABASE_URL,
  max: 3, connectionTimeoutMillis: 3000, idleTimeoutMillis: 30000,
});
communicationsPool.on('error', err => console.error('[Comunicação DB]', err.message));
export const communicationsLocks = new pg.Pool({ connectionString:process.env.COMMUNICATIONS_DATABASE_URL,
  max:2,connectionTimeoutMillis:5000,idleTimeoutMillis:30000 });
communicationsLocks.on('error',err => console.error('[Comunicação locks]',err.message));
export const requireCommunications = () => {
  if (!communicationsConfigured()) throw Object.assign(new Error('Módulo de comunicação ainda não configurado.'), { statusCode: 503 });
};
export const migrateCommunications = async () => {
  requireCommunications();
  const sql = await readFile(new URL('../../scripts/migrations/communications.sql', import.meta.url), 'utf8');
  await communicationsPool.query(sql);
  await communicationsPool.query(await readFile(new URL('../../scripts/migrations/instagram.sql',import.meta.url),'utf8'));
};
