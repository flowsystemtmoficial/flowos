import express from 'express';
import { pool } from '../db.js';
import { requireAuth } from '../auth.js';

const router = express.Router();

const schemaReady = (async () => {
  try {
    await pool.query(`
      CREATE TABLE IF NOT EXISTS bioflow_sites (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email TEXT NOT NULL,
        slug VARCHAR(80) UNIQUE NOT NULL,
        title VARCHAR(160) NOT NULL,
        subtitle TEXT,
        bio TEXT,
        avatar_url TEXT,
        template VARCHAR(40) NOT NULL DEFAULT 'comercio',
        theme_json JSONB NOT NULL DEFAULT '{"bg":"#0B0D13","accent":"#8B5CF6","cardStyle":"glass"}'::jsonb,
        blocks_json JSONB NOT NULL DEFAULT '[]'::jsonb,
        direct_mode BOOLEAN NOT NULL DEFAULT FALSE,
        direct_url TEXT,
        active BOOLEAN NOT NULL DEFAULT TRUE,
        views_count INTEGER NOT NULL DEFAULT 0,
        clicks_count INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS bioflow_tags (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        code VARCHAR(40) UNIQUE NOT NULL,
        label VARCHAR(120),
        owner_email TEXT,
        site_id UUID REFERENCES bioflow_sites(id) ON DELETE SET NULL,
        status VARCHAR(24) NOT NULL DEFAULT 'stock',
        tap_count INTEGER NOT NULL DEFAULT 0,
        last_tap_at TIMESTAMPTZ,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS bioflow_events (
        id BIGSERIAL PRIMARY KEY,
        site_id UUID REFERENCES bioflow_sites(id) ON DELETE CASCADE,
        tag_code VARCHAR(40),
        event_type VARCHAR(24) NOT NULL,
        source VARCHAR(32),
        block_id VARCHAR(80),
        user_agent TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );

      ALTER TABLE bioflow_events ADD COLUMN IF NOT EXISTS source VARCHAR(32);

      CREATE INDEX IF NOT EXISTS idx_bioflow_sites_owner ON bioflow_sites (owner_email);
      CREATE INDEX IF NOT EXISTS idx_bioflow_tags_owner ON bioflow_tags (owner_email);
      CREATE INDEX IF NOT EXISTS idx_bioflow_tags_site ON bioflow_tags (site_id);
      CREATE INDEX IF NOT EXISTS idx_bioflow_events_site_date ON bioflow_events (site_id, created_at DESC);
    `);
  } catch (err) {
    console.error('[BioFlow] Erro ao inicializar schema:', err.message);
  }
})();

function isAdmin(user) {
  return user?.role === 'flowos_admin' || user?.role === 'alinhamento_admin';
}

function sanitizeSlug(raw) {
  return String(raw || '')
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9-]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 80);
}

function sanitizeTagCode(raw) {
  return String(raw || '')
    .trim()
    .toUpperCase()
    .replace(/[^A-Z0-9_-]+/g, '')
    .slice(0, 40);
}

async function canAccessSite(user, siteId) {
  const { rows } = await pool.query(
    'SELECT * FROM bioflow_sites WHERE id = $1 LIMIT 1',
    [siteId]
  );
  const site = rows[0];
  if (!site) return { ok: false, status: 404, error: 'BioSite não encontrado.' };
  if (!isAdmin(user) && site.owner_email.toLowerCase() !== String(user?.email || '').toLowerCase()) {
    return { ok: false, status: 403, error: 'Sem permissão para este BioSite.' };
  }
  return { ok: true, site };
}

function sanitizeSource(raw, tagCode) {
  const clean = String(raw || '')
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9_-]+/g, '')
    .slice(0, 32);
  if (clean) return clean;
  if (tagCode) return 'nfc';
  return 'direto';
}

// ── Rotas Públicas (consumidas por pagina/ e leitura NFC/QR) ──────────────────

