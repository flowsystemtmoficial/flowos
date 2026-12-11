import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest, isTrackerAdmin } from './convex_emu_core.js';

export async function ensureChipTable() {
  await pool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"');
  await pool.query(`
    CREATE TABLE IF NOT EXISTS fga_chips (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      numero TEXT NOT NULL,
      apelido TEXT,
      operadora TEXT NOT NULL DEFAULT 'Vivo',
      status TEXT NOT NULL DEFAULT 'ativo',
      uso TEXT NOT NULL DEFAULT 'whatsapp',
      iccid TEXT,
      dispositivo TEXT,
      titular TEXT,
      plano TEXT,
      valor_recarga NUMERIC(12,2) NOT NULL DEFAULT 0,
      ultima_recarga TEXT,
      proxima_recarga TEXT,
      observacoes TEXT,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )
  `);
}

async function requireAdmin(req) {
  const email = await getUserEmailFromRequest(req);
  if (!email || !(await isTrackerAdmin(email))) {
    throw new Error('Não autorizado');
  }
}

export const chipQueries = {
  'fga_chips:list': async (req) => {
    await requireAdmin(req);
    const res = await pool.query('SELECT * FROM fga_chips ORDER BY created_at DESC');
    return res.rows.map((row) => toConvex(row));
  },
};

export const chipMutations = {
  'fga_chips:create': async (req, args) => {
    await requireAdmin(req);
    const {
      numero,
      apelido,
      operadora,
      status,
      uso,
      iccid,
      dispositivo,
      titular,
      plano,
      valorRecarga,
      ultimaRecarga,
      proximaRecarga,
      observacoes,
    } = args || {};

    if (!numero || !String(numero).trim()) {
      throw new Error('Número do chip é obrigatório');
    }

    const recarga = Math.max(0, Number(valorRecarga) || 0);
    const res = await pool.query(
      `INSERT INTO fga_chips (
        numero, apelido, operadora, status, uso, iccid, dispositivo, titular, plano,
        valor_recarga, ultima_recarga, proxima_recarga, observacoes
      ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) RETURNING *`,
      [
        String(numero).trim(),
        apelido || null,
        operadora || 'Vivo',
        status || 'ativo',
        uso || 'whatsapp',
        iccid || null,
        dispositivo || null,
        titular || null,
        plano || null,
        recarga,
        ultimaRecarga || null,
        proximaRecarga || null,
        observacoes || null,
      ]
    );
    return toConvex(res.rows[0]);
  },

  'fga_chips:update': async (req, args) => {
    await requireAdmin(req);
    const {
      chipId,
      numero,
      apelido,
      operadora,
      status,
      uso,
      iccid,
      dispositivo,
      titular,
      plano,
      valorRecarga,
      ultimaRecarga,
      proximaRecarga,
      observacoes,
    } = args || {};

    if (!chipId) throw new Error('ID do chip é obrigatório');
    if (!numero || !String(numero).trim()) {
      throw new Error('Número do chip é obrigatório');
    }

    const recarga = Math.max(0, Number(valorRecarga) || 0);
    const res = await pool.query(
      `UPDATE fga_chips
       SET numero = $2,
           apelido = $3,
           operadora = $4,
           status = $5,
           uso = $6,
           iccid = $7,
           dispositivo = $8,
           titular = $9,
           plano = $10,
           valor_recarga = $11,
           ultima_recarga = $12,
           proxima_recarga = $13,
           observacoes = $14,
           updated_at = NOW()
       WHERE id = $1 RETURNING *`,
      [
        chipId,
        String(numero).trim(),
        apelido || null,
        operadora || 'Vivo',
        status || 'ativo',
        uso || 'whatsapp',
        iccid || null,
        dispositivo || null,
        titular || null,
        plano || null,
        recarga,
        ultimaRecarga || null,
        proximaRecarga || null,
        observacoes || null,
      ]
    );
    if (res.rows.length === 0) throw new Error('Chip não encontrado');
    return toConvex(res.rows[0]);
  },

  'fga_chips:delete': async (req, args) => {
    await requireAdmin(req);
    const { chipId } = args || {};
    if (!chipId) throw new Error('ID do chip é obrigatório');
    await pool.query('DELETE FROM fga_chips WHERE id = $1', [chipId]);
    return true;
  },
};
