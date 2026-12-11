// ============================================================
// alinhamento_mapas_mentais_routes.js — Triforce: 🧠 Mapas Mentais
//   Mesmo formato do FGA OS (fga_mind_maps: { title, description, data: { nodes, edges, … } }), mas por usuário
//   (aln_mind_maps, banco do Triforce). O editor do FGA OS é reaproveitado com o prefixo "aln_mind_maps:".
//   Importação: copia mapas do FGA OS (pool global) — os do próprio usuário, ou todos se ele for admin —
//   remapeando os vínculos entre mapas para os novos ids e sem duplicar o que já foi importado.
// ============================================================
import { createMapWorkspace, mindMapWorkspaceSchema } from '../mindmaps/workspace.js';
import { pool } from '../db.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex, isTrackerAdmin } from './convex_emu_core.js';
import { requireOwner, httpError } from './alinhamento_routes.js';

const workspace = createMapWorkspace(alinhamentoPool);
const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const schemaReady = (async () => {
  try {
    await alinhamentoPool.query(`
      CREATE TABLE IF NOT EXISTS aln_mind_maps (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        title TEXT NOT NULL,
        description TEXT,
        data JSONB NOT NULL DEFAULT '{"nodes":[],"edges":[]}'::jsonb,
        origem_fga_id UUID,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_mind_maps_owner ON aln_mind_maps(owner_email, updated_at DESC);
      CREATE UNIQUE INDEX IF NOT EXISTS uq_aln_mind_maps_origem ON aln_mind_maps(owner_email, origem_fga_id) WHERE origem_fga_id IS NOT NULL;
    `);
    await alinhamentoPool.query(mindMapWorkspaceSchema);
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar Mapas Mentais:', err.message);
  }
})();

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

function assertId(id) {
  if (!id || !UUID.test(String(id))) throw httpError('ID do mapa é obrigatório.');
  return String(id);
}

// Mapas do FGA OS visíveis para o usuário: os que ele criou; admin vê todos.
async function mapasFga(owner) {
  const admin = await isTrackerAdmin(owner).catch(() => false);
  const r = await pool
    .query(
      `SELECT id, title, description, data, created_by, updated_at FROM fga_mind_maps
        ${admin ? '' : 'WHERE created_by = $1'} ORDER BY updated_at DESC`,
      admin ? [] : [owner]
    )
    .catch(() => ({ rows: [] }));
  return r.rows;
}

export const alinhamentoMapasMentaisQueries = {
  'aln_mind_maps:versions': async (req,args) => workspace.versions(await dono(req),{...args,mapId:assertId(args?.mapId)}),
  'aln_mind_maps:version': async (req,args) => workspace.version(await dono(req),{...args,mapId:assertId(args?.mapId)}),
  'aln_mind_maps:list': async (req, args = {}) => {
    const owner = await dono(req);
    const projection = args.summary ? "data->>'folder' AS folder,jsonb_array_length(data->'nodes') AS node_count" : 'data';
    const rows = await q(
      `SELECT id,title,description,revision,${projection},owner_email AS created_by,origem_fga_id,created_at,updated_at FROM aln_mind_maps WHERE owner_email=$1 AND ($2='' OR title ILIKE '%'||$2||'%' OR data::text ILIKE '%'||$2||'%') ORDER BY updated_at DESC`,
      [owner, String(args.search || '').slice(0,200)]
    );
    return rows.map((r) => toConvex(r));
  },

  'aln_mind_maps:get': async (req, args) => {
    const owner = await dono(req);
    const rows = await q(
      `SELECT id, title, description, data, revision, owner_email AS created_by, origem_fga_id, created_at, updated_at
         FROM aln_mind_maps WHERE id = $1 AND owner_email = $2`,
      [assertId(args?.mapId), owner]
    );
    if (!rows[0]) throw httpError('Mapa mental não encontrado.', 404);
    return toConvex(rows[0]);
  },

  // Mapas do FGA OS que ainda podem ser importados.
  'aln_mind_maps:fgaDisponiveis': async (req) => {
    const owner = await dono(req);
    const [fga, ja] = await Promise.all([
      mapasFga(owner),
      q('SELECT origem_fga_id FROM aln_mind_maps WHERE owner_email = $1 AND origem_fga_id IS NOT NULL', [owner]),
    ]);
    const importados = new Set(ja.map((r) => r.origem_fga_id));
    return fga.map((m) => ({
      _id: m.id,
      title: m.title,
      description: m.description,
      nos: Array.isArray(m.data?.nodes) ? m.data.nodes.length : 0,
      updatedAt: m.updated_at,
      importado: importados.has(m.id),
    }));
  },
};