router.get('/public/sites', async (_req, res) => {
  await schemaReady;
  try {
    const { rows } = await pool.query(
      `SELECT id, slug, title, subtitle, bio, avatar_url, template,
              COALESCE(theme_json->>'accent', '#8B5CF6') AS accent
       FROM bioflow_sites
       WHERE active = TRUE
       ORDER BY updated_at DESC
       LIMIT 60`
    );
    return res.json({ sites: rows });
  } catch (err) {
    console.error('[BioFlow] GET /public/sites error:', err.message);
    return res.status(500).json({ error: 'Erro interno.' });
  }
});

router.get('/public/site/:slug', async (req, res) => {
  await schemaReady;
  try {
    const slug = sanitizeSlug(req.params.slug);
    if (!slug) return res.status(400).json({ error: 'Slug inválido.' });

    const { rows } = await pool.query(
      'SELECT * FROM bioflow_sites WHERE slug = $1 AND active = TRUE LIMIT 1',
      [slug]
    );
    const site = rows[0];
    if (!site) return res.status(404).json({ error: 'BioSite não encontrado ou inativo.' });

    if (req.query.track === '1') {
      const tagCode = req.query.tag ? sanitizeTagCode(req.query.tag) : null;
      const source = sanitizeSource(req.query.source || req.query.utm_source || req.query.ref, tagCode);
      await pool.query('UPDATE bioflow_sites SET views_count = views_count + 1 WHERE id = $1', [site.id]);
      await pool.query(
        `INSERT INTO bioflow_events (site_id, tag_code, event_type, source, user_agent)
         VALUES ($1, $2, 'view', $3, $4)`,
        [site.id, tagCode, source, req.headers['user-agent'] || null]
      );
    }

    return res.json({ site });
  } catch (err) {
    console.error('[BioFlow] GET /public/site error:', err.message);
    return res.status(500).json({ error: 'Erro interno.' });
  }
});

router.get('/public/tag/:code', async (req, res) => {
  await schemaReady;
  try {
    const code = sanitizeTagCode(req.params.code);
    if (!code) return res.status(400).json({ error: 'Código NFC inválido.' });

    const { rows } = await pool.query(
      `SELECT t.*, s.slug AS site_slug, s.title AS site_title, s.direct_mode, s.direct_url, s.active AS site_active
       FROM bioflow_tags t
       LEFT JOIN bioflow_sites s ON s.id = t.site_id
       WHERE t.code = $1
       LIMIT 1`,
      [code]
    );
    const tag = rows[0];
    if (!tag) {
      return res.json({ status: 'unregistered', code });
    }

    const eventType = req.query.source === 'qr' ? 'qr' : 'tap';
    const source = eventType === 'qr' ? 'qr' : 'nfc';
    await pool.query(
      'UPDATE bioflow_tags SET tap_count = tap_count + 1, last_tap_at = NOW(), updated_at = NOW() WHERE id = $1',
      [tag.id]
    );

    if (tag.site_id) {
      await pool.query(
        `INSERT INTO bioflow_events (site_id, tag_code, event_type, source, user_agent)
         VALUES ($1, $2, $3, $4, $5)`,
        [tag.site_id, code, eventType, source, req.headers['user-agent'] || null]
      );
    }

    if (tag.status !== 'active' || !tag.site_id || !tag.site_active) {
      return res.json({
        status: tag.site_id ? tag.status : 'stock',
        code: tag.code,
        label: tag.label,
      });
    }

    return res.json({
      status: 'active',
      code: tag.code,
      slug: tag.site_slug,
      directMode: Boolean(tag.direct_mode && tag.direct_url),
      directUrl: tag.direct_url || null,
    });
  } catch (err) {
    console.error('[BioFlow] GET /public/tag error:', err.message);
    return res.status(500).json({ error: 'Erro interno.' });
  }
});

