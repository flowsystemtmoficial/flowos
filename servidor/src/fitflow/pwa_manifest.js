const FIGHTFLOW_NAME = 'FitFlow';
const FIGHTFLOW_DESCRIPTION =
  'Gestão inteligente para sua academia de artes marciais';
const FIGHTFLOW_BRAND_COLOR = '#FF5500';
const FIGHTFLOW_SPLASH_BACKGROUND = '#050505';

const RESERVED_SUBDOMAINS = new Set(['www', 'admin', 'app']);
const MAIN_DOMAIN = 'fightflowtm.com.br';

function resolveCtSlugFromHost(host) {
  const hostname = (host || '').split(':')[0].toLowerCase().trim();
  if (!hostname) return null;

  const parts = hostname.split('.');

  if (hostname === 'localhost' || hostname.endsWith('.localhost')) {
    if (parts.length > 1 && !RESERVED_SUBDOMAINS.has(parts[0])) return parts[0];
    return null;
  }

  if (hostname.endsWith('.vercel.app')) {
    if (parts.length > 3 && !RESERVED_SUBDOMAINS.has(parts[0])) return parts[0];
    return null;
  }

  if (hostname.endsWith(MAIN_DOMAIN)) {
    if (parts.length < 4) return null;
    const sub = parts[0];
    if (!sub || RESERVED_SUBDOMAINS.has(sub)) return null;
    return sub;
  }

  if (
    hostname === 'www' ||
    hostname.startsWith('admin.') ||
    hostname.startsWith('app.')
  ) {
    return null;
  }

  return hostname;
}

function isHttpUrl(value) {
  return value.startsWith('http://') || value.startsWith('https://');
}

function isSvgUrl(value) {
  const normalized = (value.split('?')[0] || '').toLowerCase();
  return normalized.endsWith('.svg');
}

const VPS_ASSET_HOSTS = new Set([
  '167.172.136.42',
  'api.fgaos.com.br',
  'api.fitflow.com.br',
]);

/**
 * Reescreve URLs de uploads da VPS para o mesmo host HTTPS do CT
 * (ex.: https://lobomauteam.fightflowtm.com.br/uploads/...).
 * Necessário para ícones PWA — browsers bloqueiam http:// em páginas https.
 */
function resolvePublicAssetUrl(origin, rawUrl) {
  if (!rawUrl || typeof rawUrl !== 'string') return null;
  const trimmed = rawUrl.trim();
  if (!trimmed || !isHttpUrl(trimmed)) return null;

  try {
    const parsed = new URL(trimmed);
    const base = origin.replace(/\/$/, '');

    if (parsed.pathname.startsWith('/uploads/')) {
      const requestHost = new URL(base).hostname;
      if (VPS_ASSET_HOSTS.has(parsed.hostname) || parsed.hostname === requestHost) {
        return `${base}${parsed.pathname}`;
      }
    }
  } catch (_) {
    return null;
  }

  if (trimmed.startsWith('http://')) {
    return trimmed.replace('http://', 'https://');
  }

  return trimmed;
}

function guessImageMimeType(url) {
  const normalized = (url.split('?')[0] || '').toLowerCase();
  if (normalized.endsWith('.png')) return 'image/png';
  if (normalized.endsWith('.jpg') || normalized.endsWith('.jpeg')) return 'image/jpeg';
  if (normalized.endsWith('.webp')) return 'image/webp';
  if (normalized.endsWith('.gif')) return 'image/gif';
  return 'image/png';
}

function truncateShortName(name, maxLength = 12) {
  const trimmed = name.trim();
  if (trimmed.length <= maxLength) return trimmed;
  return `${trimmed.slice(0, maxLength - 1).trim()}…`;
}

function buildFightFlowIcons(origin) {
  const base = origin.replace(/\/$/, '');
  return [
    { src: `${base}/icons/Icon-192.png`, sizes: '192x192', type: 'image/png', purpose: 'any' },
    { src: `${base}/icons/Icon-512.png`, sizes: '512x512', type: 'image/png', purpose: 'any' },
    {
      src: `${base}/icons/Icon-maskable-512.png`,
      sizes: '512x512',
      type: 'image/png',
      purpose: 'maskable',
    },
  ];
}

