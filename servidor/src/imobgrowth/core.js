// ImobGrowth — helpers puros (sem banco), usados pelo serviço e pelos testes.

export const IMOB_ADMIN_ROLES = new Set(['flowos_admin', 'alinhamento_admin']);
export const IMOB_TENANT_ROLES = new Set(['imobgrowth_admin']);

export const PURPOSES = new Set(['sale', 'rent']);
export const PROPERTY_TYPES = new Set([
  'apartment', 'house', 'condo_house', 'land', 'commercial', 'farm', 'studio', 'other',
]);
export const PROPERTY_STATUSES = new Set(['available', 'reserved', 'sold', 'rented', 'hidden']);
export const TENANT_STATUSES = new Set(['active', 'suspended']);

const MAX_PHOTOS = 40;

export function imobError(message, statusCode = 400) {
  const err = new Error(message);
  err.statusCode = statusCode;
  return err;
}

export function slugify(text, fallback = 'item') {
  const s = String(text ?? '')
    .toLowerCase()
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 60)
    .replace(/-+$/g, '');
  return s || fallback;
}

/** Slug de tenant: obrigatório, 3–60 chars, [a-z0-9-]. */
export function cleanTenantSlug(raw) {
  const slug = slugify(raw, '');
  if (slug.length < 3) throw imobError('Slug inválido: use ao menos 3 letras ou números.');
  return slug;
}

/**
 * Normaliza domínio: remove protocolo, caminho, porta e "www.", minúsculas.
 * Retorna null quando vazio. Lança erro quando inválido.
 */
export function normalizeDomain(raw) {
  if (raw === undefined || raw === null) return null;
  let d = String(raw).trim().toLowerCase();
  if (!d) return null;
  d = d.replace(/^[a-z]+:\/\//, '').split('/')[0].split('?')[0].split('#')[0].split(':')[0];
  d = d.replace(/^www\./, '').replace(/\.$/, '');
  const valid = /^(?=.{4,253}$)([a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$/.test(d);
  if (!valid) throw imobError(`Domínio inválido: "${raw}".`);
  return d;
}

function str(v, max = 255) {
  if (v === undefined) return undefined;
  if (v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
}

function num(v, field) {
  if (v === undefined) return undefined;
  if (v === null || v === '') return 0;
  const n = Number(v);
  if (!Number.isFinite(n) || n < 0) throw imobError(`Valor inválido em ${field}.`);
  return n;
}

function int(v, field) {
  const n = num(v, field);
  return n === undefined ? undefined : Math.round(n);
}

function oneOf(v, set, field) {
  if (v === undefined) return undefined;
  const s = String(v || '').trim();
  if (!set.has(s)) throw imobError(`Valor inválido em ${field}: "${v}".`);
  return s;
}

function color(v) {
  if (v === undefined) return undefined;
  if (v === null || v === '') return null;
  const s = String(v).trim();
  if (!/^#[0-9a-fA-F]{6}$/.test(s)) throw imobError('Cor inválida: use o formato #RRGGBB.');
  return s.toUpperCase();
}

function photos(v) {
  if (v === undefined) return undefined;
  if (!Array.isArray(v)) throw imobError('photoUrls deve ser uma lista.');
  return v
    .map((u) => String(u || '').trim())
    .filter((u) => /^https?:\/\//i.test(u))
    .slice(0, MAX_PHOTOS);
}

function lower(v) {
  return typeof v === 'string' ? v.toLowerCase() : v;
}

function upper(v) {
  return typeof v === 'string' ? v.toUpperCase() : v;
}

function drop(obj) {
  return Object.fromEntries(Object.entries(obj).filter(([, v]) => v !== undefined));
}

/** Campos editáveis do tenant (camelCase de entrada → coluna). */
export function cleanTenantInput(args = {}) {
  return drop({
    name: str(args.name, 160),
    owner_name: str(args.ownerName, 160),
    email: lower(str(args.email, 255)),
    whatsapp: str(args.whatsapp, 40),
    creci: str(args.creci, 40),
    creci_state: upper(str(args.creciState, 4)),
    city: str(args.city, 120),
    logo_url: str(args.logoUrl, 1000),
    primary_color: color(args.primaryColor),
    about: str(args.about, 2000),
    custom_domain: args.customDomain === undefined ? undefined : normalizeDomain(args.customDomain),
  });
}

/** Campos editáveis do imóvel (camelCase de entrada → coluna). */
export function cleanPropertyInput(args = {}) {
  return drop({
    title: str(args.title, 200),
    purpose: oneOf(args.purpose, PURPOSES, 'purpose'),
    property_type: oneOf(args.propertyType, PROPERTY_TYPES, 'propertyType'),
    status: oneOf(args.status, PROPERTY_STATUSES, 'status'),
    price: num(args.price, 'price'),
    condo_fee: num(args.condoFee, 'condoFee'),
    iptu: num(args.iptu, 'iptu'),
    area_m2: num(args.areaM2, 'areaM2'),
    bedrooms: int(args.bedrooms, 'bedrooms'),
    suites: int(args.suites, 'suites'),
    bathrooms: int(args.bathrooms, 'bathrooms'),
    parking_spots: int(args.parkingSpots, 'parkingSpots'),
    neighborhood: str(args.neighborhood, 160),
    city: str(args.city, 120),
    state: upper(str(args.state, 4)),
    address: str(args.address, 255),
    description: str(args.description, 8000),
    photo_urls: photos(args.photoUrls),
    featured: args.featured === undefined ? undefined : Boolean(args.featured),
  });
}

/** Linha do banco → objeto público (camelCase, mantém "id"). */
export function toPublic(row) {
  if (!row) return null;
  const out = {};
  for (const [k, v] of Object.entries(row)) {
    const key = k.replace(/_([a-z0-9])/g, (_, c) => c.toUpperCase());
    out[key] = v instanceof Date ? v.toISOString() : v;
  }
  for (const k of ['price', 'condoFee', 'iptu', 'areaM2']) {
    if (out[k] !== undefined && out[k] !== null) out[k] = Number(out[k]);
  }
  return out;
}