router.post('/public/event', async (req, res) => {
  await schemaReady;
  try {
    const { siteId, blockId, tagCode, eventType } = req.body || {};
    if (!siteId) return res.status(400).json({ error: 'siteId obrigatório.' });

    const allowed = new Set(['view', 'tap', 'qr', 'click']);
    const type = allowed.has(eventType) ? eventType : 'click';

    await pool.query(
      `INSERT INTO bioflow_events (site_id, tag_code, event_type, block_id, user_agent)
       VALUES ($1, $2, $3, $4, $5)`,
      [
        siteId,
        tagCode ? sanitizeTagCode(tagCode) : null,
        type,
        blockId ? String(blockId).slice(0, 80) : null,
        req.headers['user-agent'] || null,
      ]
    );

    if (type === 'click') {
      await pool.query('UPDATE bioflow_sites SET clicks_count = clicks_count + 1 WHERE id = $1', [siteId]);
    }

    return res.json({ ok: true });
  } catch (err) {
    console.error('[BioFlow] POST /public/event error:', err.message);
    return res.status(500).json({ error: 'Erro interno.' });
  }
});

router.get('/public/vcard/:slug', async (req, res) => {
  await schemaReady;
  try {
    const slug = sanitizeSlug(req.params.slug);
    const { rows } = await pool.query(
      'SELECT title, subtitle, bio, blocks_json, theme_json FROM bioflow_sites WHERE slug = $1 AND active = TRUE LIMIT 1',
      [slug]
    );
    const site = rows[0];
    if (!site) return res.status(404).send('Not found');

    const blocks = Array.isArray(site.blocks_json) ? site.blocks_json : [];
    const theme = site.theme_json || {};
    const whatsappBlock = blocks.find((b) => b.type === 'whatsapp' && b.enabled !== false);
    const phoneDigits = String(whatsappBlock?.value || whatsappBlock?.url || theme.floatingWhatsapp || '').replace(/\D/g, '');
    const emailBlock = blocks.find((b) => b.type === 'email' && b.enabled !== false);

    const lines = [
      'BEGIN:VCARD',
      'VERSION:3.0',
      `FN:${String(site.title || slug).replace(/\r?\n/g, ' ')}`,
      site.subtitle ? `TITLE:${String(site.subtitle).replace(/\r?\n/g, ' ')}` : null,
      phoneDigits ? `TEL;TYPE=CELL:+${phoneDigits.startsWith('55') ? phoneDigits : `55${phoneDigits}`}` : null,
      emailBlock?.value ? `EMAIL:${String(emailBlock.value).trim()}` : null,
      theme.mapAddress ? `ADR;TYPE=WORK:;;${String(theme.mapAddress).replace(/\r?\n/g, ' ')};;;;` : null,
      `URL:https://sites.fgaos.com.br/bio/${slug}`,
      site.bio ? `NOTE:${String(site.bio).replace(/\r?\n/g, ' ')}` : null,
      'END:VCARD',
    ].filter(Boolean);

    res.setHeader('Content-Type', 'text/vcard; charset=utf-8');
    res.setHeader('Content-Disposition', `attachment; filename="${slug}.vcf"`);
    return res.send(lines.join('\r\n'));
  } catch (err) {
    console.error('[BioFlow] GET /public/vcard error:', err.message);
    return res.status(500).send('Erro ao gerar vCard');
  }
});

// ── Rotas Autenticadas (App BioFlow & Admin) ──────────────────────────────────

router.get('/sites', requireAuth, async (req, res) => {
  await schemaReady;
  try {
    const admin = isAdmin(req.user);
    const email = String(req.user?.email || '').toLowerCase();
    const { rows } = admin
      ? await pool.query('SELECT * FROM bioflow_sites ORDER BY updated_at DESC')
      : await pool.query(
          'SELECT * FROM bioflow_sites WHERE LOWER(owner_email) = $1 ORDER BY updated_at DESC',
          [email]
        );
    return res.json({ sites: rows });
  } catch (err) {
    console.error('[BioFlow] GET /sites error:', err.message);
    return res.status(500).json({ error: 'Erro ao listar BioSites.' });
  }
});