export const alinhamentoMapasMentaisMutations = {
  'aln_mind_maps:createOpportunity': async (req,args) => workspace.opportunity(await dono(req),{...args,mapId:assertId(args?.mapId)}),
  'aln_mind_maps:create': async (req, args) => {
    const owner = await dono(req);
    const title = String(args?.title || '').trim();
    if (!title) throw httpError('Título é obrigatório.');
    const initialData =
      args?.data && typeof args.data === 'object'
        ? args.data
        : { nodes: [{ id: 'root', text: title, x: 0, y: 0, color: '#8B5CF6', isRoot: true }], edges: [] };
    const rows = await q(
      `INSERT INTO aln_mind_maps (owner_email, title, description, data) VALUES ($1, $2, $3, $4::jsonb)
       RETURNING id, title, description, data, owner_email AS created_by, created_at, updated_at`,
      [
        owner,
        title,
        args?.description || null,
        JSON.stringify(initialData),
      ]
    );
    return toConvex(rows[0]);
  },

  'aln_mind_maps:update': async (req,args) => toConvex(await workspace.update(await dono(req),{...args,mapId:assertId(args?.mapId)})),

  'aln_mind_maps:remove': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM aln_mind_maps WHERE id = $1 AND owner_email = $2', [assertId(args?.mapId), owner]);
    return true;
  },

  // { ids?: [fgaId] } — sem ids, importa todos os disponíveis. Não duplica o que já foi importado.
  'aln_mind_maps:importarFga': async (req, args) => {
    const owner = await dono(req);
    const fga = await mapasFga(owner);
    const pedidos = Array.isArray(args?.ids) && args.ids.length ? new Set(args.ids.map(String)) : null;
    const existentes = await q(
      'SELECT id, origem_fga_id FROM aln_mind_maps WHERE owner_email = $1 AND origem_fga_id IS NOT NULL',
      [owner]
    );
    // Mapa fgaId → id no Triforce (inclui importações anteriores, para religar os vínculos).
    const novoId = new Map(existentes.map((r) => [r.origem_fga_id, r.id]));
    const alvo = fga.filter((m) => (!pedidos || pedidos.has(m.id)) && !novoId.has(m.id));
    const criados = [];
    for (const m of alvo) {
      const r = await q(
        `INSERT INTO aln_mind_maps (owner_email, title, description, data, origem_fga_id, created_at, updated_at)
         VALUES ($1, $2, $3, $4::jsonb, $5, NOW(), NOW())
         ON CONFLICT DO NOTHING RETURNING id`,
        [owner, m.title, m.description, JSON.stringify(m.data || { nodes: [], edges: [] }), m.id]
      );
      if (r[0]) {
        novoId.set(m.id, r[0].id);
        criados.push(r[0].id);
      }
    }
    // Vínculos entre mapas: troca os ids do FGA OS pelos ids novos dentro do JSON dos mapas importados.
    if (criados.length && novoId.size) {
      const rows = await q('SELECT id, data FROM aln_mind_maps WHERE owner_email = $1 AND origem_fga_id IS NOT NULL', [owner]);
      for (const row of rows) {
        let s = JSON.stringify(row.data);
        let mudou = false;
        for (const [antigo, novo] of novoId) {
          if (s.includes(antigo)) {
            s = s.split(antigo).join(novo);
            mudou = true;
          }
        }
        if (mudou) await q('UPDATE aln_mind_maps SET data = $1::jsonb WHERE id = $2', [s, row.id]);
      }
    }
    return { importados: criados.length, ignorados: fga.length - alvo.length };
  },
};
