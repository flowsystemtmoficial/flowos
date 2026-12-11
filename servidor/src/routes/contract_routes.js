import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest, isTrackerAdmin } from './convex_emu_core.js';

export async function ensureContractTable() {
  await pool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"');
  await pool.query(`
    CREATE TABLE IF NOT EXISTS fga_contracts (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      titulo TEXT NOT NULL,
      contraparte TEXT NOT NULL,
      valor NUMERIC(12,2),
      data_inicio TIMESTAMPTZ,
      data_vencimento TIMESTAMPTZ,
      status TEXT NOT NULL DEFAULT 'ativo',
      anexo_storage_id TEXT,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )
  `);
}

const VALID_STATUSES = ['ativo', 'expirado', 'encerrado'];

async function requireAdmin(req) {
  const email = await getUserEmailFromRequest(req);
  if (!email || !(await isTrackerAdmin(email))) {
    throw new Error('Não autorizado');
  }
}

function toTimestamp(value) {
  if (value === undefined || value === null || value === '') return null;
  const ms = typeof value === 'number' ? value : Date.parse(value);
  if (Number.isNaN(ms)) return null;
  return new Date(ms).toISOString();
}

export const contractQueries = {
  'fga_contracts:list': async (req, args) => {
    await requireAdmin(req);
    const res = await pool.query('SELECT * FROM fga_contracts ORDER BY data_vencimento ASC NULLS LAST, created_at DESC');
    return res.rows.map((row) => toConvex(row));
  },
};

export const contractMutations = {
  'fga_contracts:create': async (req, args) => {
    await requireAdmin(req);
    const { titulo, contraparte, valor, dataInicio, dataVencimento, status, anexoStorageId } = args || {};
    if (!titulo || !contraparte) {
      throw new Error('Título e contraparte são obrigatórios');
    }
    const resolvedStatus = VALID_STATUSES.includes(status) ? status : 'ativo';
    const res = await pool.query(
      `INSERT INTO fga_contracts (titulo, contraparte, valor, data_inicio, data_vencimento, status, anexo_storage_id)
       VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *`,
      [
        titulo,
        contraparte,
        valor ?? null,
        toTimestamp(dataInicio),
        toTimestamp(dataVencimento),
        resolvedStatus,
        anexoStorageId || null,
      ]
    );
    return toConvex(res.rows[0]);
  },

  'fga_contracts:update': async (req, args) => {
    await requireAdmin(req);
    const { contractId, titulo, contraparte, valor, dataInicio, dataVencimento, status, anexoStorageId } = args || {};
    if (!contractId) throw new Error('ID do contrato é obrigatório');
    if (!titulo || !contraparte) throw new Error('Título e contraparte são obrigatórios');
    const resolvedStatus = VALID_STATUSES.includes(status) ? status : 'ativo';
    const res = await pool.query(
      `UPDATE fga_contracts
       SET titulo = $2, contraparte = $3, valor = $4, data_inicio = $5, data_vencimento = $6,
           status = $7, anexo_storage_id = $8, updated_at = NOW()
       WHERE id = $1 RETURNING *`,
      [
        contractId,
        titulo,
        contraparte,
        valor ?? null,
        toTimestamp(dataInicio),
        toTimestamp(dataVencimento),
        resolvedStatus,
        anexoStorageId || null,
      ]
    );
    if (res.rows.length === 0) throw new Error('Contrato não encontrado');
    return toConvex(res.rows[0]);
  },

  'fga_contracts:delete': async (req, args) => {
    await requireAdmin(req);
    const { contractId } = args || {};
    if (!contractId) throw new Error('ID do contrato é obrigatório');
    await pool.query('DELETE FROM fga_contracts WHERE id = $1', [contractId]);
    return true;
  },
};
