import express from 'express';
import multer from 'multer';
import fs from 'fs';
import path from 'path';
import crypto from 'crypto';
import { requireAuth } from '../auth.js';

const router = express.Router();

// Gerenciamento (listar/forçar/apagar) é usado pelo FGA Admin logado — usa a sessão
// JWT normal (requireAuth), não o token estático de upload do CI (requireUploadToken).
// Mantém os dois modelos de auth separados: o token de upload nunca é embutido no app.
export function isFlowosAdminRole(role) {
  return role === 'flowos_admin' || role === 'alinhamento_admin';
}

function requireFlowosAdmin(req, res, next) {
  if (!isFlowosAdminRole(req.user?.role)) {
    return res.status(403).json({ error: 'Acesso restrito ao administrador FlowOS.' });
  }
  return next();
}

const DOWNLOADS_ROOT = path.resolve('public/downloads');
const APKS_DIR = path.join(DOWNLOADS_ROOT, 'apks');
const ICONS_DIR = path.join(DOWNLOADS_ROOT, 'icons');
const WINDOWS_DIR = path.join(DOWNLOADS_ROOT, 'windows');
const ANDROID_DIR = path.join(DOWNLOADS_ROOT, 'android');
const MANIFEST_PATH = path.join(DOWNLOADS_ROOT, 'manifest.json');
const WINDOWS_MANIFEST_PATH = path.join(DOWNLOADS_ROOT, 'windows-manifest.json');
const MAX_APK_BYTES = 350 * 1024 * 1024;
const MAX_WINDOWS_BYTES = 500 * 1024 * 1024;
const MAX_ICON_BYTES = 5 * 1024 * 1024;

function ensureDirs() {
  fs.mkdirSync(APKS_DIR, { recursive: true });
  fs.mkdirSync(ICONS_DIR, { recursive: true });
  fs.mkdirSync(WINDOWS_DIR, { recursive: true });
  fs.mkdirSync(ANDROID_DIR, { recursive: true });
}

function requireUploadToken(req, res, next) {
  const expected = process.env.APK_UPLOAD_TOKEN || process.env.MCP_SECRET_TOKEN || '';
  if (!expected) {
    return res.status(503).json({ error: 'APK_UPLOAD_TOKEN/MCP_SECRET_TOKEN não configurado' });
  }

  const auth = req.headers.authorization || '';
  const headerToken = req.headers['x-apk-upload-token'];
  let token = '';
  if (auth.startsWith('Bearer ')) token = auth.slice(7).trim();
  else if (typeof headerToken === 'string') token = headerToken.trim();

  if (!token || token !== expected) {
    return res.status(401).json({ error: 'Não autorizado' });
  }
  return next();
}

function safeApkFilename(raw) {
  const base = path.basename(String(raw || '')).toLowerCase();
  if (!/^[a-z0-9][a-z0-9._-]{0,120}\.apk$/.test(base)) return null;
  return base;
}

function safeIconFilename(raw) {
  const base = path.basename(String(raw || '')).toLowerCase();
  if (!/^[a-z0-9][a-z0-9._-]{0,80}\.(png|jpe?g|webp|svg|ico)$/.test(base)) return null;
  return base;
}

function safeSlug(raw) {
  const slug = String(raw || '')
    .toLowerCase()
    .replace(/[^a-z0-9-]+/g, '-')
    .replace(/^-+|-+$/g, '');
  if (!slug || slug.length > 64) return null;
  return slug;
}

/** RELEASES, Setup.exe, *.nupkg, assets Velopack */
function safeWindowsFilename(raw) {
  const base = path.basename(String(raw || ''));
  if (base === 'RELEASES' || /^RELEASES[-a-z0-9]*$/i.test(base)) return base;
  if (/^[a-zA-Z0-9][a-zA-Z0-9._-]{0,200}\.(nupkg|exe|json|zip|msi|msix|yaml|yml|txt|svg|png|ico)$/i.test(base)) {
    return base;
  }
  return null;
}

function readManifest() {
  if (!fs.existsSync(MANIFEST_PATH)) {
    return { updatedAt: new Date().toISOString(), apps: [] };
  }
  try {
    return JSON.parse(fs.readFileSync(MANIFEST_PATH, 'utf8'));
  } catch {
    return { updatedAt: new Date().toISOString(), apps: [] };
  }
}

