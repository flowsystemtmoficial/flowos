import express from 'express';
import { pool } from '../db.js';
import { requireAuth } from '../auth.js';

const router = express.Router();

const DEFAULT_SITES = [
  { path: '/gabrielsantos', title: 'Gabriel Santos — Hub', category: 'services' },
  { path: '/vortex', title: 'Vortex Lab', category: 'fitness' },
  { path: '/forja', title: 'Academia Forja', category: 'fitness' },
  { path: '/honra', title: 'Dojo Honra', category: 'fitness' },
  { path: '/crush-burger', title: 'Crush Burger', category: 'food' },
  { path: '/miraima', title: 'Barraca O Miraíma', category: 'food' },
  { path: '/riva', title: 'Churrascaria O Riva', category: 'food' },
  { path: '/talentofino', title: 'Barbearia Talento Fino', category: 'services' },
  { path: '/queromais', title: 'Quero Mais Salgataria', category: 'food' },
  { path: '/otica', title: 'Ótica Nova Imperatriz', category: 'services' },
  { path: '/agenda', title: 'BarberFlow Agenda', category: 'services' },
  { path: '/academia', title: 'Academia Flow', category: 'fitness' },
  { path: '/on-itapipoca', title: 'OPEN ITAPIPOCA', category: 'fitness' },
  { path: '/ct-patrocinios', title: 'CT TV Patrocínios', category: 'fitness' },
  { path: '/app-download', title: 'JOHNTOP TEAM — Download', category: 'fitness' },
  { path: '/johntopteam', title: 'JOHNTOP TEAM — Bio', category: 'fitness' },
  { path: '/cadernodenotas', title: 'Caderno de Notas', category: 'services' },
  { path: '/baixar', title: 'Central de Downloads', category: 'services' },
];

const schemaReady = (async () => {
  try {
    await pool.query(`
      CREATE TABLE IF NOT EXISTS pagina_sites_status (
        path VARCHAR(120) PRIMARY KEY,
        title VARCHAR(160) NOT NULL,
        category VARCHAR(40) NOT NULL DEFAULT 'services',
        enabled BOOLEAN NOT NULL DEFAULT TRUE,
        disabled_message TEXT,
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
    `);

    for (const site of DEFAULT_SITES) {
      await pool.query(
        `INSERT INTO pagina_sites_status (path, title, category, enabled)
         VALUES ($1, $2, $3, TRUE)
         ON CONFLICT (path) DO NOTHING`,
        [site.path, site.title, site.category]
      );
    }
  } catch (err) {
    console.error('[PaginaSites] Erro ao criar schema:', err.message);
  }
})();

function requireSiteAdmin(req, res, next) {
  if (req.user?.role !== 'flowos_admin' && req.user?.role !== 'alinhamento_admin') {
    return res.status(403).json({ error: 'Acesso restrito ao administrador FlowOS.' });
  }
  return next();
}

function normalizePath(raw) {
  const s = String(raw || '').trim();
  if (!s) return null;
  const p = s.startsWith('/') ? s : `/${s}`;
  return p.length > 1 && p.endsWith('/') ? p.slice(0, -1) : p;
}

// Público: usado pelo proxy do Next.js (pagina/) para saber quais rotas estão ativas/desativadas
router.get('/sites', async (_req, res) => {
  await schemaReady;
  try {
    const result = await pool.query(
      `SELECT path, title, category, enabled, disabled_message AS "disabledMessage", updated_at AS "updatedAt"
         FROM pagina_sites_status
        ORDER BY title ASC`
    );
    const sites = result.rows;
    const disabledPaths = sites.filter((s) => s.enabled === false).map((s) => s.path);
    res.set('Cache-Control', 'no-store');
    return res.json({ sites, disabledPaths });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// Admin: ativa ou desativa um site do pagina/ diretamente do Triforce
router.patch('/sites', requireAuth, requireSiteAdmin, express.json(), async (req, res) => {
  await schemaReady;
  const sitePath = normalizePath(req.body?.path);
  if (!sitePath) return res.status(400).json({ error: 'path inválido' });

  const enabled = req.body?.enabled !== false;
  const title = req.body?.title ? String(req.body.title).trim() : sitePath;
  const category = req.body?.category ? String(req.body.category).trim() : 'services';
  const disabledMessage = req.body?.disabledMessage ? String(req.body.disabledMessage).trim() : null;

  try {
    const result = await pool.query(
      `INSERT INTO pagina_sites_status (path, title, category, enabled, disabled_message, updated_at)
       VALUES ($1, $2, $3, $4, $5, NOW())
       ON CONFLICT (path)
       DO UPDATE SET enabled = EXCLUDED.enabled,
                     disabled_message = COALESCE(EXCLUDED.disabled_message, pagina_sites_status.disabled_message),
                     updated_at = NOW()
       RETURNING path, title, category, enabled, disabled_message AS "disabledMessage", updated_at AS "updatedAt"`,
      [sitePath, title, category, enabled, disabledMessage]
    );
    return res.json({ ok: true, site: result.rows[0] });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

export default router;
