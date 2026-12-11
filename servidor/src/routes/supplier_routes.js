import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest, isTrackerAdmin } from './convex_emu_core.js';

export async function ensureSupplierTable() {
  await pool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"');
  await pool.query(`
    CREATE TABLE IF NOT EXISTS fga_suppliers (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      nome TEXT NOT NULL,
      documento TEXT,
      telefone TEXT,
      email TEXT,
      categoria TEXT,
      endereco TEXT,
      link TEXT,
      frete_fixo NUMERIC(12,2) NOT NULL DEFAULT 0,
      itens JSONB NOT NULL DEFAULT '[]'::jsonb,
      observacoes TEXT,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )
  `);
  await pool.query('ALTER TABLE fga_suppliers ADD COLUMN IF NOT EXISTS link TEXT');
  await pool.query('ALTER TABLE fga_suppliers ADD COLUMN IF NOT EXISTS frete_fixo NUMERIC(12,2) NOT NULL DEFAULT 0');
  await pool.query("ALTER TABLE fga_suppliers ADD COLUMN IF NOT EXISTS itens JSONB NOT NULL DEFAULT '[]'::jsonb");
}

function normalizeItems(raw) {
  if (!Array.isArray(raw)) return [];
  return raw
    .filter((i) => i && String(i.nome || '').trim())
    .slice(0, 100)
    .map((i, idx) => {
      const qtd = Number.parseInt(String(i.quantidade ?? 1), 10);
      return {
        id: String(i.id || `item_${idx + 1}`).slice(0, 60),
        nome: String(i.nome).trim().slice(0, 140),
        preco: Math.max(0, Number(i.preco) || 0),
        quantidade: Number.isFinite(qtd) && qtd > 0 ? qtd : 1,
        link: i.link ? String(i.link).trim().slice(0, 1000) : '',
        imagemUrl: i.imagemUrl ? String(i.imagemUrl).trim().slice(0, 1000) : '',
      };
    });
}

async function requireAdmin(req) {
  const email = await getUserEmailFromRequest(req);
  if (!email || !(await isTrackerAdmin(email))) {
    throw new Error('Não autorizado');
  }
}

export const supplierQueries = {
  'fga_suppliers:list': async (req, args) => {
    await requireAdmin(req);
    const res = await pool.query('SELECT * FROM fga_suppliers ORDER BY nome ASC');
    return res.rows.map((row) => toConvex(row));
  },
};

export const supplierMutations = {
  'fga_suppliers:create': async (req, args) => {
    await requireAdmin(req);
    const { nome, documento, telefone, email, categoria, endereco, link, freteFixo, itens, observacoes } = args || {};
    if (!nome) {
      throw new Error('Nome do fornecedor é obrigatório');
    }
    const frete = Math.max(0, Number(freteFixo) || 0);
    const cleanItems = normalizeItems(itens);
    const res = await pool.query(
      `INSERT INTO fga_suppliers (nome, documento, telefone, email, categoria, endereco, link, frete_fixo, itens, observacoes)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9::jsonb, $10) RETURNING *`,
      [nome, documento || null, telefone || null, email || null, categoria || null, endereco || null, link || null, frete, JSON.stringify(cleanItems), observacoes || null]
    );
    return toConvex(res.rows[0]);
  },

  'fga_suppliers:update': async (req, args) => {
    await requireAdmin(req);
    const { supplierId, nome, documento, telefone, email, categoria, endereco, link, freteFixo, itens, observacoes } = args || {};
    if (!supplierId) throw new Error('ID do fornecedor é obrigatório');
    if (!nome) throw new Error('Nome do fornecedor é obrigatório');
    const frete = Math.max(0, Number(freteFixo) || 0);
    const cleanItems = normalizeItems(itens);
    const res = await pool.query(
      `UPDATE fga_suppliers
       SET nome = $2, documento = $3, telefone = $4, email = $5, categoria = $6, endereco = $7, link = $8, frete_fixo = $9, itens = $10::jsonb, observacoes = $11, updated_at = NOW()
       WHERE id = $1 RETURNING *`,
      [supplierId, nome, documento || null, telefone || null, email || null, categoria || null, endereco || null, link || null, frete, JSON.stringify(cleanItems), observacoes || null]
    );
    if (res.rows.length === 0) throw new Error('Fornecedor não encontrado');
    return toConvex(res.rows[0]);
  },

  'fga_suppliers:delete': async (req, args) => {
    await requireAdmin(req);
    const { supplierId } = args || {};
    if (!supplierId) throw new Error('ID do fornecedor é obrigatório');
    await pool.query('DELETE FROM fga_suppliers WHERE id = $1', [supplierId]);
    return true;
  },
};