function writeManifest(manifest) {
  ensureDirs();
  fs.writeFileSync(MANIFEST_PATH, `${JSON.stringify(manifest, null, 2)}\n`);
}

function readWindowsManifest() {
  if (!fs.existsSync(WINDOWS_MANIFEST_PATH)) {
    return { updatedAt: new Date().toISOString(), apps: [] };
  }
  try {
    return JSON.parse(fs.readFileSync(WINDOWS_MANIFEST_PATH, 'utf8'));
  } catch {
    return { updatedAt: new Date().toISOString(), apps: [] };
  }
}

function writeWindowsManifest(manifest) {
  ensureDirs();
  fs.writeFileSync(WINDOWS_MANIFEST_PATH, `${JSON.stringify(manifest, null, 2)}\n`);
}

function upsertManifestEntry(entry) {
  const manifest = readManifest();
  const previous = (manifest.apps || []).find((app) => app.id === entry.id);
  if (previous?.logo && !entry.logo) entry.logo = previous.logo;
  manifest.apps = (manifest.apps || []).filter((app) => app.id !== entry.id);
  manifest.apps.push(entry);
  manifest.apps.sort((a, b) => {
    if (!!a.featured !== !!b.featured) return a.featured ? -1 : 1;
    return new Date(b.updatedAt).getTime() - new Date(a.updatedAt).getTime();
  });
  manifest.updatedAt = new Date().toISOString();
  writeManifest(manifest);
  return manifest;
}

function upsertWindowsManifestEntry(entry) {
  const manifest = readWindowsManifest();
  manifest.apps = (manifest.apps || []).filter((app) => app.id !== entry.id);
  manifest.apps.push(entry);
  manifest.apps.sort((a, b) => {
    return new Date(b.updatedAt).getTime() - new Date(a.updatedAt).getTime();
  });
  manifest.updatedAt = new Date().toISOString();
  writeWindowsManifest(manifest);
  return manifest;
}

const upload = multer({
  storage: multer.diskStorage({
    destination: (_req, _file, cb) => {
      ensureDirs();
      cb(null, APKS_DIR);
    },
    filename: (_req, _file, cb) => {
      cb(null, `.tmp-${Date.now()}-${crypto.randomBytes(6).toString('hex')}.apk`);
    },
  }),
  limits: { fileSize: MAX_APK_BYTES, files: 1 },
  fileFilter: (_req, file, cb) => {
    const ok =
      file.mimetype === 'application/vnd.android.package-archive' ||
      file.mimetype === 'application/octet-stream' ||
      (file.originalname || '').toLowerCase().endsWith('.apk');
    cb(ok ? null : new Error('Apenas arquivos .apk'), ok);
  },
});

const windowsUpload = multer({
  storage: multer.diskStorage({
    destination: (_req, _file, cb) => {
      ensureDirs();
      cb(null, WINDOWS_DIR);
    },
    filename: (_req, _file, cb) => {
      cb(null, `.tmp-${Date.now()}-${crypto.randomBytes(6).toString('hex')}`);
    },
  }),
  limits: { fileSize: MAX_WINDOWS_BYTES, files: 1 },
});

const androidOtaUpload = multer({
  storage: multer.diskStorage({
    destination: (_req, _file, cb) => {
      ensureDirs();
      cb(null, ANDROID_DIR);
    },
    filename: (_req, _file, cb) => {
      cb(null, `.tmp-${Date.now()}-${crypto.randomBytes(6).toString('hex')}.apk`);
    },
  }),
  limits: { fileSize: MAX_APK_BYTES, files: 1 },
  fileFilter: (_req, file, cb) => {
    const ok =
      file.mimetype === 'application/vnd.android.package-archive' ||
      file.mimetype === 'application/octet-stream' ||
      (file.originalname || '').toLowerCase().endsWith('.apk');
    cb(ok ? null : new Error('Apenas arquivos .apk'), ok);
  },
});

