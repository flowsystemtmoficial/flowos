import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest, isTrackerAdmin } from './convex_emu_core.js';

export async function ensureMindMapsTable() {
  await pool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"');
  await pool.query(`
    CREATE TABLE IF NOT EXISTS fga_mind_maps (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      title TEXT NOT NULL,
      description TEXT,
      data JSONB NOT NULL DEFAULT '{"nodes":[],"edges":[]}'::jsonb,
      created_by TEXT,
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
  return email;
}

export const mindMapQueries = {
  'fga_mind_maps:list': async (req, args) => {
    await requireAdmin(req);
    const res = await pool.query(
      'SELECT id, title, description, data, created_by, created_at, updated_at FROM fga_mind_maps ORDER BY updated_at DESC'
    );
    return res.rows.map((row) => toConvex(row));
  },

  'fga_mind_maps:get': async (req, args) => {
    await requireAdmin(req);
    const { mapId } = args || {};
    if (!mapId) throw new Error('ID do mapa é obrigatório');
    const res = await pool.query('SELECT * FROM fga_mind_maps WHERE id = $1', [mapId]);
    if (res.rows.length === 0) throw new Error('Mapa mental não encontrado');
    return toConvex(res.rows[0]);
  },
};

export const mindMapMutations = {
  'fga_mind_maps:create': async (req, args) => {
    const email = await requireAdmin(req);
    const { title, description } = args || {};
    if (!title || !title.trim()) throw new Error('Título é obrigatório');
    const res = await pool.query(
      `INSERT INTO fga_mind_maps (title, description, data, created_by)
       VALUES ($1, $2, $3, $4) RETURNING *`,
      [
        title.trim(),
        description || null,
        JSON.stringify({
          nodes: [
            { id: 'root', text: title.trim(), x: 0, y: 0, color: '#3B82F6', isRoot: true },
          ],
          edges: [],
        }),
        email,
      ]
    );
    return toConvex(res.rows[0]);
  },

  'fga_mind_maps:update': async (req, args) => {
    await requireAdmin(req);
    const { mapId, title, description, data } = args || {};
    if (!mapId) throw new Error('ID do mapa é obrigatório');
    const res = await pool.query(
      `UPDATE fga_mind_maps
       SET title = COALESCE($2, title),
           description = COALESCE($3, description),
           data = COALESCE($4, data),
           updated_at = NOW()
       WHERE id = $1 RETURNING *`,
      [
        mapId,
        title && title.trim() ? title.trim() : null,
        description === undefined ? null : description,
        data === undefined ? null : JSON.stringify(data),
      ]
    );
    if (res.rows.length === 0) throw new Error('Mapa mental não encontrado');
    return toConvex(res.rows[0]);
  },

  'fga_mind_maps:remove': async (req, args) => {
    await requireAdmin(req);
    const { mapId } = args || {};
    if (!mapId) throw new Error('ID do mapa é obrigatório');
    await pool.query('DELETE FROM fga_mind_maps WHERE id = $1', [mapId]);
    return true;
  },
};
