// ImobGrowth — handlers Convex-emu (app do corretor + Triforce) e rotas públicas do catálogo.
import express from 'express';
import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest } from './convex_emu_core.js';
import { createImobService } from '../imobgrowth/service.js';

const imob = createImobService({ db: pool, getEmail: getUserEmailFromRequest, toClient: toConvex });

imob.ensureSchema().catch((err) => {
  console.error('[ImobGrowth] Erro ao inicializar schema PostgreSQL:', err.message);
});

export const imobQueries = imob.queries;
export const imobMutations = imob.mutations;

const router = express.Router();

function publicCache(res) {
  res.set('Cache-Control', 'public, max-age=30, s-maxage=30');
}

router.get('/public/domains', async (_req, res) => {
  try {
    publicCache(res);
    res.json({ domains: await imob.publicDomains() });
  } catch (err) {
    console.error('[ImobGrowth] public/domains:', err.message);
    res.status(500).json({ error: 'Erro ao listar domínios.' });
  }
});

router.get('/public/site/:slug', async (req, res) => {
  try {
    const data = await imob.publicSite(req.params.slug);
    if (!data) return res.status(404).json({ error: 'Site não encontrado.' });
    publicCache(res);
    res.json(data);
  } catch (err) {
    console.error('[ImobGrowth] public/site:', err.message);
    res.status(500).json({ error: 'Erro ao carregar o site.' });
  }
});

router.get('/public/site/:slug/imovel/:propertySlug', async (req, res) => {
  try {
    const data = await imob.publicProperty(req.params.slug, req.params.propertySlug);
    if (!data) return res.status(404).json({ error: 'Imóvel não encontrado.' });
    publicCache(res);
    res.json(data);
  } catch (err) {
    console.error('[ImobGrowth] public/imovel:', err.message);
    res.status(500).json({ error: 'Erro ao carregar o imóvel.' });
  }
});

export default router;