router.post('/sites', requireAuth, async (req, res) => {
  await schemaReady;
  try {
    if (!isAdmin(req.user)) {
      return res.status(403).json({ error: 'Apenas administradores podem criar novos BioSites.' });
    }
    const body = req.body || {};
    const title = String(body.title || '').trim();
    if (!title) return res.status(400).json({ error: 'Título obrigatório.' });

    let slug = sanitizeSlug(body.slug || title);
    if (!slug) slug = `bio-${Date.now()}`;

    const ownerEmail = String(
      isAdmin(req.user) && body.ownerEmail ? body.ownerEmail : req.user?.email || ''
    ).toLowerCase();

    const { rows } = await pool.query(
      `INSERT INTO bioflow_sites (
        owner_email, slug, title, subtitle, bio, avatar_url, template,
        theme_json, blocks_json, direct_mode, direct_url, active
      ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)
      RETURNING *`,
      [
        ownerEmail,
        slug,
        title,
        body.subtitle ?? null,
        body.bio ?? null,
        body.avatarUrl ?? body.avatar_url ?? null,
        body.template || 'comercio',
        JSON.stringify(body.theme || body.theme_json || { bg: '#0B0D13', accent: '#8B5CF6', cardStyle: 'glass' }),
        JSON.stringify(Array.isArray(body.blocks || body.blocks_json) ? (body.blocks || body.blocks_json) : []),
        Boolean(body.directMode ?? body.direct_mode ?? false),
        body.directUrl ?? body.direct_url ?? null,
        body.active !== false,
      ]
    );
    return res.status(201).json({ site: rows[0] });
  } catch (err) {
    if (err.code === '23505') {
      return res.status(409).json({ error: 'Esse slug já está em uso. Escolha outro endereço.' });
    }
    console.error('[BioFlow] POST /sites error:', err.message);
    return res.status(500).json({ error: 'Erro ao criar BioSite.' });
  }
});

router.put('/sites/:id', requireAuth, async (req, res) => {
  await schemaReady;
  try {
    const check = await canAccessSite(req.user, req.params.id);
    if (!check.ok) return res.status(check.status).json({ error: check.error });

    const body = req.body || {};
    const slug = body.slug !== undefined ? sanitizeSlug(body.slug) : check.site.slug;
    if (!slug) return res.status(400).json({ error: 'Slug inválido.' });

    const { rows } = await pool.query(
      `UPDATE bioflow_sites SET
        slug = $2,
        title = $3,
        subtitle = $4,
        bio = $5,
        avatar_url = $6,
        template = $7,
        theme_json = $8,
        blocks_json = $9,
        direct_mode = $10,
        direct_url = $11,
        active = $12,
        updated_at = NOW()
      WHERE id = $1
      RETURNING *`,
      [
        req.params.id,
        slug,
        String(body.title ?? check.site.title).trim(),
        body.subtitle !== undefined ? body.subtitle : check.site.subtitle,
        body.bio !== undefined ? body.bio : check.site.bio,
        (body.avatarUrl ?? body.avatar_url) !== undefined
          ? (body.avatarUrl ?? body.avatar_url)
          : check.site.avatar_url,
        body.template ?? check.site.template,
        JSON.stringify(body.theme ?? body.theme_json ?? check.site.theme_json),
        JSON.stringify(body.blocks ?? body.blocks_json ?? check.site.blocks_json),
        Boolean(body.directMode ?? body.direct_mode ?? check.site.direct_mode),
        (body.directUrl ?? body.direct_url) !== undefined
          ? (body.directUrl ?? body.direct_url)
          : check.site.direct_url,
        body.active !== undefined ? Boolean(body.active) : check.site.active,
      ]
    );
    return res.json({ site: rows[0] });
  } catch (err) {
    if (err.code === '23505') {
      return res.status(409).json({ error: 'Esse slug já está em uso.' });
    }
    console.error('[BioFlow] PUT /sites/:id error:', err.message);
    return res.status(500).json({ error: 'Erro ao atualizar BioSite.' });
  }
});

