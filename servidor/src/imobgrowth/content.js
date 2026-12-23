// ImobGrowth — medição do site (GA4 e Pixel), artigos do blog e páginas de lançamento.

import { imobError, slugify } from './core.js';
import { requireManager } from './team.js';

/** Aditivo. Espelhado em scripts/migrations/imobgrowth.sql. */
export const IMOB_CONTENT_SQL = `
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS ga_id VARCHAR(30);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS pixel_id VARCHAR(30);
ALTER TABLE ig_properties ADD COLUMN IF NOT EXISTS price_reduced_at TIMESTAMPTZ;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS banner_url VARCHAR(1000);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS banner_link VARCHAR(1000);
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS team_on_site BOOLEAN NOT NULL DEFAULT FALSE;
CREATE TABLE IF NOT EXISTS ig_redirects (
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  from_path VARCHAR(500) NOT NULL,
  to_path VARCHAR(500) NOT NULL,
  PRIMARY KEY (tenant_id, from_path)
);
CREATE TABLE IF NOT EXISTS ig_posts (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  slug VARCHAR(120) NOT NULL,
  kind VARCHAR(10) NOT NULL DEFAULT 'post',
  title VARCHAR(160) NOT NULL,
  excerpt VARCHAR(300),
  body TEXT NOT NULL,
  cover_url VARCHAR(1000),
  published BOOLEAN NOT NULL DEFAULT FALSE,
  published_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE (tenant_id, slug)
);
`;

const text = (value, max) => String(value ?? '').trim().slice(0, max) || null;

// Os dois códigos viram parte de um script no site: só o formato oficial entra.
export function cleanTracking(args = {}) {
  const gaId = String(args.gaId ?? '').trim().toUpperCase();
  const pixelId = String(args.pixelId ?? '').trim();
  if (gaId && !/^G-[A-Z0-9]{4,20}$/.test(gaId)) throw imobError('ID do Google Analytics inválido (formato G-XXXXXXX).');
  if (pixelId && !/^\d{5,20}$/.test(pixelId)) throw imobError('ID do Pixel inválido (somente números).');
  return { gaId: gaId || null, pixelId: pixelId || null };
}

export function cleanPost(args = {}) {
  const title = text(args.title, 160);
  const body = text(args.body, 30000);
  if (!title) throw imobError('Dê um título ao artigo.');
  if (!body) throw imobError('Escreva o texto.');
  return {
    title,
    body,
    kind: args.kind === 'launch' ? 'launch' : 'post',
    excerpt: text(args.excerpt, 300),
    coverUrl: text(args.coverUrl, 1000),
    published: args.published === true,
  };
}

const MAX_REDIRECTS = 500;

/** Endereço http(s) ou vazio; qualquer outro esquema é recusado. */
function cleanUrl(value, label) {
  const url = text(value, 1000);
  if (url && !/^https?:\/\/[^\s]+$/i.test(url)) throw imobError(`${label}: use um endereço começando com https://`);
  return url;
}

/** Caminho (com query) codificado, sem barra no fim. */
function toPath(value) {
  const url = new URL(value, 'http://site.invalid');
  return `${url.pathname.replace(/(?!^)\/+$/, '')}${url.search}`;
}

/**
 * Uma linha por redirecionamento: "endereço antigo -> endereço novo".
 * O destino é sempre um caminho do próprio site, para o domínio não virar ponte para terceiros.
 */
export function cleanRedirects(value) {
  const out = new Map();
  for (const line of String(value ?? '').split('\n')) {
    if (!line.trim()) continue;
    const [oldUrl, newUrl, extra] = line.split('->').map((s) => s.trim());
    if (!oldUrl || !newUrl || extra !== undefined) throw imobError(`Linha inválida: "${line.trim()}". Use antigo -> novo.`);
    if (!/^(https?:\/\/|\/)/i.test(oldUrl) || !/^\/(?![\/\\])/.test(newUrl)) {
      throw imobError(`Linha inválida: "${line.trim()}". O destino começa com / (ex.: /casa-no-centro).`);
    }
    const from = toPath(oldUrl);
    const to = toPath(newUrl);
    if (from === '/' || from === to || from.length > 500 || to.length > 500) {
      throw imobError(`Linha inválida: "${line.trim()}".`);
    }
    out.set(from, to);
  }
  if (out.size > MAX_REDIRECTS) throw imobError(`Cadastre até ${MAX_REDIRECTS} redirecionamentos.`);
  return [...out];
}

