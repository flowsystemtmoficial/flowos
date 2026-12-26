// ImobGrowth — helpers puros (sem banco), usados pelo serviço e pelos testes.
import { normalizeHidden } from '../screens/screen_access.js';

export const IMOB_ADMIN_ROLES = new Set(['flowos_admin', 'alinhamento_admin']);
export const IMOB_TENANT_ROLES = new Set(['imobgrowth_admin', 'imobgrowth_corretor']);

export const PURPOSES = new Set(['sale', 'rent', 'season']);
export const SEASON_UNITS = new Set(['day', 'week', 'month']);
export const PROPERTY_TYPES = new Set([
  'apartment', 'house', 'condo_house', 'land', 'commercial', 'farm', 'studio', 'other',
]);
export const PROPERTY_STATUSES = new Set(['available', 'reserved', 'sold', 'rented', 'hidden']);
export const TENANT_STATUSES = new Set(['active', 'suspended']);
export const PAYMENT_STATUSES = new Set(['em_dia', 'atrasado', 'cortesia', 'cancelado']);
/** Conta de demonstração (seed-imobgrowth-demo.mjs): fica fora dos números do negócio. */
export const DEMO_SLUG = 'demo-imobiliaria';
export const THEME_MODES = new Set(['dark', 'light']);
export const LEAD_SOURCES = new Set(['form', 'whatsapp_click', 'manual', 'olx', 'integracao', 'whatsapp', 'importado']);
export const LOST_REASONS = new Set(['preco', 'credito', 'outro_lugar', 'sem_resposta', 'desistiu', 'outro']);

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
    app_domain: args.appDomain === undefined ? undefined : normalizeDomain(args.appDomain),
  });
}

function date(v, field) {
  if (v === undefined) return undefined;
  if (v === null || v === '') return null;
  const s = String(v).trim().slice(0, 10);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(s) || Number.isNaN(Date.parse(s))) throw imobError(`Data inválida em ${field}.`);
  return s;
}

function planId(v) {
  if (v === undefined) return undefined;
  if (v === null || v === '') return null;
  const s = String(v).trim();
  if (!/^[a-z0-9][a-z0-9-]{0,59}$/.test(s)) throw imobError('Plano inválido.');
  return s;
}

