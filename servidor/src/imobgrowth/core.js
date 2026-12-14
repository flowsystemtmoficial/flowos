// ImobGrowth — helpers puros (sem banco), usados pelo serviço e pelos testes.

export const IMOB_ADMIN_ROLES = new Set(['flowos_admin', 'alinhamento_admin']);
export const IMOB_TENANT_ROLES = new Set(['imobgrowth_admin']);

export const PURPOSES = new Set(['sale', 'rent']);
export const PROPERTY_TYPES = new Set([
  'apartment', 'house', 'condo_house', 'land', 'commercial', 'farm', 'studio', 'other',
]);
export const PROPERTY_STATUSES = new Set(['available', 'reserved', 'sold', 'rented', 'hidden']);
export const TENANT_STATUSES = new Set(['active', 'suspended']);
export const PAYMENT_STATUSES = new Set(['em_dia', 'atrasado', 'cortesia', 'cancelado']);
export const THEME_MODES = new Set(['dark', 'light']);
export const LEAD_STATUSES = new Set(['novo', 'em_contato', 'visita', 'fechado', 'perdido']);
export const LEAD_SOURCES = new Set(['form', 'whatsapp_click']);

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
    secondary_color: color(args.secondaryColor),
    app_name: str(args.appName, 80),
    login_video_url: str(args.loginVideoUrl, 1000),
    theme_mode: oneOf(args.themeMode, THEME_MODES, 'themeMode'),
    about: str(args.about, 2000),
    custom_domain: args.customDomain === undefined ? undefined : normalizeDomain(args.customDomain),
  });
}

function date(v, field) {
  if (v === undefined) return undefined;
  if (v === null || v === '') return null;
  const s = String(v).trim().slice(0, 10);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(s) || Number.isNaN(Date.parse(s))) throw imobError(`Data inválida em ${field}.`);
  return s;
}

/** Plano e cobrança do cliente (só o Triforce/admin edita). */
export function cleanTenantBillingInput(args = {}) {
  const day = args.billingDay === undefined ? undefined : args.billingDay === null || args.billingDay === '' ? null : int(args.billingDay, 'billingDay');
  if (day !== undefined && day !== null && (day < 1 || day > 31)) throw imobError('Dia de vencimento deve ser de 1 a 31.');
  return drop({
    plan_name: str(args.planName, 80),
    monthly_fee: num(args.monthlyFee, 'monthlyFee'),
    setup_fee: num(args.setupFee, 'setupFee'),
    billing_day: day,
    started_at: date(args.startedAt, 'startedAt'),
    payment_status: oneOf(args.paymentStatus, PAYMENT_STATUSES, 'paymentStatus'),
    canceled_at: date(args.canceledAt, 'canceledAt'),
    billing_notes: str(args.billingNotes, 2000),
  });
}

/** Lead vindo do site público. Formulário exige nome e um contato. */
export const TICKET_STATUSES = new Set(['open', 'answered', 'closed']);

/** WhatsApp do suporte: só dígitos (10–15). Vazio limpa o número. Sem DDI de 2 dígitos, assume Brasil (55). */
export function cleanSupportWhatsapp(value) {
  const digits = String(value ?? '').replace(/\D/g, '');
  if (!digits) return null;
  if (digits.length < 10 || digits.length > 15) throw imobError('WhatsApp inválido. Use DDD + número.');
  return digits.length <= 11 ? `55${digits}` : digits;
}

export function cleanSupportSettingsInput(args = {}) {
  let photo = args.photoUrl == null ? null : String(args.photoUrl).trim().slice(0, 2000);
  if (photo && !/^https?:\/\//i.test(photo)) photo = null;
  return {
    whatsapp: cleanSupportWhatsapp(args.whatsapp),
    photo_url: photo || null,
    display_name: args.displayName == null ? null : String(args.displayName).trim().slice(0, 80) || null,
  };
}

export function cleanTicketInput(args = {}) {
  const subject = String(args.subject ?? '').trim().slice(0, 140);
  const message = String(args.message ?? '').trim().slice(0, 4000);
  if (subject.length < 3) throw imobError('Informe o assunto do chamado.');
  if (message.length < 5) throw imobError('Descreva o problema com mais detalhes.');
  return { subject, message };
}

export function cleanLeadInput(args = {}, source = 'form') {
  const lead = {
    name: str(args.name, 160) ?? null,
    phone: str(args.phone, 40) ?? null,
    email: lower(str(args.email, 255)) ?? null,
    message: str(args.message, 1000) ?? null,
    source: oneOf(source, LEAD_SOURCES, 'source'),
  };
  if (lead.email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(lead.email)) throw imobError('E-mail inválido.');
  if (source === 'form') {
    if (!lead.name) throw imobError('Informe seu nome.');
    if (!lead.phone && !lead.email) throw imobError('Informe telefone ou e-mail.');
  }
  return lead;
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

/**
 * Filtros da base de imóveis do Triforce (visão admin, todos os clientes).
 * Devolve cláusulas SQL parametrizadas sobre `ig_properties p` / `ig_tenants t`.
 */
export function buildAdminPropertyFilter(args = {}) {
  const params = [];
  const clauses = [];
  const add = (sql, value) => {
    params.push(value);
    clauses.push(sql.replace('?', `$${params.length}`));
  };
  const pick = (v) => {
    const s = String(v ?? '').trim();
    return s && s !== 'all' ? s : null;
  };
  const tenant = pick(args.tenantSlug);
  if (tenant) add('t.slug = ?', tenant.toLowerCase());
  const status = pick(args.status);
  if (status) add('p.status = ?', oneOf(status, PROPERTY_STATUSES, 'status'));
  const purpose = pick(args.purpose);
  if (purpose) add('p.purpose = ?', oneOf(purpose, PURPOSES, 'purpose'));
  const type = pick(args.propertyType);
  if (type) add('p.property_type = ?', oneOf(type, PROPERTY_TYPES, 'propertyType'));
  const city = pick(args.city);
  if (city) add('p.city ILIKE ?', city);
  const hood = pick(args.neighborhood);
  if (hood) add('p.neighborhood ILIKE ?', hood);
  const search = pick(args.search);
  if (search) {
    params.push(`%${search}%`);
    const i = params.length;
    clauses.push(`(p.title ILIKE $${i} OR p.neighborhood ILIKE $${i} OR p.city ILIKE $${i} OR p.address ILIKE $${i} OR t.name ILIKE $${i})`);
  }
  const limit = Math.min(Math.max(Math.round(Number(args.limit) || 200), 1), 500);
  const offset = Math.max(Math.round(Number(args.offset) || 0), 0);
  return { where: clauses.length ? `WHERE ${clauses.join(' AND ')}` : '', params, limit, offset };
}

/** Linha do banco → objeto público (camelCase, mantém "id"). */
export function toPublic(row) {
  if (!row) return null;
  const out = {};
  for (const [k, v] of Object.entries(row)) {
    const key = k.replace(/_([a-z0-9])/g, (_, c) => c.toUpperCase());
    out[key] = v instanceof Date ? v.toISOString() : v;
  }
  for (const k of ['price', 'condoFee', 'iptu', 'areaM2', 'monthlyFee', 'setupFee']) {
    if (out[k] !== undefined && out[k] !== null) out[k] = Number(out[k]);
  }
  return out;
}
