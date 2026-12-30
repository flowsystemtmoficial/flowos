import express from 'express';
import { readFile } from 'node:fs/promises';
import { pool } from '../db.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { requireOwner } from './alinhamento_routes.js';

// Site público de uma Infraestrutura de IA. O editor (Triforce) salva `draft` e publica;
// o site (pagina/) lê só `published` pelo endpoint público abaixo.

const ALLOWED_KEYS = new Set(['growth-restaurante', 'fightgrowth']);
const MAX_BYTES = 200_000;

let schema;
const ready = () => {
  schema ??= readFile(new URL('../../scripts/migrations/infra_sites.sql', import.meta.url), 'utf8')
    .then((sql) => alinhamentoPool.query(sql))
    .catch((err) => { schema = undefined; throw err; });
  return schema;
};

const httpError = (message, status) => Object.assign(new Error(message), { status });

function keyOf(args) {
  const key = String(args?.infraKey || '').trim();
  if (!ALLOWED_KEYS.has(key)) throw httpError('Infraestrutura inválida.', 400);
  return key;
}

function contentOf(args) {
  const content = args?.content;
  if (!content || typeof content !== 'object' || Array.isArray(content)) throw httpError('Conteúdo inválido.', 400);
  if (Buffer.byteLength(JSON.stringify(content)) > MAX_BYTES) throw httpError('Conteúdo grande demais.', 413);
  return content;
}

const view = (row) => ({
  infraKey: row?.infra_key ?? null,
  draft: row?.draft ?? {},
  published: row?.published ?? null,
  publishedAt: row?.published_at ?? null,
  updatedAt: row?.updated_at ?? null,
});

export const infraSiteQueries = {
  'infraSite:get': async (req, args = {}) => {
    const owner = await requireOwner(req);
    const key = keyOf(args);
    await ready();
    const { rows } = await alinhamentoPool.query(
      'SELECT * FROM aln_infra_sites WHERE infra_key=$1 AND owner_email=$2', [key, owner]);
    return rows[0] ? view(rows[0]) : view({ infra_key: key });
  },
};

export const infraSiteMutations = {
  'infraSite:saveDraft': async (req, args = {}) => {
    const owner = await requireOwner(req);
    const key = keyOf(args);
    const content = contentOf(args);
    await ready();
    const { rows } = await alinhamentoPool.query(
      `INSERT INTO aln_infra_sites (infra_key, owner_email, draft) VALUES ($1,$2,$3::jsonb)
       ON CONFLICT (infra_key) DO UPDATE SET draft=EXCLUDED.draft, updated_at=NOW()
       WHERE aln_infra_sites.owner_email=EXCLUDED.owner_email
       RETURNING *`, [key, owner, JSON.stringify(content)]);
    if (!rows[0]) throw httpError('Sem permissão para editar este site.', 403);
    return view(rows[0]);
  },
  'infraSite:publish': async (req, args = {}) => {
    const owner = await requireOwner(req);
    const key = keyOf(args);
    await ready();
    const { rows } = await alinhamentoPool.query(
      `UPDATE aln_infra_sites SET published=draft, published_at=NOW(), updated_at=NOW()
       WHERE infra_key=$1 AND owner_email=$2 RETURNING *`, [key, owner]);
    if (!rows[0]) throw httpError('Salve um rascunho antes de publicar.', 404);
    return view(rows[0]);
  },
};

// GET /api/<infra>/public/site — somente leitura, sem autenticação.
// WhatsApp do suporte definido no Triforce (Configurações › Suporte). Sem ele, o site segue sem número.
export async function supportWhatsapp() {
  try {
    const { rows } = await pool.query('SELECT whatsapp FROM ig_support_settings WHERE id = 1');
    return rows[0]?.whatsapp || null;
  } catch (err) {
    console.error('[InfraSite] WhatsApp do suporte:', err.message);
    return null;
  }
}

function publicSiteRouter(infraKey, tag, { useSupportWhatsapp = false } = {}) {
  const router = express.Router();
  router.get('/public/site', async (req, res) => {
    try {
      await ready();
      const { rows } = await alinhamentoPool.query(
        'SELECT draft, published, published_at FROM aln_infra_sites WHERE infra_key=$1', [infraKey]);
      const row = rows[0];
      // `?preview=1` devolve o rascunho (o editor usa para pré-visualizar); o padrão é só o publicado.
      let content = req.query.preview === '1' ? row?.draft : row?.published;
      const whatsapp = useSupportWhatsapp ? await supportWhatsapp() : null;
      if (whatsapp) content = { ...content, contact: { ...content?.contact, whatsapp } };
      res.set('Cache-Control', req.query.preview === '1' ? 'no-store' : 'public, max-age=60');
      res.json({ content: content && Object.keys(content).length ? content : null, publishedAt: row?.published_at ?? null });
    } catch (err) {
      console.error(`[${tag}] public/site:`, err.message);
      res.status(500).json({ error: 'Erro ao carregar o site.' });
    }
  });
  return router;
}

export const growthRestauranteSiteRouter = publicSiteRouter('growth-restaurante', 'GrowthRestaurante');
export const fightGrowthSiteRouter = publicSiteRouter('fightgrowth', 'FightGrowth', { useSupportWhatsapp: true });