const iconUpload = multer({
  storage: multer.diskStorage({
    destination: (_req, _file, cb) => {
      ensureDirs();
      cb(null, ICONS_DIR);
    },
    filename: (_req, _file, cb) => {
      cb(null, `.tmp-${Date.now()}-${crypto.randomBytes(6).toString('hex')}`);
    },
  }),
  limits: { fileSize: MAX_ICON_BYTES, files: 1 },
  fileFilter: (_req, file, cb) => {
    const name = (file.originalname || '').toLowerCase();
    const ok =
      /^image\/(png|jpe?g|webp|svg\+xml|x-icon|vnd.microsoft.icon)$/.test(file.mimetype || '') ||
      /\.(png|jpe?g|webp|svg|ico)$/.test(name);
    cb(ok ? null : new Error('Apenas imagens de ícone'), ok);
  },
});

function publicBase(req) {
  const envBase = (process.env.APK_PUBLIC_BASE_URL || process.env.VPS_API_URL || '').replace(/\/$/, '');
  if (envBase) return envBase;
  const proto = (req.headers['x-forwarded-proto'] || req.protocol || 'https').toString().split(',')[0].trim();
  const host = (req.headers['x-forwarded-host'] || req.headers.host || 'api.fgaos.com.br')
    .toString()
    .split(',')[0]
    .trim();
  return `${proto}://${host}`;
}

router.post('/apk', requireUploadToken, (req, res) => {
  upload.single('file')(req, res, (err) => {
    if (err) {
      const status = err.code === 'LIMIT_FILE_SIZE' ? 413 : 400;
      return res.status(status).json({ error: err.message || 'Falha no upload' });
    }
    if (!req.file) return res.status(400).json({ error: 'Campo file obrigatório' });

    const filename =
      safeApkFilename(req.body?.filename) ||
      safeApkFilename(req.file.originalname);
    if (!filename) {
      try { fs.unlinkSync(req.file.path); } catch (_) {}
      return res.status(400).json({ error: 'filename inválido (use slug.apk)' });
    }

    const finalPath = path.join(APKS_DIR, filename);
    try {
      if (fs.existsSync(finalPath)) fs.unlinkSync(finalPath);
      fs.renameSync(req.file.path, finalPath);
    } catch (e) {
      try { fs.unlinkSync(req.file.path); } catch (_) {}
      return res.status(500).json({ error: `Falha ao salvar APK: ${e.message}` });
    }

    let entry = null;
    if (req.body?.entry) {
      try {
        entry = typeof req.body.entry === 'string' ? JSON.parse(req.body.entry) : req.body.entry;
      } catch {
        return res.status(400).json({ error: 'entry JSON inválido' });
      }
    }

    const fileUrl = `${publicBase(req)}/downloads/apks/${filename}`;
    const sizeBytes = fs.statSync(finalPath).size;

    if (entry && typeof entry === 'object') {
      entry.file = fileUrl;
      entry.sizeBytes = sizeBytes;
      entry.updatedAt = entry.updatedAt || new Date().toISOString();
      if (!entry.id) entry.id = filename.replace(/\.apk$/i, '');
      if (!entry.slug) {
        entry.slug = String(entry.id).replace(/-arm64-v8a$|-armeabi-v7a$|-x86_64$/i, '');
      }
      upsertManifestEntry(entry);
    }

    return res.json({
      ok: true,
      filename,
      url: fileUrl,
      sizeBytes,
      manifestUpdated: Boolean(entry),
    });
  });
});

router.post('/icon', requireUploadToken, (req, res) => {
  iconUpload.single('file')(req, res, (err) => {
    if (err) {
      const status = err.code === 'LIMIT_FILE_SIZE' ? 413 : 400;
      return res.status(status).json({ error: err.message || 'Falha no upload' });
    }
    if (!req.file) return res.status(400).json({ error: 'Campo file obrigatório' });

    const filename =
      safeIconFilename(req.body?.filename) ||
      safeIconFilename(req.file.originalname);
    if (!filename) {
      try { fs.unlinkSync(req.file.path); } catch (_) {}
      return res.status(400).json({ error: 'filename inválido (use slug.png)' });
    }

    const finalPath = path.join(ICONS_DIR, filename);
    try {
      if (fs.existsSync(finalPath)) fs.unlinkSync(finalPath);
      fs.renameSync(req.file.path, finalPath);
    } catch (e) {
      try { fs.unlinkSync(req.file.path); } catch (_) {}
      return res.status(500).json({ error: `Falha ao salvar ícone: ${e.message}` });
    }

    const fileUrl = `${publicBase(req)}/downloads/icons/${filename}`;
    const sizeBytes = fs.statSync(finalPath).size;
    return res.json({ ok: true, filename, url: fileUrl, sizeBytes });
  });
});

