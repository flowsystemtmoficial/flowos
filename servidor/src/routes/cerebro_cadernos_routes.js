// ============================================================
// cerebro_cadernos_routes.js — Segundo Cérebro: Cadernos de notas escritos à mão ✍️
//   Cada caderno tem páginas; cada página guarda os traços em vetor (JSONB) e o tipo de fundo.
// ============================================================
import { cerebroPool } from '../db_cerebro.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError } from './alinhamento_routes.js';
import { normalizarTracos, normalizarFundo } from './cerebro_cadernos_helpers.js';

const schemaReady = (async () => {
  try {
    await cerebroPool.query(`
      CREATE TABLE IF NOT EXISTS cer_cadernos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(160) NOT NULL,
        cor VARCHAR(9) NOT NULL DEFAULT '#8B7CF6',
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_cadernos_owner ON cer_cadernos(owner_email, updated_at DESC);
      CREATE TABLE IF NOT EXISTS cer_caderno_paginas (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        caderno_id UUID NOT NULL REFERENCES cer_cadernos(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        ordem INTEGER NOT NULL DEFAULT 0,
        fundo VARCHAR(16) NOT NULL DEFAULT 'pautado',
        tracos JSONB NOT NULL DEFAULT '[]'::jsonb,
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_caderno_paginas ON cer_caderno_paginas(caderno_id, ordem);
    `);
  } catch (err) {
    console.error('[Cerebro] Erro ao criar cadernos:', err.message);
  }
})();

const UUID = /^[0-9a-f-]{36}$/i;
const q = (sql, params) => cerebroPool.query(sql, params).then((r) => r.rows);

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

function idValido(id) {
  if (!id || !UUID.test(String(id))) throw httpError('Identificador inválido.');
  return String(id);
}

async function cadernoDe(owner, id) {
  const c = (await q('SELECT * FROM cer_cadernos WHERE id = $1 AND owner_email = $2', [idValido(id), owner]))[0];
  if (!c) throw httpError('Caderno não encontrado.', 404);
  return c;
}

export const cerebroCadernosQueries = {
  'cerebro:listCadernos': async (req) => {
    const owner = await dono(req);
    const rows = await q(
      `SELECT c.id, c.titulo, c.cor, c.created_at, c.updated_at,
              (SELECT COUNT(*)::int FROM cer_caderno_paginas p WHERE p.caderno_id = c.id) AS paginas
         FROM cer_cadernos c WHERE c.owner_email = $1 ORDER BY c.updated_at DESC LIMIT 200`,
      [owner]
    );
    return { cadernos: rows.map(toConvex) };
  },

  'cerebro:getCaderno': async (req, args) => {
    const owner = await dono(req);
    const c = await cadernoDe(owner, args?.id);
    const pags = await q(
      `SELECT id, ordem, fundo, tracos, updated_at FROM cer_caderno_paginas
        WHERE caderno_id = $1 AND owner_email = $2 ORDER BY ordem`,
      [c.id, owner]
    );
    return {
      ...toConvex({ id: c.id, titulo: c.titulo, cor: c.cor, created_at: c.created_at, updated_at: c.updated_at }),
      // Os traços ficam como estão (chaves curtas c/w/k/p); toConvex só converte as colunas da página.
      paginas: pags.map((p) => {
        const { tracos, ...resto } = p;
        return { ...toConvex(resto), tracos: tracos || [] };
      }),
    };
  },
};

export const cerebroCadernosMutations = {
  // { id?, titulo, cor? } — novo caderno já nasce com a 1ª página.
  'cerebro:salvarCaderno': async (req, args) => {
    const owner = await dono(req);
    const titulo = String(args?.titulo || '').trim().slice(0, 160);
    if (!titulo) throw httpError('Dê um nome ao caderno.');
    const cor = /^#[0-9a-fA-F]{6}$/.test(String(args?.cor)) ? String(args.cor) : null;
    if (args?.id) {
      const c = await cadernoDe(owner, args.id);
      await q('UPDATE cer_cadernos SET titulo = $1, cor = $2, updated_at = NOW() WHERE id = $3 AND owner_email = $4', [
        titulo,
        cor || c.cor,
        c.id,
        owner,
      ]);
      return { id: c.id };
    }
    const r = await q(
      `INSERT INTO cer_cadernos (owner_email, titulo, cor) VALUES ($1, $2, COALESCE($3, '#8B7CF6')) RETURNING id`,
      [owner, titulo, cor]
    );
    await q(`INSERT INTO cer_caderno_paginas (caderno_id, owner_email, ordem, fundo) VALUES ($1, $2, 0, $3)`, [
      r[0].id,
      owner,
      normalizarFundo(args?.fundo),
    ]);
    return { id: r[0].id };
  },

  'cerebro:excluirCaderno': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM cer_cadernos WHERE id = $1 AND owner_email = $2', [idValido(args?.id), owner]);
    return { success: true };
  },

  // { id?, cadernoId, fundo?, tracos? } — sem id cria página nova no fim; com id atualiza fundo/traços.
  'cerebro:salvarPagina': async (req, args) => {
    const owner = await dono(req);
    const c = await cadernoDe(owner, args?.cadernoId);
    let tracos = null;
    if (args?.tracos !== undefined) {
      try {
        tracos = normalizarTracos(args.tracos);
      } catch (e) {
        throw httpError(e.message);
      }
    }
    if (args?.id) {
      const cur = (
        await q('SELECT id, fundo FROM cer_caderno_paginas WHERE id = $1 AND caderno_id = $2 AND owner_email = $3', [
          idValido(args.id),
          c.id,
          owner,
        ])
      )[0];
      if (!cur) throw httpError('Página não encontrada.', 404);
      await q(
        `UPDATE cer_caderno_paginas SET fundo = $1, tracos = COALESCE($2::jsonb, tracos), updated_at = NOW()
          WHERE id = $3 AND owner_email = $4`,
        [normalizarFundo(args.fundo, cur.fundo), tracos == null ? null : JSON.stringify(tracos), cur.id, owner]
      );
      await q('UPDATE cer_cadernos SET updated_at = NOW() WHERE id = $1', [c.id]);
      return { id: cur.id };
    }
    const r = await q(
      `INSERT INTO cer_caderno_paginas (caderno_id, owner_email, ordem, fundo, tracos)
       VALUES ($1, $2, (SELECT COALESCE(MAX(ordem), -1) + 1 FROM cer_caderno_paginas WHERE caderno_id = $1), $3, $4::jsonb)
       RETURNING id, ordem`,
      [c.id, owner, normalizarFundo(args?.fundo), JSON.stringify(tracos || [])]
    );
    await q('UPDATE cer_cadernos SET updated_at = NOW() WHERE id = $1', [c.id]);
    return { id: r[0].id, ordem: r[0].ordem };
  },

  'cerebro:excluirPagina': async (req, args) => {
    const owner = await dono(req);
    const c = await cadernoDe(owner, args?.cadernoId);
    const total = (await q('SELECT COUNT(*)::int AS n FROM cer_caderno_paginas WHERE caderno_id = $1', [c.id]))[0].n;
    if (total <= 1) throw httpError('O caderno precisa ter ao menos uma página.');
    await q('DELETE FROM cer_caderno_paginas WHERE id = $1 AND caderno_id = $2 AND owner_email = $3', [
      idValido(args?.id),
      c.id,
      owner,
    ]);
    return { success: true };
  },
};
