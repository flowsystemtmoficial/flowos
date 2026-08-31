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
  if (logoUrl && isHttpUrl(logoUrl) && !isSvgUrl(logoUrl)) {
    const type = guessImageMimeType(logoUrl);
    return [
      { src: logoUrl, sizes: '512x512', type, purpose: 'any' },
      { src: logoUrl, sizes: '192x192', type, purpose: 'any' },
    ];
  }
  return buildFightFlowIcons(origin);
}

function buildFightFlowManifest(origin) {
  return {
    name: FIGHTFLOW_NAME,
    short_name: FIGHTFLOW_NAME,
    description: FIGHTFLOW_DESCRIPTION,
    theme_color: FIGHTFLOW_BRAND_COLOR,
    background_color: FIGHTFLOW_SPLASH_BACKGROUND,
    display: 'standalone',
    orientation: 'portrait',
    scope: '/',
    start_url: '/',
    icons: buildFightFlowIcons(origin),
  };
}

function buildCtManifest(origin, org) {
  const rawName = (org.app_name || org.name || FIGHTFLOW_NAME).trim();
  const name = rawName.toUpperCase();
  const description = `App ${rawName} — artes marciais, turmas e matrículas.`;
  const themeColor = org.primary_color
    ? `#${String(org.primary_color).replace('#', '')}`
    : FIGHTFLOW_BRAND_COLOR;

  return {
    name,
    short_name: truncateShortName(name),
    description,
    theme_color: themeColor,
    background_color: FIGHTFLOW_SPLASH_BACKGROUND,
    display: 'standalone',
    orientation: 'portrait',
    scope: '/',
    start_url: '/',
    icons: buildCtIcons(origin, org.logo_url || null),
  };
}

function resolveRequestOrigin(req) {
  const host = req.headers['x-forwarded-host'] || req.headers.host || '';
  const proto = req.headers['x-forwarded-proto'] || 'https';
  return `${proto}://${host}`;
}

export {
  resolveCtSlugFromHost,
  buildFightFlowManifest,
  buildCtManifest,
  resolveRequestOrigin,
};