router.patch('/sites/:id/owner', requireAuth, async (req, res) => {
  await schemaReady;
  try {
    if (!isAdmin(req.user)) {
      return res.status(403).json({ error: 'Apenas administradores podem vincular donos.' });
    }
    const ownerEmail = String(req.body?.ownerEmail || '').trim().toLowerCase();
    if (!ownerEmail || !ownerEmail.includes('@')) {
      return res.status(400).json({ error: 'Informe um e-mail válido.' });
    }
    const { rows } = await pool.query(
      `UPDATE bioflow_sites
       SET owner_email = $2, updated_at = NOW()
       WHERE id = $1
       RETURNING *`,
      [req.params.id, ownerEmail]
    );
    if (!rows[0]) return res.status(404).json({ error: 'BioSite não encontrado.' });
    return res.json({ site: rows[0] });
  } catch (err) {
    console.error('[BioFlow] PATCH /sites/:id/owner error:', err.message);
    return res.status(500).json({ error: 'Erro ao vincular BioSite.' });
  }
});

router.delete('/sites/:id', requireAuth, async (req, res) => {
  await schemaReady;
  try {
    if (!isAdmin(req.user)) {
      return res.status(403).json({ error: 'Apenas administradores podem excluir BioSites.' });
    }
    const check = await canAccessSite(req.user, req.params.id);
    if (!check.ok) return res.status(check.status).json({ error: check.error });

    await pool.query('DELETE FROM bioflow_sites WHERE id = $1', [req.params.id]);
    return res.json({ ok: true });
  } catch (err) {
    console.error('[BioFlow] DELETE /sites/:id error:', err.message);
    return res.status(500).json({ error: 'Erro ao excluir BioSite.' });
  }
});

router.get('/tags', requireAuth, async (req, res) => {
  await schemaReady;
  try {
    const admin = isAdmin(req.user);
    const email = String(req.user?.email || '').toLowerCase();
    const { rows } = admin
      ? await pool.query(
          `SELECT t.*, s.slug AS site_slug, s.title AS site_title
           FROM bioflow_tags t
           LEFT JOIN bioflow_sites s ON s.id = t.site_id
           ORDER BY t.created_at DESC`
        )
      : await pool.query(
          `SELECT t.*, s.slug AS site_slug, s.title AS site_title
           FROM bioflow_tags t
           LEFT JOIN bioflow_sites s ON s.id = t.site_id
           WHERE LOWER(t.owner_email) = $1 OR LOWER(s.owner_email) = $1
           ORDER BY t.created_at DESC`,
          [email]
        );
    return res.json({ tags: rows });
  } catch (err) {
    console.error('[BioFlow] GET /tags error:', err.message);
    return res.status(500).json({ error: 'Erro ao listar plaquinhas NFC.' });
  }
});

router.post('/tags', requireAuth, async (req, res) => {
  await schemaReady;
  try {
    const body = req.body || {};
    const email = String(req.user?.email || '').toLowerCase();
    const quantity = Math.min(Math.max(Number(body.quantity || 1), 1), 100);
    const prefix = sanitizeTagCode(body.prefix || 'BF');
    const created = [];

    if (body.code) {
      const code = sanitizeTagCode(body.code);
      if (!code) return res.status(400).json({ error: 'Código inválido.' });
      const { rows } = await pool.query(
        `INSERT INTO bioflow_tags (code, label, owner_email, site_id, status)
         VALUES ($1, $2, $3, $4, $5)
         RETURNING *`,
        [
          code,
          body.label || null,
          email,
          body.siteId || null,
          body.siteId ? 'active' : (body.status || 'stock'),
        ]
      );
      created.push(rows[0]);
    } else {
      for (let i = 0; i < quantity; i += 1) {
        const rand = Math.random().toString(36).slice(2, 7).toUpperCase();
        const code = `${prefix || 'BF'}-${rand}`;
        const { rows } = await pool.query(
          `INSERT INTO bioflow_tags (code, label, owner_email, site_id, status)
           VALUES ($1, $2, $3, $4, $5)
           ON CONFLICT (code) DO NOTHING
           RETURNING *`,
          [
            code,
            body.label ? (quantity > 1 ? `${body.label} #${i + 1}` : body.label) : null,
            email,
            body.siteId || null,
            body.siteId ? 'active' : 'stock',
          ]
        );
        if (rows[0]) created.push(rows[0]);
      }
    }

    return res.status(201).json({ tags: created });
  } catch (err) {
    if (err.code === '23505') {
      return res.status(409).json({ error: 'Já existe uma plaquinha com esse código.' });
    }
    console.error('[BioFlow] POST /tags error:', err.message);
    return res.status(500).json({ error: 'Erro ao criar plaquinha(s).' });
  }
});