router.put('/manifest', requireUploadToken, express.json({ limit: '2mb' }), (req, res) => {
  const body = req.body;
  if (!body || typeof body !== 'object' || !Array.isArray(body.apps)) {
    return res.status(400).json({ error: 'Body deve ser { apps: [...] }' });
  }
  const manifest = {
    updatedAt: new Date().toISOString(),
    apps: body.apps,
  };
  writeManifest(manifest);
  return res.json({ ok: true, count: manifest.apps.length, updatedAt: manifest.updatedAt });
});

/**
 * Upload de um arquivo Velopack para /downloads/windows/{slug}/
 * Campos: slug, filename (opcional), file, entry (JSON opcional no último arquivo)
 */
router.post('/windows', requireUploadToken, (req, res) => {
  windowsUpload.single('file')(req, res, (err) => {
    if (err) {
      const status = err.code === 'LIMIT_FILE_SIZE' ? 413 : 400;
      return res.status(status).json({ error: err.message || 'Falha no upload' });
    }
    if (!req.file) return res.status(400).json({ error: 'Campo file obrigatório' });

    const slug = safeSlug(req.body?.slug);
    if (!slug) {
      try { fs.unlinkSync(req.file.path); } catch (_) {}
      return res.status(400).json({ error: 'slug inválido' });
    }

    const filename =
      safeWindowsFilename(req.body?.filename) ||
      safeWindowsFilename(req.file.originalname);
    if (!filename) {
      try { fs.unlinkSync(req.file.path); } catch (_) {}
      return res.status(400).json({ error: 'filename inválido para Velopack' });
    }

    const destDir = path.join(WINDOWS_DIR, slug);
    fs.mkdirSync(destDir, { recursive: true });
    const finalPath = path.join(destDir, filename);

    try {
      if (fs.existsSync(finalPath)) fs.unlinkSync(finalPath);
      fs.renameSync(req.file.path, finalPath);
    } catch (e) {
      try { fs.unlinkSync(req.file.path); } catch (_) {}
      return res.status(500).json({ error: `Falha ao salvar: ${e.message}` });
    }

    const fileUrl = `${publicBase(req)}/downloads/windows/${slug}/${encodeURIComponent(filename)}`;
    const sizeBytes = fs.statSync(finalPath).size;

    let entry = null;
    if (req.body?.entry) {
      try {
        entry = typeof req.body.entry === 'string' ? JSON.parse(req.body.entry) : req.body.entry;
      } catch {
        return res.status(400).json({ error: 'entry JSON inválido' });
      }
    }

    if (entry && typeof entry === 'object') {
      entry.id = entry.id || slug;
      entry.slug = slug;
      entry.updateUrl = `${publicBase(req)}/downloads/windows/${slug}/`;
      entry.setupUrl = entry.setupUrl || null;
      entry.updatedAt = entry.updatedAt || new Date().toISOString();
      upsertWindowsManifestEntry(entry);
    }

    return res.json({
      ok: true,
      slug,
      filename,
      url: fileUrl,
      sizeBytes,
      updateUrl: `${publicBase(req)}/downloads/windows/${slug}/`,
    });
  });
});

router.put('/windows-manifest', requireUploadToken, express.json({ limit: '2mb' }), (req, res) => {
  const body = req.body;
  if (!body || typeof body !== 'object' || !Array.isArray(body.apps)) {
    return res.status(400).json({ error: 'Body deve ser { apps: [...] }' });
  }
  const manifest = {
    updatedAt: new Date().toISOString(),
    apps: body.apps,
  };
  writeWindowsManifest(manifest);
  return res.json({ ok: true, count: manifest.apps.length, updatedAt: manifest.updatedAt });
});

/**
 * OTA FitFlow white-label: /downloads/android/{slug}/app.apk + latest.json
 * Campos: slug, versionCode, versionName, force (opcional), file
 */
