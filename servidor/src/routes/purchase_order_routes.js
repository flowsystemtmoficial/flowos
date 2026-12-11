import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest, isTrackerAdmin } from './convex_emu_core.js';

export async function ensurePurchaseOrderTable() {
  await pool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"');
  await pool.query(`
    CREATE TABLE IF NOT EXISTS fga_purchase_orders (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      pedido TEXT NOT NULL,
      solicitante TEXT NOT NULL,
      motivo TEXT NOT NULL,
      produto TEXT NOT NULL,
      aprovado BOOLEAN NOT NULL DEFAULT FALSE,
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

export const purchaseOrderQueries = {
  'fga_purchase_orders:list': async (req, args) => {
    await requireAdmin(req);
    const res = await pool.query('SELECT * FROM fga_purchase_orders ORDER BY created_at DESC');
    return res.rows.map((row) => toConvex(row));
  },
};

export const purchaseOrderMutations = {
  'fga_purchase_orders:create': async (req, args) => {
    await requireAdmin(req);
    const { pedido, solicitante, motivo, produto, aprovado } = args || {};
    if (!pedido || !solicitante || !motivo || !produto) {
      throw new Error('Pedido, solicitante, motivo e produto são obrigatórios');
    }
    const res = await pool.query(
      `INSERT INTO fga_purchase_orders (pedido, solicitante, motivo, produto, aprovado)
       VALUES ($1, $2, $3, $4, $5) RETURNING *`,
      [pedido, solicitante, motivo, produto, !!aprovado]
    );
    return toConvex(res.rows[0]);
  },

  'fga_purchase_orders:setApproved': async (req, args) => {
    await requireAdmin(req);
    const { orderId, aprovado } = args || {};
    if (!orderId) throw new Error('ID da ordem de compra é obrigatório');
    const res = await pool.query(
      `UPDATE fga_purchase_orders SET aprovado = $2, updated_at = NOW() WHERE id = $1 RETURNING *`,
      [orderId, !!aprovado]
    );
    if (res.rows.length === 0) throw new Error('Ordem de compra não encontrada');
    return toConvex(res.rows[0]);
  },
};