router.post('/tags/claim', requireAuth, async (req, res) => {
  await schemaReady;
  try {
    const code = sanitizeTagCode(req.body?.code);
    const siteId = req.body?.siteId || null;
    const label = req.body?.label ? String(req.body.label).trim() : null;
    if (!code) return res.status(400).json({ error: 'Código da plaquinha obrigatório.' });

    if (siteId) {
      const check = await canAccessSite(req.user, siteId);
      if (!check.ok) return res.status(check.status).json({ error: check.error });
    }

    const email = String(req.user?.email || '').toLowerCase();
    const existing = await pool.query('SELECT * FROM bioflow_tags WHERE code = $1 LIMIT 1', [code]);

    if (existing.rows.length === 0) {
      const { rows } = await pool.query(
        `INSERT INTO bioflow_tags (code, label, owner_email, site_id, status)
         VALUES ($1, $2, $3, $4, $5)
         RETURNING *`,
        [code, label, email, siteId, siteId ? 'active' : 'stock']
      );
      return res.status(201).json({ tag: rows[0] });
    }

    const tag = existing.rows[0];
    if (
      tag.owner_email &&
      tag.status !== 'stock' &&
      !isAdmin(req.user) &&
      tag.owner_email.toLowerCase() !== email
    ) {
      return res.status(403).json({ error: 'Esta plaquinha já está vinculada a outra conta.' });
    }

    const { rows } = await pool.query(
      `UPDATE bioflow_tags SET
        owner_email = $2,
        site_id = COALESCE($3, site_id),
        label = COALESCE($4, label),
        status = CASE WHEN COALESCE($3, site_id) IS NOT NULL THEN 'active' ELSE status END,
        updated_at = NOW()
       WHERE id = $1
       RETURNING *`,
      [tag.id, email, siteId, label]
    );
    return res.json({ tag: rows[0] });
  } catch (err) {
    console.error('[BioFlow] POST /tags/claim error:', err.message);
    return res.status(500).json({ error: 'Erro ao vincular plaquinha.' });
  }
});

router.put('/tags/:id', requireAuth, async (req, res) => {
  await schemaReady;
  try {
    const { rows: found } = await pool.query('SELECT * FROM bioflow_tags WHERE id = $1 LIMIT 1', [req.params.id]);
    const tag = found[0];
    if (!tag) return res.status(404).json({ error: 'Plaquinha não encontrada.' });

    const email = String(req.user?.email || '').toLowerCase();
    if (!isAdmin(req.user) && tag.owner_email && tag.owner_email.toLowerCase() !== email) {
      return res.status(403).json({ error: 'Sem permissão para esta plaquinha.' });
    }

    const body = req.body || {};
    const { rows } = await pool.query(
      `UPDATE bioflow_tags SET
        label = $2,
        site_id = $3,
        status = $4,
        updated_at = NOW()
       WHERE id = $1
       RETURNING *`,
      [
        tag.id,
        body.label !== undefined ? body.label : tag.label,
        body.siteId !== undefined ? body.siteId : tag.site_id,
        body.status !== undefined ? body.status : tag.status,
      ]
    );
    return res.json({ tag: rows[0] });
  } catch (err) {
    console.error('[BioFlow] PUT /tags/:id error:', err.message);
    return res.status(500).json({ error: 'Erro ao atualizar plaquinha.' });
  }
});

