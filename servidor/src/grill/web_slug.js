// Slug de restaurante do GrillFlow = subdomínio web (<slug>.fgaos.com.br).
// Mantenha RESERVED em sincronia com frontend/lib/features/grillflow/core/config/grill_hostname_resolver.dart.
import { resolvePublicAssetUrl } from '../fitflow/pwa_manifest.js';

export const GRILL_RESERVED_SLUGS = new Set([
  'www', 'api', 'sites', 'triforce', 'sentinela', 'fitflow', 'agenda', 'grillflow', 'autoflow',
  'admin', 'corretorlink', 'imobgrowth', 'fightgrowth', 'app', 'mail', 'smtp', 'ftp', 'cdn', 'static', 'assets',
  'download', 'downloads', 'status', 'blog', 'docs', 'help', 'suporte', 'painel', 'dashboard',
]);

export const GRILL_SLUG_RE = /^[a-z0-9][a-z0-9-]{1,40}$/;

/** Normaliza e valida o slug de uma organização nova. Lança Error com mensagem em pt-BR. */
export function normalizeGrillSlug(raw) {
  const slug = String(raw ?? '').trim().toLowerCase();
  if (!GRILL_SLUG_RE.test(slug) || slug.endsWith('-')) {
    throw new Error('Slug inválido: use 2 a 41 letras minúsculas, números ou hífen (sem espaços nem acentos).');
  }
  if (GRILL_RESERVED_SLUGS.has(slug)) {
    throw new Error(`Slug "${slug}" é reservado pelo sistema. Escolha outro.`);
  }
  return slug;
}

export function buildGrillManifest(origin, org) {
  const rawName = String(org?.app_name || org?.name || 'GrillFlow').trim();
  const base = origin.replace(/\/$/, '');
  const color = org?.primary_color ? `#${String(org.primary_color).replace('#', '')}` : '#FF4500';
  const logo = resolvePublicAssetUrl(origin, org?.logo_url || '');
  const hasLogo = !!logo && !logo.split('?')[0].toLowerCase().endsWith('.svg');
  const ext = hasLogo ? (logo.split('?')[0].split('.').pop() || 'png').toLowerCase() : 'png';
  const type = ext === 'jpg' || ext === 'jpeg' ? 'image/jpeg' : ext === 'webp' ? 'image/webp' : 'image/png';
  const icons = hasLogo
    ? [
        { src: logo, sizes: '192x192', type, purpose: 'any' },
        { src: logo, sizes: '512x512', type, purpose: 'any' },
        { src: logo, sizes: '512x512', type, purpose: 'maskable' },
      ]
    : [
        { src: `${base}/icons/Icon-192.png`, sizes: '192x192', type: 'image/png', purpose: 'any' },
        { src: `${base}/icons/Icon-512.png`, sizes: '512x512', type: 'image/png', purpose: 'any' },
      ];
  return {
    name: rawName,
    short_name: rawName.length <= 12 ? rawName : `${rawName.slice(0, 11).trim()}…`,
    description: `${rawName} — gestão e PDV do restaurante.`,
    id: '/',
    theme_color: color,
    background_color: '#000000',
    display: 'standalone',
    orientation: 'portrait',
    scope: '/',
    start_url: '/',
    prefer_related_applications: false,
    icons,
    apple_touch_icon: hasLogo ? logo : `${base}/icons/Icon-192.png`,
  };
}