router.post('/android', requireUploadToken, (req, res) => {
  androidOtaUpload.single('file')(req, res, (err) => {
    if (err) {
      const status = err.code === 'LIMIT_FILE_SIZE' ? 413 : 400;
      return res.status(status).json({ error: err.message || 'Falha no upload' });
    }
    if (!req.file) return res.status(400).json({ error: 'Campo file obrigatório' });

    const slug = safeSlug(req.body?.slug);
    if (!slug) {
      try { fs.unlinkSync(req.file.path); } catch (_) {}
      return res.status(400).json({ error: 'slug inválido' });
    }

    const versionCode = Number.parseInt(String(req.body?.versionCode ?? ''), 10);
    if (!Number.isFinite(versionCode) || versionCode < 1) {
      try { fs.unlinkSync(req.file.path); } catch (_) {}
      return res.status(400).json({ error: 'versionCode inválido' });
    }

    const versionName = String(req.body?.versionName || versionCode).trim() || String(versionCode);
    const forceRaw = String(req.body?.force ?? 'false').toLowerCase();
    const force = forceRaw === '1' || forceRaw === 'true' || forceRaw === 'yes';
    const releaseNotes = String(req.body?.releaseNotes ?? '').trim();

    const destDir = path.join(ANDROID_DIR, slug);
    fs.mkdirSync(destDir, { recursive: true });
    const finalPath = path.join(destDir, 'app.apk');
    const latestPath = path.join(destDir, 'latest.json');

    try {
      if (fs.existsSync(finalPath)) fs.unlinkSync(finalPath);
      fs.renameSync(req.file.path, finalPath);
    } catch (e) {
      try { fs.unlinkSync(req.file.path); } catch (_) {}
      return res.status(500).json({ error: `Falha ao salvar APK: ${e.message}` });
    }

    const base = publicBase(req);
    const apkUrl = `${base}/downloads/android/${slug}/app.apk`;
    const latestUrl = `${base}/downloads/android/${slug}/latest.json`;
    const sizeBytes = fs.statSync(finalPath).size;
    const updatedAt = new Date().toISOString();

    const latest = {
      slug,
      versionCode,
      versionName,
      apkUrl,
      force,
      releaseNotes,
      sizeBytes,
      updatedAt,
    };

    try {
      fs.writeFileSync(latestPath, `${JSON.stringify(latest, null, 2)}\n`);
    } catch (e) {
      return res.status(500).json({ error: `Falha ao escrever latest.json: ${e.message}` });
    }

    return res.json({
      ok: true,
      slug,
      versionCode,
      versionName,
      force,
      releaseNotes,
      apkUrl,
      latestUrl,
      sizeBytes,
      updatedAt,
    });
  });
});

function readAndroidLatest(slug) {
  const latestPath = path.join(ANDROID_DIR, slug, 'latest.json');
  if (!fs.existsSync(latestPath)) return null;
  try {
    return JSON.parse(fs.readFileSync(latestPath, 'utf8'));
  } catch {
    return null;
  }
}

/**
 * GET /admin/downloads/android/public — lista pública (sem auth) dos APKs Android
 * publicados, para a página de downloads do site. Só expõe dados já públicos
 * (os mesmos de /downloads/android/{slug}/latest.json) e só lista quem tem app.apk.
 */
router.get('/android/public', (_req, res) => {
  ensureDirs();
  let slugs = [];
  try {
    slugs = fs
      .readdirSync(ANDROID_DIR, { withFileTypes: true })
      .filter((d) => d.isDirectory())
      .map((d) => d.name);
  } catch (e) {
    return res.status(500).json({ error: `Falha ao listar releases: ${e.message}` });
  }

  const apps = slugs
    .filter((slug) => fs.existsSync(path.join(ANDROID_DIR, slug, 'app.apk')))
    .map((slug) => readAndroidLatest(slug))
    .filter((entry) => entry !== null)
    .map(({ slug, versionCode, versionName, apkUrl, sizeBytes, updatedAt }) => ({
      slug,
      versionCode,
      versionName,
      apkUrl,
      sizeBytes,
      updatedAt,
    }))
    .sort((a, b) => new Date(b.updatedAt).getTime() - new Date(a.updatedAt).getTime());

  res.set('Cache-Control', 'public, max-age=60');
  return res.json({ apps });
});

/**
 * GET /admin/downloads/android — lista todos os releases OTA Android publicados
 * (um por slug white-label). Usado pela tela de gerenciamento no FGA Admin.
 */