router.delete('/tags/:id', requireAuth, async (req, res) => {
  await schemaReady;
  try {
    const { rows: found } = await pool.query('SELECT * FROM bioflow_tags WHERE id = $1 LIMIT 1', [req.params.id]);
    const tag = found[0];
    if (!tag) return res.status(404).json({ error: 'Plaquinha não encontrada.' });

    const email = String(req.user?.email || '').toLowerCase();
    if (!isAdmin(req.user) && tag.owner_email && tag.owner_email.toLowerCase() !== email) {
      return res.status(403).json({ error: 'Sem permissão para excluir esta plaquinha.' });
    }

    await pool.query('DELETE FROM bioflow_tags WHERE id = $1', [tag.id]);
    return res.json({ ok: true });
  } catch (err) {
    console.error('[BioFlow] DELETE /tags/:id error:', err.message);
    return res.status(500).json({ error: 'Erro ao excluir plaquinha.' });
  }
});

router.get('/analytics', requireAuth, async (req, res) => {
  await schemaReady;
  try {
    const admin = isAdmin(req.user);
    const email = String(req.user?.email || '').toLowerCase();
    const filterJoin = admin ? '' : 'WHERE LOWER(s.owner_email) = $1';
    const params = admin ? [] : [email];

    const summaryRes = await pool.query(
      `SELECT
        COUNT(DISTINCT s.id)::int AS total_sites,
        COALESCE(SUM(s.views_count), 0)::int AS total_views,
        COALESCE(SUM(s.clicks_count), 0)::int AS total_clicks
       FROM bioflow_sites s
       ${filterJoin}`,
      params
    );

    const tagsRes = await pool.query(
      admin
        ? `SELECT COUNT(*)::int AS total_tags, COALESCE(SUM(tap_count), 0)::int AS total_taps FROM bioflow_tags`
        : `SELECT COUNT(*)::int AS total_tags, COALESCE(SUM(tap_count), 0)::int AS total_taps FROM bioflow_tags WHERE LOWER(owner_email) = $1`,
      params
    );

    const eventsRes = await pool.query(
      `SELECT e.event_type, COUNT(*)::int AS total
       FROM bioflow_events e
       JOIN bioflow_sites s ON s.id = e.site_id
       ${filterJoin ? `${filterJoin} AND` : 'WHERE'} e.created_at >= NOW() - INTERVAL '30 days'
       GROUP BY e.event_type`,
      params
    );

    const sourcesRes = await pool.query(
      `SELECT
        COALESCE(
          NULLIF(e.source, ''),
          CASE
            WHEN e.event_type = 'qr' THEN 'qr'
            WHEN e.event_type = 'tap' OR e.tag_code IS NOT NULL THEN 'nfc'
            ELSE 'direto'
          END
        ) AS source,
        COUNT(*)::int AS total
       FROM bioflow_events e
       JOIN bioflow_sites s ON s.id = e.site_id
       ${filterJoin ? `${filterJoin} AND` : 'WHERE'} e.event_type IN ('view', 'tap', 'qr')
         AND e.created_at >= NOW() - INTERVAL '30 days'
       GROUP BY 1
       ORDER BY total DESC`,
      params
    );

    const weeklyRes = await pool.query(
      `SELECT
        COUNT(*) FILTER (WHERE e.event_type = 'view')::int AS views_7d,
        COUNT(*) FILTER (WHERE e.event_type = 'click')::int AS clicks_7d,
        COUNT(*) FILTER (WHERE e.event_type IN ('tap', 'qr'))::int AS tags_7d
       FROM bioflow_events e
       JOIN bioflow_sites s ON s.id = e.site_id
       ${filterJoin ? `${filterJoin} AND` : 'WHERE'} e.created_at >= NOW() - INTERVAL '7 days'`,
      params
    );

    return res.json({
      summary: {
        ...(summaryRes.rows[0] || { total_sites: 0, total_views: 0, total_clicks: 0 }),
        ...(tagsRes.rows[0] || { total_tags: 0, total_taps: 0 }),
      },
      last30DaysByType: eventsRes.rows,
      last30DaysBySource: sourcesRes.rows,
      weekly: weeklyRes.rows[0] || { views_7d: 0, clicks_7d: 0, tags_7d: 0 },
    });
  } catch (err) {
    console.error('[BioFlow] GET /analytics error:', err.message);
    return res.status(500).json({ error: 'Erro ao carregar analytics.' });
  }
});

export default router;
