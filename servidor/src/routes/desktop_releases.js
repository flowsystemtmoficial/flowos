import express from 'express';
import fs from 'fs';
import path from 'path';
import multer from 'multer';
import { requireAuth } from '../auth.js';
import { requireGrillPlatformAdmin } from './grill_routes.js';
import { readFeedSummary, listFeedSlugs, isFeedFileName } from '../desktop/feed.js';
import { installerFileName, isValidVersion, readInstaller, pruneInstallers } from '../desktop/installer.js';
import { tokenMatches, resolvePublishToken } from '../desktop/publish_auth.js';
import { grillPool } from '../db_grill.js';
import { githubConfig, listBuildRuns, dispatchBuild, validateBuildRequest } from '../desktop/github_builds.js';

const router = express.Router();

const DESKTOP_ROOT = path.resolve('public/desktop/grillflow');
// Instalador (Setup.exe) por restaurante, fora da pasta do feed.
const SETUP_ROOT = path.resolve('public/desktop/grillflow-setup');

function installerInfo(slug) {
  const i = readInstaller(path.join(SETUP_ROOT, slug), slug);
  return i ? { ...i, url: `/desktop/grillflow-setup/${slug}/${i.name}` } : null;
}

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

// Instalador: enviado pela Action (ou admin) ao publicar; o painel mostra o botão de download.
const setupUpload = multer({
  storage: multer.diskStorage({
    destination(req, file, cb) {
      try {
        const dir = path.join(SETUP_ROOT, sanitizeSlug(req.params.slug));
        ensureDir(dir);
        cb(null, dir);
      } catch (err) {
        cb(err);
      }
    },
    // Nome temporário: o arquivo só ganha o nome final depois de completo (ninguém baixa pela metade).
    filename: (req, file, cb) => cb(null, `.upload-${Date.now()}.part`),
  }),
  limits: { fileSize: 300 * 1024 * 1024, files: 1 },
});

router.post(
  '/:slug/installer',
  requireDesktopPublisher,
  (req, res, next) => {
    const slug = sanitizeSlug(req.params.slug);
    if (!slug) return res.status(400).json({ error: 'Slug inválido.' });
    if (!isValidVersion(req.query.version)) return res.status(400).json({ error: 'Informe ?version=x.y.z.' });
    setupUpload.any()(req, res, (err) => {
      if (!err) return next();
      if (err.code === 'LIMIT_FILE_SIZE') return res.status(413).json({ error: 'Instalador maior que o limite de 300 MB.' });
      return res.status(400).json({ error: err.message || 'Upload recusado.' });
    });
  },
  (req, res) => {
    const slug = sanitizeSlug(req.params.slug);
    const version = String(req.query.version);
    const file = Array.isArray(req.files) ? req.files[0] : null;
    if (!file) return res.status(400).json({ error: 'Nenhum arquivo enviado (multipart).' });
    try {
      const dir = path.dirname(file.path);
      const name = installerFileName(slug, version);
      fs.renameSync(file.path, path.join(dir, name));
      pruneInstallers(dir, slug, name);
      console.log(`[Desktop] Instalador slug=${slug} version=${version} bytes=${file.size} by=${req.desktopPublisher || req.user?.email || req.user?.username}`);
      return res.json({ ok: true, slug, version, installer: installerInfo(slug) });
    } catch (err) {
      console.error('[Desktop] Instalador falhou:', err.message);
      return res.status(500).json({ error: err.message || 'Falha ao gravar o instalador.' });
    }
  },
);

// Painel (Triforce › Growth Restaurante › Versões do PDV): resumo do feed de cada slug.
router.get('/', requireAuth, requireFlowosAdmin, (req, res) => {
  const feeds = listFeedSlugs(DESKTOP_ROOT).map((slug) => ({
    slug,
    feedUrl: `/desktop/grillflow/${slug}/`,
    ...readFeedSummary(path.join(DESKTOP_ROOT, slug)),
    installer: installerInfo(slug),
  }));
  return res.json({ feeds });
});

// Builds do PDV na GitHub Action (os disparados pelo painel), para acompanhar o andamento.
router.get('/builds', requireAuth, requireFlowosAdmin, async (req, res) => {
  const cfg = githubConfig();
  if (!cfg.token) return res.json({ configured: false, runs: [] });
  try {
    return res.json({ configured: true, runs: await listBuildRuns(cfg) });
  } catch (err) {
    return res.status(err.status || 502).json({ error: err.message });
  }
});

// Dispara a Action que compila o PDV do restaurante. Com publish = true a própria Action
// publica o feed e os PCs atualizam sozinhos; sem publish só gera os artefatos no GitHub.
router.post('/:slug/build', requireAuth, requireFlowosAdmin, async (req, res) => {
  const slug = sanitizeSlug(req.params.slug);
  const version = String(req.body?.version ?? '').trim();
  const publish = req.body?.publish === true;
  const cfg = githubConfig();
  if (!cfg.token) {
    return res.status(503).json({ error: 'GITHUB_ACTIONS_TOKEN não configurado na VPS.' });
  }
  try {
    const org = slug ? await grillPool.query('SELECT 1 FROM organizations WHERE slug = $1 LIMIT 1', [slug]) : { rows: [] };
    if (org.rows.length === 0) return res.status(404).json({ error: `Restaurante "${slug}" não encontrado.` });

    const publishedVersion = readFeedSummary(path.join(DESKTOP_ROOT, slug)).version;
    const runs = await listBuildRuns(cfg);
    const problem = validateBuildRequest({ slug, version, publish, publishedVersion, runs });
    if (problem) return res.status(problem.includes('em andamento') ? 409 : 400).json({ error: problem });

    await dispatchBuild(cfg, { slug, version, publish });
    console.log(`[Desktop] Build disparado slug=${slug} version=${version} publish=${publish} by=${req.user?.email || req.user?.username}`);
    return res.status(202).json({
      ok: true,
      slug,
      version,
      publish,
      actionsUrl: `https://github.com/${cfg.repo}/actions/workflows/build-grillflow-desktop.yml`,
    });
  } catch (err) {
    console.error('[Desktop] Falha ao disparar build:', err.message);
    return res.status(err.status || 500).json({ error: err.message || 'Falha ao disparar o build.' });
  }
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
    installer: installerInfo(slug),
  });
});

export default router;