function buildCtIcons(origin, logoUrl) {
  const resolved = resolvePublicAssetUrl(origin, logoUrl);
  if (resolved && !isSvgUrl(resolved)) {
    const type = guessImageMimeType(resolved);
    return [
      { src: resolved, sizes: '192x192', type, purpose: 'any' },
      { src: resolved, sizes: '512x512', type, purpose: 'any' },
      { src: resolved, sizes: '512x512', type, purpose: 'maskable' },
    ];
  }
  return buildFightFlowIcons(origin);
}

function buildFightFlowManifest(origin) {
  const base = origin.replace(/\/$/, '');
  return {
    name: FIGHTFLOW_NAME,
    short_name: FIGHTFLOW_NAME,
    description: FIGHTFLOW_DESCRIPTION,
    id: '/',
    theme_color: FIGHTFLOW_BRAND_COLOR,
    background_color: FIGHTFLOW_SPLASH_BACKGROUND,
    display: 'standalone',
    display_override: ['fullscreen', 'standalone', 'minimal-ui'],
    orientation: 'portrait',
    scope: '/',
    start_url: '/',
    prefer_related_applications: false,
    icons: buildFightFlowIcons(origin),
    apple_touch_icon: `${base}/api/fitflow/apple-touch-icon`,
  };
}

function buildCtManifest(origin, org) {
  const rawName = (org.app_name || org.name || FIGHTFLOW_NAME).trim();
  const name = rawName.toUpperCase();
  const description = `App ${rawName} — artes marciais, turmas e matrículas.`;
  const themeColor = org.primary_color
    ? `#${String(org.primary_color).replace('#', '')}`
    : FIGHTFLOW_BRAND_COLOR;
  const base = origin.replace(/\/$/, '');

  return {
    name,
    short_name: truncateShortName(name),
    description,
    id: '/',
    theme_color: themeColor,
    background_color: FIGHTFLOW_SPLASH_BACKGROUND,
    display: 'standalone',
    display_override: ['fullscreen', 'standalone', 'minimal-ui'],
    orientation: 'portrait',
    scope: '/',
    start_url: '/',
    prefer_related_applications: false,
    icons: buildCtIcons(origin, org.logo_url || null),
    apple_touch_icon: `${base}/api/fitflow/apple-touch-icon`,
  };
}

function resolveManifestHost(req) {
  const queryHost = typeof req.query?.host === 'string' ? req.query.host.trim() : '';
  if (queryHost) return queryHost;

  const forwarded = req.headers['x-forwarded-host'] || req.headers.host || '';
  return String(forwarded).split(',')[0].trim();
}

async function resolveCtIconTarget(req, fitflowPool) {
  const host = resolveManifestHost(req);
  const origin = resolveRequestOrigin(req, host);
  const base = origin.replace(/\/$/, '');
  const fallback = `${base}/icons/Icon-192.png`;
  const slug = resolveCtSlugFromHost(host);

  if (!slug) {
    return { url: fallback, mime: 'image/png' };
  }

  try {
    const cleanSlug = slug.toLowerCase().trim();
    const { rows } = await fitflowPool.query(
      'SELECT logo_url FROM organizations WHERE slug = $1 OR subdomain = $1 LIMIT 1',
      [cleanSlug],
    );
    if (rows.length === 0) {
      return { url: fallback, mime: 'image/png' };
    }

    const resolved = resolvePublicAssetUrl(origin, rows[0].logo_url || '');
    if (!resolved || isSvgUrl(resolved)) {
      return { url: fallback, mime: 'image/png' };
    }

    return { url: resolved, mime: guessImageMimeType(resolved) };
  } catch (_) {
    return { url: fallback, mime: 'image/png' };
  }
}

function resolveRequestOrigin(req, hostOverride) {
  const host = hostOverride || req.headers['x-forwarded-host'] || req.headers.host || '';
  let proto = req.headers['x-forwarded-proto'] || 'https';
  const hostname = (host || '').split(',')[0].split(':')[0].toLowerCase();
  if (
    proto !== 'https' &&
    hostname !== 'localhost' &&
    hostname !== '127.0.0.1' &&
    !hostname.endsWith('.localhost')
  ) {
    proto = 'https';
  }
  return `${proto}://${host}`;
}

export {
  resolveCtSlugFromHost,
  resolveManifestHost,
  buildFightFlowManifest,
  buildCtManifest,
  resolveRequestOrigin,
  resolvePublicAssetUrl,
  resolveCtIconTarget,
};