router.get('/android', requireAuth, requireFlowosAdmin, (_req, res) => {
  ensureDirs();
  let slugs = [];
  try {
    slugs = fs
      .readdirSync(ANDROID_DIR, { withFileTypes: true })
      .filter((d) => d.isDirectory())
      .map((d) => d.name);
  } catch (e) {
    return res.status(500).json({ error: `Falha ao listar releases: ${e.message}` });
  }

  const apps = slugs
    .map((slug) => readAndroidLatest(slug))
    .filter((entry) => entry !== null)
    .sort((a, b) => new Date(b.updatedAt).getTime() - new Date(a.updatedAt).getTime());

  return res.json({ apps });
});

/**
 * PATCH /admin/downloads/android/:slug — atualiza "force update" e/ou "releaseNotes"
 * de um release já publicado, sem precisar reenviar o APK inteiro.
 */
router.patch('/android/:slug', requireAuth, requireFlowosAdmin, express.json(), (req, res) => {
  const slug = safeSlug(req.params.slug);
  if (!slug) return res.status(400).json({ error: 'slug inválido' });

  const latest = readAndroidLatest(slug);
  if (!latest) return res.status(404).json({ error: `Nenhum release OTA publicado para '${slug}'.` });

  const hasForce = typeof req.body?.force === 'boolean';
  const hasNotes = typeof req.body?.releaseNotes === 'string';
  if (!hasForce && !hasNotes) {
    return res.status(400).json({ error: 'Informe force (boolean) ou releaseNotes (string).' });
  }

  if (hasForce) latest.force = req.body.force;
  if (hasNotes) latest.releaseNotes = req.body.releaseNotes.trim();
  latest.updatedAt = new Date().toISOString();

  try {
    fs.writeFileSync(path.join(ANDROID_DIR, slug, 'latest.json'), `${JSON.stringify(latest, null, 2)}\n`);
  } catch (e) {
    return res.status(500).json({ error: `Falha ao atualizar latest.json: ${e.message}` });
  }

  return res.json(latest);
});

/**
 * POST /admin/downloads/android/trigger-build — dispara o workflow do GitHub Actions
 * para compilar e publicar o APK FitFlow (padrão ou white-label) com auto-incremento de versionCode.
 */
