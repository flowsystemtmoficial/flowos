import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest } from './convex_emu_core.js';

function mapLinkRow(row) {
  if (!row) return null;
  return toConvex(row);
}

export async function ensureMarketingLinksSchema() {
  await pool.query(`
    CREATE TABLE IF NOT EXISTS gt_marketing_links (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      title VARCHAR(300) NOT NULL,
      url TEXT NOT NULL,
      category VARCHAR(100),
      notes TEXT,
      created_by VARCHAR(255),
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )
  `);
  await pool.query(`
    CREATE INDEX IF NOT EXISTS idx_gt_marketing_links_created
    ON gt_marketing_links(created_at DESC)
  `);
}

export const marketingLinksQueries = {
  'gt_marketing_links:list': async () => {
    const result = await pool.query(
      `SELECT * FROM gt_marketing_links ORDER BY created_at DESC`
    );
    return result.rows.map(mapLinkRow);
  },
};

export const marketingLinksMutations = {
  'gt_marketing_links:create': async (req, args) => {
    const title = (args.title || '').toString().trim();
    const url = (args.url || '').toString().trim();
    if (!title || !url) throw new Error('Título e URL são obrigatórios.');
    const category = (args.category || '').toString().trim() || null;
    const notes = (args.notes || '').toString().trim() || null;
    const email = (await getUserEmailFromRequest(req)) || 'admin';

    const result = await pool.query(
      `INSERT INTO gt_marketing_links (id, title, url, category, notes, created_by, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, NOW(), NOW())
       RETURNING *`,
      [title, url, category, notes, email]
    );
    return mapLinkRow(result.rows[0]);
  },

  'gt_marketing_links:update': async (req, args) => {
    const id = args.id || args._id;
    if (!id) throw new Error('id é obrigatório.');
    const title = (args.title || '').toString().trim();
    const url = (args.url || '').toString().trim();
    if (!title || !url) throw new Error('Título e URL são obrigatórios.');
    const category = (args.category || '').toString().trim() || null;
    const notes = (args.notes || '').toString().trim() || null;

    const result = await pool.query(
      `UPDATE gt_marketing_links
       SET title = $2, url = $3, category = $4, notes = $5, updated_at = NOW()
       WHERE id = $1
       RETURNING *`,
      [id, title, url, category, notes]
    );
    return mapLinkRow(result.rows[0]);
  },

  'gt_marketing_links:remove': async (req, args) => {
    const id = args.id || args._id;
    if (!id) throw new Error('id é obrigatório.');
    await pool.query(`DELETE FROM gt_marketing_links WHERE id = $1`, [id]);
    return { success: true };
  },
};
