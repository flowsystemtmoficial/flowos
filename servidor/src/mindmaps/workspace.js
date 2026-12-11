import { httpError } from '../routes/alinhamento_routes.js';
import { opportunityValues } from '../business/opportunity-model.js';

export const mindMapWorkspaceSchema = `
 ALTER TABLE aln_mind_maps ADD COLUMN IF NOT EXISTS revision INTEGER NOT NULL DEFAULT 0;
 CREATE TABLE IF NOT EXISTS aln_mind_map_versions (
   map_id UUID NOT NULL REFERENCES aln_mind_maps(id) ON DELETE CASCADE,
   revision INTEGER NOT NULL, data JSONB NOT NULL, created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
   PRIMARY KEY(map_id,revision)
 );`;

export const createMapWorkspace = pool => {
  const transaction = async (owner, id, fn) => {
    const db = await pool.connect();
    try {
      await db.query('BEGIN');
      const row = (await db.query('SELECT * FROM aln_mind_maps WHERE id=$1 AND owner_email=$2 FOR UPDATE', [id, owner])).rows[0];
      if (!row) throw httpError('Mapa mental não encontrado.', 404);
      const result = await fn(db, row);
      await db.query('COMMIT');
      return result;
    } catch (error) { await db.query('ROLLBACK'); throw error; }
    finally { db.release(); }
  };
  const snapshot = async (db, row) => {
    await db.query('INSERT INTO aln_mind_map_versions(map_id,revision,data) VALUES($1,$2,$3) ON CONFLICT DO NOTHING', [row.id, row.revision, JSON.stringify(row.data)]);
    await db.query(`DELETE FROM aln_mind_map_versions WHERE map_id=$1 AND revision NOT IN
      (SELECT revision FROM aln_mind_map_versions WHERE map_id=$1 ORDER BY revision DESC LIMIT 50)`, [row.id]);
  };
  const validateData = data => {
    if (!data || typeof data !== 'object' || !Array.isArray(data.nodes) || !Array.isArray(data.edges) ||
      data.nodes.length > 10000 || data.edges.length > 20000 || JSON.stringify(data).length > 5000000) {
      throw httpError('Mapa inválido ou muito grande.');
    }
    const ids = new Set();
    for (const node of data.nodes) {
      if (!node || typeof node.id !== 'string' || ids.has(node.id)) throw httpError('Identificador de tópico inválido.');
      ids.add(node.id);
    }
    const parents = new Map();
    for (const edge of data.edges) {
      if (!ids.has(edge.from) || !ids.has(edge.to) || edge.from === edge.to || parents.has(edge.to)) throw httpError('Hierarquia inválida.');
      parents.set(edge.to, edge.from);
    }
    for (const id of ids) {
      const seen = new Set([id]); let current = parents.get(id);
      while (current) { if (seen.has(current)) throw httpError('A hierarquia contém um ciclo.'); seen.add(current); current = parents.get(current); }
    }
  };
  const update = (owner, args) => transaction(owner, args.mapId, async (db, row) => {
    if (args.expectedRevision !== undefined && args.expectedRevision !== row.revision) {
      throw httpError('Este mapa mudou em outra sessão. Reabra a versão do servidor para revisar o rascunho.', 409);
    }
    if (args.data !== undefined) {
      validateData(args.data);
      const infra = args.data.tools?.business?.infrastructureId;
      if (infra && !(await db.query('SELECT 1 FROM aln_business_infrastructures WHERE id=$1 AND owner_email=$2', [infra, owner])).rowCount) {
        throw httpError('Infraestrutura indisponível nesta conta.', 403);
      }
      await snapshot(db, row);
    }
    return (await db.query(`UPDATE aln_mind_maps SET title=COALESCE($3,title),description=COALESCE($4,description),
      data=COALESCE($5::jsonb,data),revision=revision+1,updated_at=now() WHERE id=$1 AND owner_email=$2 RETURNING *`,
      [row.id, owner, args.title?.trim() || null, args.description ?? null, args.data === undefined ? null : JSON.stringify(args.data)])).rows[0];
  });
  const versions = async (owner, args) => (await pool.query(`SELECT v.revision,v.created_at FROM aln_mind_map_versions v
    JOIN aln_mind_maps m ON m.id=v.map_id WHERE m.id=$1 AND m.owner_email=$2 ORDER BY v.revision DESC LIMIT 50`, [args.mapId, owner])).rows;
  const version = async (owner, args) => {
    const row = (await pool.query(`SELECT v.data FROM aln_mind_map_versions v JOIN aln_mind_maps m ON m.id=v.map_id
      WHERE m.id=$1 AND m.owner_email=$2 AND v.revision=$3`, [args.mapId, owner, args.revision])).rows[0];
    if (!row) throw httpError('Versão indisponível.', 404);
    return row;
  };
  const opportunity = (owner, args) => transaction(owner, args.mapId, async (db, row) => {
    const node = row.data.nodes.find(n => n.id === args.nodeId);
    const infra = row.data.tools?.business?.infrastructureId;
    if (!node || !infra) throw httpError('Selecione um tópico e vincule a infraestrutura.');
    if (!(await db.query('SELECT 1 FROM aln_business_infrastructures WHERE id=$1 AND owner_email=$2', [infra, owner])).rowCount) throw httpError('Infraestrutura indisponível.', 403);
    const origin = `mindmap:${row.id}:${node.id}`;
    const found = (await db.query('SELECT id FROM aln_business_opportunities WHERE owner_email=$1 AND infrastructure_id=$2 AND origin_key=$3', [owner, infra, origin])).rows[0];
    let id = found?.id;
    if (!id) {
      const values = opportunityValues({title: String(node.text || 'Ideia do mapa').slice(0,160), details: args.details,
        state: 'rascunho', due_date: args.dueDate});
      id = (await db.query(`INSERT INTO aln_business_opportunities(owner_email,infrastructure_id,origin_key,source_snapshot,title,details,due_date)
        VALUES($1,$2,$3,$4,$5,$6,$7) RETURNING id`, [owner, infra, origin,
        JSON.stringify({mapId: row.id, nodeId: node.id, mapTitle: row.title, text: node.text,
          route: `/alinhamento/mapas-mentais/${row.id}`}), values.title, JSON.stringify(values.details), values.due_date])).rows[0].id;
    }
    await snapshot(db, row);
    node.businessOpportunityId = id;
    await db.query('UPDATE aln_mind_maps SET data=$3,revision=revision+1,updated_at=now() WHERE id=$1 AND owner_email=$2', [row.id, owner, JSON.stringify(row.data)]);
    return {id, existing: Boolean(found)};
  });
  return {update, versions, version, opportunity};
};