router.post('/android/trigger-build', requireAuth, requireFlowosAdmin, express.json(), async (req, res) => {
  const slug = safeSlug(req.body?.slug || 'fitflow');
  if (!slug) return res.status(400).json({ error: 'slug inválido' });

  const ghToken = (process.env.GITHUB_ACTIONS_TOKEN || process.env.GITHUB_TOKEN || '').trim();
  if (!ghToken) {
    return res.status(503).json({
      error: 'GITHUB_ACTIONS_TOKEN não configurado na VPS. Adicione GITHUB_ACTIONS_TOKEN no .env do servidor para disparar builds na nuvem.',
    });
  }

  const latest = readAndroidLatest(slug);
  const currentCode = Number(latest?.versionCode) || 0;
  const requestedCode = Number.parseInt(String(req.body?.versionCode ?? '1'), 10) || 1;
  const autoIncrement = req.body?.autoIncrement !== false;
  const nextVersionCode = autoIncrement ? Math.max(currentCode + 1, requestedCode) : Math.max(1, requestedCode);
  const versionName = String(req.body?.versionName || latest?.versionName || '1.0.0').trim() || '1.0.0';
  const force = req.body?.force === true;
  const releaseNotes = String(req.body?.releaseNotes || '').trim();

  const repo = (process.env.GITHUB_REPO || 'flowsystemtmoficial/flowos').trim();
  const ref = (process.env.GITHUB_REF || 'main').trim();
  const isSentinela =
    slug === 'sentinelagps' ||
    slug.startsWith('sentinela') ||
    slug === 'tracker' ||
    req.body?.platform === 'sentinela';
  const isAutoflow =
    slug === 'autoflow' ||
    slug.startsWith('autoflow') ||
    req.body?.platform === 'autoflow';
  const isImobGrowth =
    slug === 'imobgrowth' ||
    slug.startsWith('imobgrowth') ||
    req.body?.platform === 'imobgrowth';
  const isGrillflow =
    slug === 'grillflow' ||
    slug.startsWith('grillflow') ||
    req.body?.platform === 'grillflow';
  const isCorretorLink =
    !isImobGrowth && (slug === 'corretorlink' ||
    slug.startsWith('corretor') ||
    req.body?.platform === 'corretorlink');
  const isBioflow =
    slug === 'bioflow' ||
    slug.startsWith('bioflow') ||
    req.body?.platform === 'bioflow';
  const isTriforce =
    slug === 'triforce' ||
    slug === 'alinhamento' ||
    req.body?.platform === 'triforce';
  const workflowFile = isSentinela
    ? 'build-sentinela-apk.yml'
    : isAutoflow
      ? 'build-autoflow-apk.yml'
      : isImobGrowth
        ? 'build-imobgrowth-apk.yml'
        : isGrillflow
        ? 'build-grillflow-apk.yml'
        : isCorretorLink
        ? 'build-corretorlink-apk.yml'
        : isBioflow
          ? 'build-bioflow-apk.yml'
          : isTriforce
            ? 'build-triforce-apk.yml'
            : 'build-fitflow-apk.yml';

  const orgSlugInput = (isImobGrowth || isGrillflow)
    ? String(req.body?.orgSlug || '').trim().toLowerCase()
    : '';
  if (orgSlugInput && !/^[a-z0-9][a-z0-9-]{0,59}$/.test(orgSlugInput)) {
    return res.status(400).json({ error: 'orgSlug inválido' });
  }

  const inputs = (isSentinela || isAutoflow || isImobGrowth || isGrillflow || isCorretorLink || isBioflow || isTriforce)
    ? {
        slug,
        versionName,
        versionCode: String(nextVersionCode),
        force: force ? 'true' : 'false',
        releaseNotes,
        ...((isImobGrowth || isGrillflow) ? { orgSlug: orgSlugInput } : {}),
      }
    : {
        slug,
        versionName,
        versionCode: String(nextVersionCode),
        force: force ? 'true' : 'false',
        releaseNotes,
        appName: String(req.body?.appName || '').trim(),
        packageId: String(req.body?.packageId || '').trim(),
        primaryColor: String(req.body?.primaryColor || '').replace('#', '').trim(),
        secondaryColor: String(req.body?.secondaryColor || '').replace('#', '').trim(),
      };

  try {
    const ghRes = await fetch(
      `https://api.github.com/repos/${repo}/actions/workflows/${workflowFile}/dispatches`,
      {
        method: 'POST',
        headers: {
          Accept: 'application/vnd.github+json',
          Authorization: `Bearer ${ghToken}`,
          'User-Agent': 'FlowOS-VPS',
          'X-GitHub-Api-Version': '2022-11-28',
        },
        body: JSON.stringify({ ref, inputs }),
      }
    );

    if (!ghRes.ok) {
      const txt = await ghRes.text().catch(() => '');
      return res.status(502).json({
        error: `GitHub Actions retornou HTTP ${ghRes.status}: ${txt || ghRes.statusText}`,
      });
    }

    return res.json({
      ok: true,
      slug,
      versionName,
      versionCode: nextVersionCode,
      force,
      releaseNotes,
      workflowUrl: `https://github.com/${repo}/actions/workflows/${workflowFile}`,
    });
  } catch (e) {
    return res.status(500).json({ error: `Falha ao acionar GitHub Actions: ${e.message}` });
  }
});

/**
 * GET /admin/downloads/android/builds — lista as execuções recentes do workflow
 * build-fitflow-apk.yml no GitHub Actions para acompanhamento em tempo real no Triforce.
 */
