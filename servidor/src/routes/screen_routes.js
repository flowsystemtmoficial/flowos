// /api/screens — telas ligadas/desligadas por cliente e por usuário.
import express from 'express';

import { pool } from '../db.js';
import { fitflowPool } from '../db_fitflow.js';
import { requireAuth } from '../auth.js';
import { createScreenAccess } from '../screens/screen_access.js';

async function fitflowOrgSlug(email) {
  try {
    const res = await fitflowPool.query(
      `SELECT COALESCE(NULLIF(o.slug, ''), o.subdomain) AS slug
         FROM users u JOIN organizations o ON o.id = u.organization_id
        WHERE LOWER(u.email) = $1 LIMIT 1`,
      [email],
    );
    return res.rows[0]?.slug ?? null;
  } catch (err) {
    console.error('[Screens] academia do usuário:', err.message);
    return null;
  }
}

const screens = createScreenAccess({ db: pool, fitflowOrgSlug });
const router = express.Router();
router.use(express.json({ limit: '32kb' }));

const handle = (fn) => async (req, res) => {
  try {
    res.json(await fn(req));
  } catch (err) {
    if (!err.status) console.error('[Screens]', err.message);
    res.status(err.status || 500).json({ error: err.status ? err.message : 'Erro interno no servidor.' });
  }
};

router.get('/me', requireAuth, handle((req) => screens.me(req.user, req.headers['x-app-flavor'])));
router.get('/config', requireAuth, handle((req) => screens.getConfig(req.user, req.query)));
router.put('/config', requireAuth, handle((req) => screens.setConfig(req.user, req.body || {})));

export default router;
