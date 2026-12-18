import express from 'express';
import fs from 'fs';
import path from 'path';
import multer from 'multer';
import { requireAuth } from '../auth.js';
import { requireGrillPlatformAdmin } from './grill_routes.js';
import { readFeedSummary, listFeedSlugs, isFeedFileName } from '../desktop/feed.js';
import { tokenMatches, resolvePublishToken } from '../desktop/publish_auth.js';

const router = express.Router();

const DESKTOP_ROOT = path.resolve('public/desktop/grillflow');

function ensureDir(dir) {
  fs.mkdirSync(dir, { recursive: true });
}

function sanitizeSlug(raw) {
  return String(raw || '')
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9_-]/g, '');
}

// Mesma regra da aba Clientes do Growth Restaurante (grill:adminListRestaurants): admin da
// plataforma = admin | flowos_admin | alinhamento_admin (painel Triforce), ou acesso por app.
async function requireFlowosAdmin(req, res, next) {
  try {
    await requireGrillPlatformAdmin(req);
    next();
  } catch (err) {
    if (err?.statusCode === 403) {
      return res.status(403).json({ error: 'Apenas o administrador da plataforma pode ver e publicar updates do desktop.' });
    }
    console.error('[Desktop] Falha ao validar administrador:', err?.message);
    return res.status(500).json({ error: 'Não foi possível validar o acesso.' });
  }
}

// Upload do feed: GitHub Action (token no header x-desktop-upload-token; ver resolvePublishToken) ou admin logado.
// O token só serve para publicar; listar e demais rotas continuam exigindo admin.
function requireDesktopPublisher(req, res, next) {
  const header = req.headers['x-desktop-upload-token'];
  if (header) {
    if (tokenMatches(String(header), resolvePublishToken(process.env))) {
      req.desktopPublisher = 'ci';
      return next();
    }
    return res.status(401).json({ error: 'Token de publicação inválido ou não configurado.' });
  }
  return requireAuth(req, res, (err) => (err ? next(err) : requireFlowosAdmin(req, res, next)));
}

const upload = multer({
  storage: multer.diskStorage({
    destination(req, file, cb) {
      const slug = sanitizeSlug(req.params.slug);
      const targetDir = path.join(DESKTOP_ROOT, slug);
      try {
        ensureDir(targetDir);
        // A Action nunca apaga a pasta do feed; só o admin logado pode usar ?clear=1.
        if (String(req.query.clear || '') === '1' && !req.desktopPublisher && !req._desktopCleared) {
          for (const entry of fs.readdirSync(targetDir)) {
            fs.rmSync(path.join(targetDir, entry), { recursive: true, force: true });
          }
          req._desktopCleared = true;
        }
        cb(null, targetDir);
      } catch (err) {
        cb(err);
      }
    },
    filename(req, file, cb) {
      const safeName = String(file.originalname || 'file')
        .replace(/\\/g, '/')
        .split('/')
        .pop()
        .replace(/[^a-zA-Z0-9._-]/g, '_');
      cb(null, safeName || `file-${Date.now()}`);
    },
  }),
  // Só arquivos de feed Velopack; Setup/Portable/.pdb não entram.
  fileFilter(req, file, cb) {
    if (isFeedFileName(file.originalname)) return cb(null, true);
    cb(new Error(`Arquivo não permitido no feed: ${file.originalname}`));
  },
  limits: { fileSize: 150 * 1024 * 1024, files: 5 },
});

// Erros do multer (arquivo proibido, grande demais) viram 4xx com mensagem, não 500 com stack.
function uploadFeedFile(req, res, next) {
  upload.any()(req, res, (err) => {
    if (!err) return next();
    if (err.code === 'LIMIT_FILE_SIZE') {
      return res.status(413).json({ error: 'Arquivo maior que o limite de 150 MB.' });
    }
    return res.status(400).json({ error: err.message || 'Upload recusado.' });
  });
}

router.post(
  '/:slug/upload',
  requireDesktopPublisher,
  // any() (em uploadFeedFile) evita MulterError "Unexpected field" de clientes com nomes variados
  uploadFeedFile,
  async (req, res) => {
    try {
      const slug = sanitizeSlug(req.params.slug);
      if (!slug) {
        return res.status(400).json({ error: 'Slug inválido.' });
      }

      const uploaded = Array.isArray(req.files) ? req.files : [];
      const file = uploaded[0];
      if (!file) {
        return res.status(400).json({ error: 'Nenhum arquivo enviado (multipart).' });
      }

      console.log(
        `[Desktop] Upload GrillFlow slug=${slug} file=${file.filename} bytes=${file.size} by=${req.desktopPublisher || req.user?.email || req.user?.username}`
      );
      return res.json({
        ok: true,
        slug,
        feedUrl: `/desktop/grillflow/${slug}/`,
        file: { name: file.filename, bytes: file.size },
      });
    } catch (err) {
      console.error('[Desktop] Upload falhou:', err.message);
      return res.status(500).json({ error: err.message || 'Falha no upload.' });
    }
  }
);

// Painel (Triforce › Growth Restaurante › Versões do PDV): resumo do feed de cada slug.
router.get('/', requireAuth, requireFlowosAdmin, (req, res) => {
  const feeds = listFeedSlugs(DESKTOP_ROOT).map((slug) => ({
    slug,
    feedUrl: `/desktop/grillflow/${slug}/`,
    ...readFeedSummary(path.join(DESKTOP_ROOT, slug)),
  }));
  return res.json({ feeds });
});

router.get('/:slug/status', async (req, res) => {
  const slug = sanitizeSlug(req.params.slug);
  const targetDir = path.join(DESKTOP_ROOT, slug);
  if (!slug || !fs.existsSync(targetDir)) {
    return res.json({ slug, exists: false, files: [] });
  }
  const files = fs.readdirSync(targetDir).map((name) => {
    const st = fs.statSync(path.join(targetDir, name));
    return { name, bytes: st.size, mtime: st.mtime.toISOString() };
  });
  return res.json({
    slug,
    exists: true,
    files,
    feedUrl: `/desktop/grillflow/${slug}/`,
    ...readFeedSummary(targetDir),
  });
});

export default router;