/** Plano e cobrança do cliente (só o Triforce/admin edita). */
export function cleanTenantBillingInput(args = {}) {
  const day = args.billingDay === undefined ? undefined : args.billingDay === null || args.billingDay === '' ? null : int(args.billingDay, 'billingDay');
  if (day !== undefined && day !== null && (day < 1 || day > 31)) throw imobError('Dia de vencimento deve ser de 1 a 31.');
  return drop({
    plan_name: str(args.planName, 80),
    plan_id: planId(args.planId),
    monthly_fee: num(args.monthlyFee, 'monthlyFee'),
    setup_fee: num(args.setupFee, 'setupFee'),
    billing_day: day,
    started_at: date(args.startedAt, 'startedAt'),
    trial_ends_at: date(args.trialEndsAt, 'trialEndsAt'),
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
  if (source === 'manual' && !lead.name) throw imobError('Informe o nome do contato.');
  return lead;
}

/** Edição do contato pelo corretor: substitui nome, telefone e e-mail. */
export function cleanContactInput(args = {}) {
  const { name, phone, email } = cleanLeadInput(args, 'manual');
  return { name, phone, email };
}

export function cleanNoteText(value) {
  const text = String(value ?? '').trim().slice(0, 2000);
  if (!text) throw imobError('Escreva a anotação.');
  return text;
}

export const TASK_KINDS = new Set(['visit', 'followup']);

export function cleanTaskInput(args = {}) {
  const kind = String(args.kind || 'followup');
  if (!TASK_KINDS.has(kind)) throw imobError('Tipo de tarefa inválido.');
  const title = String(args.title ?? '').trim().slice(0, 160) || (kind === 'visit' ? 'Visita' : 'Retornar contato');
  const due = new Date(args.dueAt ?? '');
  if (Number.isNaN(due.getTime())) throw imobError('Informe data e hora.');
  return { kind, title, due_at: due.toISOString() };
}

/** CEP só com dígitos (o portal exige). Vazio limpa. */
function zipCode(value) {
  if (value === undefined) return undefined;
  const digits = String(value ?? '').replace(/\D/g, '');
  if (!digits) return null;
  if (digits.length !== 8) throw imobError('CEP deve ter 8 dígitos.');
  return digits;
}

/** Origem da campanha e consentimento LGPD enviados pelo site. */
export function cleanLeadTracking(args = {}) {
  const pick = (v, max) => String(v ?? '').trim().slice(0, max) || null;
  return {
    utm_source: pick(args.utmSource, 80),
    utm_medium: pick(args.utmMedium, 80),
    utm_campaign: pick(args.utmCampaign, 120),
    consented: args.consent === true,
  };
}

/** Comodidades aceitas no imóvel. Os rótulos ficam no site, no painel e no app. */
export const AMENITIES = new Set([
  'pool', 'barbecue', 'gym', 'playground', 'party_room', 'gourmet', 'balcony', 'yard',
  'elevator', 'doorman', 'furnished', 'pets', 'air', 'gated', 'sea_view',
]);

/** Sem lista (app antigo) devolve undefined, para a edição não apagar o que já estava marcado. */
export const cleanAmenities = (value) =>
  Array.isArray(value) ? [...new Set(value.filter((v) => AMENITIES.has(v)))] : undefined;

/** Campos editáveis do imóvel (camelCase de entrada → coluna). */
export function cleanPropertyInput(args = {}) {
  return drop({
    title: str(args.title, 200),
    purpose: oneOf(args.purpose, PURPOSES, 'purpose'),
    season_unit: args.seasonUnit ? oneOf(args.seasonUnit, SEASON_UNITS, 'seasonUnit') : undefined,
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
    amenities: cleanAmenities(args.amenities),
    neighborhood: str(args.neighborhood, 160),
    city: str(args.city, 120),
    state: upper(str(args.state, 4)),
    address: str(args.address, 255),
    zip_code: zipCode(args.zipCode),
    description: str(args.description, 8000),
    photo_urls: photos(args.photoUrls),
    featured: args.featured === undefined ? undefined : Boolean(args.featured),
    exclusive: args.exclusive === undefined ? undefined : Boolean(args.exclusive),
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

// ── Catálogo de planos do site (Triforce › ImobGrowth › Precificação) ───────

export const ADDON_BILLINGS = new Set(['mensal', 'unico', 'consulta']);
export const ADDON_ICONS = new Set(['globe', 'palette', 'rocket', 'sparkles', 'shield', 'chart', 'users', 'phone']);
const MAX_CATALOG_PLANS = 6;
const MAX_CATALOG_ROWS = 30;
const MAX_CATALOG_ADDONS = 12;
const KEY_RE = /^[a-z0-9][a-z0-9_-]{0,59}$/;

function catalogText(v, field, max, { required = false } = {}) {
  if (v !== undefined && v !== null && typeof v !== 'string') throw imobError(`Texto inválido em ${field}.`);
  const s = String(v ?? '').trim();
  if (required && !s) throw imobError(`Preencha ${field}.`);
  if (s.length > max) throw imobError(`${field} deve ter até ${max} caracteres.`);
  return s;
}

function catalogMoney(v, field) {
  const n = v === undefined || v === null || v === '' ? 0 : Number(v);
  if (!Number.isFinite(n) || n < 0 || n > 1e7) throw imobError(`Valor inválido em ${field}.`);
  if (Math.abs(n * 100 - Math.round(n * 100)) > 1e-6) throw imobError(`${field} deve ter até duas casas decimais.`);
  return n;
}

function catalogKey(v, field) {
  const s = String(v ?? '').trim();
  if (!KEY_RE.test(s)) throw imobError(`Identificador inválido em ${field}.`);
  return s;
}

function catalogList(v, field, max) {
  if (v === undefined || v === null) return [];
  if (!Array.isArray(v)) throw imobError(`${field} deve ser uma lista.`);
  if (v.length > max) throw imobError(`No máximo ${max} itens em ${field}.`);
  return v.map((item) => {
    if (!item || typeof item !== 'object' || Array.isArray(item)) throw imobError(`Item inválido em ${field}.`);
    return item;
  });
}

function uniqueIds(items, field) {
  const seen = new Set();
  for (const { id } of items) {
    if (seen.has(id)) throw imobError(`Identificador repetido em ${field}: "${id}".`);
    seen.add(id);
  }
}

/**
 * Valida o catálogo de planos exibido em /planos.
 * - rows: linhas da tabela de recursos; `moduleId` liga a linha a um módulo do Banco de Módulos.
 * - plans[].items: por linha, true (incluído), false (não incluído) ou texto (incluído com observação).
 * - addons: adicionais exibidos abaixo dos planos (também podem apontar para um módulo).
 */
export function cleanPlanCatalogInput(input) {
  if (!input || typeof input !== 'object' || Array.isArray(input)) throw imobError('Catálogo de planos inválido.');
  const discount = input.yearlyDiscount === undefined ? 0.2 : Number(input.yearlyDiscount);
  if (!Number.isFinite(discount) || discount < 0 || discount > 0.9) throw imobError('Desconto anual deve ficar entre 0% e 90%.');

  const rows = catalogList(input.rows, 'linhas', MAX_CATALOG_ROWS).map((r, i) => ({
    id: catalogKey(r.id, `linha ${i + 1}`),
    moduleId: catalogText(r.moduleId, 'módulo da linha', 80) || null,
    label: catalogText(r.label, `nome da linha ${i + 1}`, 120, { required: true }),
  }));
  uniqueIds(rows, 'linhas');
  const rowIds = new Set(rows.map((r) => r.id));

  const plans = catalogList(input.plans, 'planos', MAX_CATALOG_PLANS).map((p, i) => {
    const name = catalogText(p.name, `nome do plano ${i + 1}`, 60, { required: true });
    const rawItems = p.items ?? {};
    if (typeof rawItems !== 'object' || Array.isArray(rawItems)) throw imobError(`Recursos inválidos no plano ${name}.`);
    const items = {};
    for (const [rowId, value] of Object.entries(rawItems)) {
      if (!rowIds.has(rowId)) throw imobError(`O plano ${name} marca uma linha que não existe: "${rowId}".`);
      if (typeof value === 'boolean') items[rowId] = value;
      else if (typeof value === 'string') {
        const note = value.trim();
        if (note.length > 60) throw imobError(`Observação muito longa no plano ${name}.`);
        items[rowId] = note || true;
      } else throw imobError(`Valor inválido no plano ${name}.`);
    }
    return {
      id: catalogKey(p.id, `plano ${name}`),
      name,
      audience: catalogText(p.audience, `público do plano ${name}`, 160),
      monthlyPrice: catalogMoney(p.monthlyPrice, `mensalidade do plano ${name}`),
      setupPrice: catalogMoney(p.setupPrice, `implantação do plano ${name}`),
      setupNote: catalogText(p.setupNote, `nota de implantação do plano ${name}`, 120),
      popular: p.popular === true,
      items,
      // Telas do app que o plano libera. Sem marcação, a chave nem é gravada.
      ...(p.screens?.length ? { screens: normalizeHidden(p.screens) } : {}),
    };
  });
  uniqueIds(plans, 'planos');
  if (plans.filter((p) => p.popular).length > 1) throw imobError('Marque no máximo um plano como "mais popular".');

  const addons = catalogList(input.addons, 'adicionais', MAX_CATALOG_ADDONS).map((a, i) => {
    const label = catalogText(a.label, `nome do adicional ${i + 1}`, 80, { required: true });
    const billing = String(a.billing ?? 'consulta');
    if (!ADDON_BILLINGS.has(billing)) throw imobError(`Cobrança inválida no adicional ${label}.`);
    const icon = String(a.icon ?? 'sparkles');
    if (!ADDON_ICONS.has(icon)) throw imobError(`Ícone inválido no adicional ${label}.`);
    const href = catalogText(a.href, `link do adicional ${label}`, 200);
    if (href && !/^(\/|https:\/\/)/.test(href)) throw imobError(`Link inválido no adicional ${label}.`);
    return {
      id: catalogKey(a.id, `adicional ${label}`),
      moduleId: catalogText(a.moduleId, 'módulo do adicional', 80) || null,
      label,
      description: catalogText(a.description, `descrição do adicional ${label}`, 240),
      price: catalogMoney(a.price, `preço do adicional ${label}`),
      billing,
      icon,
      href: href || null,
    };
  });
  uniqueIds(addons, 'adicionais');

  return { version: 1, yearlyDiscount: discount, rows, plans, addons };
}

/** Catálogo inicial: os planos que estavam fixos no site (ainda sem módulos ligados). */
export const DEFAULT_PLAN_CATALOG = Object.freeze({
  version: 1,
  yearlyDiscount: 0.2,
  rows: [
    { id: 'catalogo', moduleId: null, label: 'Site com catálogo, busca e filtros' },
    { id: 'cadastro-leads', moduleId: null, label: 'Cadastro de imóveis e funil de leads' },
    { id: 'app', moduleId: null, label: 'App no navegador e no Android' },
    { id: 'qr-redes', moduleId: null, label: 'QR code e prévia para redes sociais' },
    { id: 'suporte', moduleId: null, label: 'Suporte pelo app' },
    { id: 'dominio', moduleId: null, label: 'Domínio próprio (suaimobiliaria.com.br)' },
    { id: 'white-label', moduleId: null, label: 'App com a sua marca (white-label)' },
    { id: 'implantacao', moduleId: null, label: 'Implantação assistida' },
  ],
  plans: [
    {
      id: 'essencial', name: 'Essencial', audience: 'Corretor autônomo começando no digital',
      monthlyPrice: 97, setupPrice: 0, setupNote: 'Consulte valor de implantação', popular: false,
      items: { catalogo: true, 'cadastro-leads': true, app: true, 'qr-redes': true, suporte: true, dominio: false, 'white-label': false, implantacao: false },
    },
    {
      id: 'profissional', name: 'Profissional', audience: 'Corretor ou imobiliária em crescimento',
      monthlyPrice: 197, setupPrice: 0, setupNote: 'Consulte valor de implantação', popular: true,
      items: { catalogo: true, 'cadastro-leads': true, app: true, 'qr-redes': true, suporte: true, dominio: true, 'white-label': false, implantacao: 'Pago à parte' },
    },
    {
      id: 'imobiliaria', name: 'Imobiliária', audience: 'Operação completa com marca própria',
      monthlyPrice: 397, setupPrice: 0, setupNote: 'Consulte valor de implantação', popular: false,
      items: { catalogo: true, 'cadastro-leads': true, app: true, 'qr-redes': true, suporte: true, dominio: true, 'white-label': true, implantacao: 'Incluída no plano' },
    },
  ],
  addons: [
    { id: 'dominio', moduleId: null, label: 'Domínio próprio', description: 'Seu catálogo no seu endereço, com HTTPS e links curtos para cada imóvel.', price: 0, billing: 'consulta', icon: 'globe', href: '/produtos/sites' },
    { id: 'white-label', moduleId: null, label: 'App com sua marca', description: 'Nome, logo, cores, tema e vídeo de login com a identidade da imobiliária.', price: 0, billing: 'consulta', icon: 'palette', href: '/produtos/app' },
    { id: 'implantacao', moduleId: null, label: 'Implantação assistida', description: 'Nossa equipe configura a conta e coloca o site no ar com você.', price: 0, billing: 'consulta', icon: 'rocket', href: null },
  ],
});