router.get('/android/builds', requireAuth, requireFlowosAdmin, async (req, res) => {
  const ghToken = (process.env.GITHUB_ACTIONS_TOKEN || process.env.GITHUB_TOKEN || '').trim();
  if (!ghToken) {
    return res.json({ ok: true, runs: [] });
  }

  const repo = (process.env.GITHUB_REPO || 'flowsystemtmoficial/flowos').trim();
  const wfParam = String(req.query?.workflow || '').trim().toLowerCase();
  const workflowFile = wfParam === 'sentinela'
    ? 'build-sentinela-apk.yml'
    : wfParam === 'autoflow'
      ? 'build-autoflow-apk.yml'
      : wfParam === 'imobgrowth'
        ? 'build-imobgrowth-apk.yml'
      : wfParam === 'grillflow'
        ? 'build-grillflow-apk.yml'
      : wfParam === 'corretorlink'
        ? 'build-corretorlink-apk.yml'
        : wfParam === 'bioflow'
          ? 'build-bioflow-apk.yml'
          : wfParam === 'triforce'
            ? 'build-triforce-apk.yml'
            : 'build-fitflow-apk.yml';
  const ghHeaders = {
    Accept: 'application/vnd.github+json',
    Authorization: `Bearer ${ghToken}`,
    'User-Agent': 'FlowOS-VPS',
    'X-GitHub-Api-Version': '2022-11-28',
  };

  try {
    const runsRes = await fetch(
      `https://api.github.com/repos/${repo}/actions/workflows/${workflowFile}/runs?per_page=6`,
      { headers: ghHeaders }
    );
    if (!runsRes.ok) {
      return res.status(502).json({ error: `GitHub Actions HTTP ${runsRes.status}` });
    }
    const runsData = await runsRes.json();
    const rawRuns = Array.isArray(runsData?.workflow_runs) ? runsData.workflow_runs : [];

    const runs = await Promise.all(
      rawRuns.map(async (r) => {
        let currentStep = null;
        let completedSteps = 0;
        let totalSteps = 0;

        if (r.status === 'in_progress' || r.status === 'queued') {
          try {
            const jobsRes = await fetch(
              `https://api.github.com/repos/${repo}/actions/runs/${r.id}/jobs`,
              { headers: ghHeaders }
            );
            if (jobsRes.ok) {
              const jobsData = await jobsRes.json();
              const job = Array.isArray(jobsData?.jobs) ? jobsData.jobs[0] : null;
              const steps = Array.isArray(job?.steps) ? job.steps : [];
              totalSteps = steps.length;
              completedSteps = steps.filter((s) => s.status === 'completed').length;
              const active = steps.find((s) => s.status === 'in_progress');
              currentStep = active?.name || (r.status === 'queued' ? 'Aguardando runner...' : null);
            }
          } catch {
            // ignora erro ao buscar detalhe de steps
          }
        }

        return {
          id: r.id,
          runNumber: r.run_number,
          status: r.status, // queued | in_progress | completed
          conclusion: r.conclusion, // success | failure | cancelled | null
          displayTitle: r.display_title || r.name || 'Build FitFlow APK',
          createdAt: r.created_at,
          updatedAt: r.updated_at,
          htmlUrl: r.html_url,
          currentStep,
          completedSteps,
          totalSteps,
        };
      })
    );

    return res.json({ ok: true, runs });
  } catch (e) {
    return res.status(500).json({ error: `Falha ao consultar builds: ${e.message}` });
  }
});

/**
 * DELETE /admin/downloads/android/:slug — despublica o OTA de um slug (remove o
 * APK e o latest.json). Não afeta apps já instalados, só o feed de atualização.
 */
router.delete('/android/:slug', requireAuth, requireFlowosAdmin, (req, res) => {
  const slug = safeSlug(req.params.slug);
  if (!slug) return res.status(400).json({ error: 'slug inválido' });

  const dir = path.join(ANDROID_DIR, slug);
  if (!fs.existsSync(dir)) {
    return res.status(404).json({ error: `Nenhum release OTA publicado para '${slug}'.` });
  }

  try {
    fs.rmSync(dir, { recursive: true, force: true });
  } catch (e) {
    return res.status(500).json({ error: `Falha ao remover release: ${e.message}` });
  }

  return res.json({ ok: true, slug });
});

router.get('/health', (_req, res) => {
  ensureDirs();
  const manifest = readManifest();
  const winManifest = readWindowsManifest();
  let androidSlugs = 0;
  try {
    androidSlugs = fs
      .readdirSync(ANDROID_DIR, { withFileTypes: true })
      .filter((d) => d.isDirectory())
      .length;
  } catch (_) {}
  res.json({
    ok: true,
    apps: (manifest.apps || []).length,
    windowsApps: (winManifest.apps || []).length,
    androidSlugs,
    updatedAt: manifest.updatedAt || null,
  });
});

export default router;