export function createImobContent({ db, getImobTenant, toClient, ensureSchema }) {
  async function getTracking(req, args = {}) {
    const { tenant } = await getImobTenant(req, args);
    return { slug: tenant.slug, gaId: tenant.ga_id ?? null, pixelId: tenant.pixel_id ?? null };
  }

  async function saveTracking(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { gaId, pixelId } = cleanTracking(args);
    await db.query('UPDATE ig_tenants SET ga_id = $2, pixel_id = $3, updated_at = NOW() WHERE id = $1', [ctx.tenant.id, gaId, pixelId]);
    return true;
  }

  async function listPosts(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const res = await db.query('SELECT * FROM ig_posts WHERE tenant_id = $1 ORDER BY created_at DESC', [ctx.tenant.id]);
    return res.rows.map(toClient);
  }

  async function savePost(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const p = cleanPost(args);
    const values = [ctx.tenant.id, p.kind, p.title, p.excerpt, p.body, p.coverUrl, p.published];
    if (args.id) {
      // O endereço (slug) não muda na edição, para não quebrar links já divulgados.
      const res = await db.query(
        `UPDATE ig_posts SET kind = $2, title = $3, excerpt = $4, body = $5, cover_url = $6, published = $7,
                published_at = CASE WHEN $7 THEN COALESCE(published_at, NOW()) ELSE published_at END, updated_at = NOW()
          WHERE tenant_id = $1 AND id = $8 RETURNING *`,
        [...values, args.id],
      );
      if (!res.rows[0]) throw imobError('Artigo não encontrado.', 404);
      return toClient(res.rows[0]);
    }
    const base = slugify(p.title, 'artigo').slice(0, 100);
    const taken = new Set(
      (await db.query('SELECT slug FROM ig_posts WHERE tenant_id = $1', [ctx.tenant.id])).rows.map((r) => r.slug),
    );
    let slug = base;
    for (let n = 2; taken.has(slug); n++) slug = `${base}-${n}`;
    const res = await db.query(
      `INSERT INTO ig_posts (tenant_id, kind, title, excerpt, body, cover_url, published, published_at, slug)
       VALUES ($1, $2, $3, $4, $5, $6, $7, CASE WHEN $7 THEN NOW() END, $8) RETURNING *`,
      [...values, slug],
    );
    return toClient(res.rows[0]);
  }

  async function deletePost(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const res = await db.query('DELETE FROM ig_posts WHERE id = $1 AND tenant_id = $2', [args.id, ctx.tenant.id]);
    if (!res.rowCount) throw imobError('Artigo não encontrado.', 404);
    return true;
  }

  async function getSiteExtras(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const res = await db.query('SELECT from_path, to_path FROM ig_redirects WHERE tenant_id = $1 ORDER BY from_path', [
      ctx.tenant.id,
    ]);
    return {
      bannerUrl: ctx.tenant.banner_url ?? null,
      bannerLink: ctx.tenant.banner_link ?? null,
      teamOnSite: ctx.tenant.team_on_site === true,
      redirects: res.rows.map((r) => `${r.from_path} -> ${r.to_path}`).join('\n'),
    };
  }

  async function saveSiteExtras(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const bannerUrl = cleanUrl(args.bannerUrl, 'Imagem do banner');
    const bannerLink = cleanUrl(args.bannerLink, 'Link do banner');
    const redirects = cleanRedirects(args.redirects);
    await db.query(
      'UPDATE ig_tenants SET banner_url = $2, banner_link = $3, team_on_site = $4, updated_at = NOW() WHERE id = $1',
      [ctx.tenant.id, bannerUrl, bannerLink, args.teamOnSite === true],
    );
    // Um comando só: apaga o que saiu e grava o resto, sem deixar o site sem redirecionamentos no meio.
    await db.query(
      `WITH novos AS (SELECT * FROM unnest($2::text[], $3::text[]) AS n(from_path, to_path)),
            removidos AS (DELETE FROM ig_redirects WHERE tenant_id = $1 AND from_path NOT IN (SELECT from_path FROM novos))
       INSERT INTO ig_redirects (tenant_id, from_path, to_path) SELECT $1, from_path, to_path FROM novos
       ON CONFLICT (tenant_id, from_path) DO UPDATE SET to_path = EXCLUDED.to_path`,
      [ctx.tenant.id, redirects.map((r) => r[0]), redirects.map((r) => r[1])],
    );
    return true;
  }

  /** Só nomes, só de quem está ativo, e só se o gestor ligou a opção. */
  async function publicTeam(slug) {
    await ensureSchema();
    const res = await db.query(
      `SELECT m.name FROM ig_members m
         JOIN ig_tenants t ON t.id = m.tenant_id
         JOIN auth_users u ON u.id::text = m.user_id AND u.active = true
        WHERE t.slug = $1 AND t.status = 'active' AND t.site_enabled = TRUE AND t.team_on_site = TRUE
          AND COALESCE(m.name, '') <> ''
        ORDER BY m.name LIMIT 100`,
      [clean(slug)],
    );
    return res.rows.map((r) => ({ name: r.name }));
  }

  const PUBLIC_FROM = `FROM ig_posts p JOIN ig_tenants t ON t.id = p.tenant_id
    WHERE t.slug = $1 AND t.status = 'active' AND t.site_enabled = TRUE AND p.published`;
  const clean = (slug) => String(slug || '').trim().toLowerCase();

  async function publicPosts(slug) {
    await ensureSchema();
    const res = await db.query(
      `SELECT p.slug, p.kind, p.title, p.excerpt, p.cover_url, p.published_at, p.updated_at ${PUBLIC_FROM}
        ORDER BY p.published_at DESC LIMIT 200`,
      [clean(slug)],
    );
    return res.rows.map(toClient);
  }

  async function publicPost(slug, postSlug) {
    await ensureSchema();
    const res = await db.query(
      `SELECT p.slug, p.kind, p.title, p.excerpt, p.body, p.cover_url, p.published_at, p.updated_at ${PUBLIC_FROM}
          AND p.slug = $2 LIMIT 1`,
      [clean(slug), clean(postSlug)],
    );
    return res.rows[0] ? toClient(res.rows[0]) : null;
  }

  return {
    queries: { 'imob:getTracking': getTracking, 'imob:listPosts': listPosts, 'imob:getSiteExtras': getSiteExtras },
    mutations: {
      'imob:saveTracking': saveTracking,
      'imob:savePost': savePost,
      'imob:deletePost': deletePost,
      'imob:saveSiteExtras': saveSiteExtras,
    },
    publicTeam,
    publicPosts,
    publicPost,
  };
}
