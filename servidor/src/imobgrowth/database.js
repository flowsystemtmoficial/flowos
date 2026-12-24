// ImobGrowth — "Banco de dados" do Triforce: ver, editar, criar e excluir linhas, só para administrador.
// Tabela e coluna vêm sempre da lista abaixo; o que chega do cliente nunca entra no texto do SQL.

import {
  LEAD_SOURCES,
  PAYMENT_STATUSES,
  PROPERTY_STATUSES,
  PROPERTY_TYPES,
  PURPOSES,
  TENANT_STATUSES,
  THEME_MODES,
  TICKET_STATUSES,
  cleanSupportWhatsapp,
  imobError,
  normalizeDomain,
  slugify,
} from './core.js';

export const IMOB_AUDIT_SQL = `
CREATE TABLE IF NOT EXISTS ig_admin_audit (
  id BIGSERIAL PRIMARY KEY,
  admin_email VARCHAR(255) NOT NULL,
  action VARCHAR(10) NOT NULL,
  table_name VARCHAR(40) NOT NULL,
  row_id TEXT NOT NULL,
  before JSONB,
  changes JSONB,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
`;

const INVOICE_STATUSES = new Set(['pending', 'paid']);
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const LOGIN_FILTER = `(t.role IN ('imobgrowth_admin', 'imobgrowth_corretor') OR EXISTS (SELECT 1 FROM user_app_access a WHERE a.user_id = t.id AND a.app = 'imobgrowth'))`;

const LABELS = {
  active: 'Ativo', suspended: 'Suspenso', em_dia: 'Em dia', atrasado: 'Atrasado', cortesia: 'Cortesia',
  cancelado: 'Cancelado', dark: 'Escuro', light: 'Claro', sale: 'Venda', rent: 'Aluguel', season: 'Temporada',
  apartment: 'Apartamento', house: 'Casa', condo_house: 'Casa em condomínio', land: 'Terreno',
  commercial: 'Comercial', farm: 'Sítio/Fazenda', studio: 'Studio', other: 'Outro',
  available: 'Disponível', reserved: 'Reservado', sold: 'Vendido', rented: 'Alugado', hidden: 'Oculto',
  novo: 'Novo', em_contato: 'Em contato', visita: 'Visita', proposta: 'Proposta', fechado: 'Fechado', perdido: 'Perdido',
  form: 'Formulário', whatsapp_click: 'Clique no WhatsApp', manual: 'Cadastro manual', olx: 'Grupo OLX', integracao: 'Integração', importado: 'Importado', open: 'Aberto', answered: 'Respondido',
  closed: 'Fechado', pending: 'Pendente', paid: 'Paga',
};
const options = (set) => [...set].map((value) => ({ value, label: LABELS[value] || value }));

// ── Colunas ─────────────────────────────────────────────────────────────────
// Padrão: editável e aceita na criação. `ro` = só leitura. `createOnly` = só na criação.
const col = (key, label, type = 'text', extra = {}) => ({ key, label, type, ...extra });
const ro = (key, label, type = 'text', extra = {}) => col(key, label, type, { ...extra, ro: true });
const select = (key, label, set, extra = {}) => col(key, label, 'select', { ...extra, options: options(set) });
const money = (key, label, extra = {}) => col(key, label, 'money', { zero: true, ...extra });
const intZero = (key, label, extra = {}) => col(key, label, 'int', { zero: true, ...extra });
const tenantRef = () => col('tenant_id', 'Cliente', 'relation', { ref: 'tenants', required: true, createOnly: true });
const createdAt = () => ro('created_at', 'Criado em', 'datetime');

export const IMOB_DB_TABLES = {
  clientes: {
    table: 'ig_tenants', label: 'Clientes', title: 'name', idType: 'uuid', touch: true,
    canDelete: true, createMode: 'tenant', order: 't.created_at DESC',
    columns: [
      col('name', 'Nome', 'text', { required: true, max: 160 }),
      ro('slug', 'Slug'),
      col('owner_name', 'Responsável', 'text', { max: 160 }),
      col('email', 'E-mail', 'text', { max: 255, lower: true }),
      col('whatsapp', 'WhatsApp', 'text', { max: 40 }),
      col('city', 'Cidade', 'text', { max: 120 }),
      select('status', 'Status', TENANT_STATUSES, { required: true }),
      select('payment_status', 'Pagamento', PAYMENT_STATUSES, { required: true }),
      col('plan_name', 'Plano', 'text', { max: 80 }),
      ro('plan_id', 'ID do plano'),
      money('monthly_fee', 'Mensalidade'),
      money('setup_fee', 'Implantação'),
      col('billing_day', 'Dia de vencimento', 'int', { min: 1, maxValue: 31 }),
      col('started_at', 'Início', 'date'),
      col('trial_ends_at', 'Fim do teste', 'date'),
      col('canceled_at', 'Cancelado em', 'date'),
      col('billing_notes', 'Notas de cobrança', 'longtext', { max: 2000 }),
      col('site_enabled', 'Site no ar', 'bool'),
      col('custom_domain', 'Domínio próprio', 'text', { clean: normalizeDomain }),
      col('creci', 'CRECI', 'text', { max: 40 }),
      col('creci_state', 'UF do CRECI', 'text', { max: 4, upper: true }),
      col('app_name', 'Nome do app', 'text', { max: 80 }),
      col('primary_color', 'Cor principal', 'color'),
      col('secondary_color', 'Cor secundária', 'color'),
      select('theme_mode', 'Tema', THEME_MODES, { required: true }),
      col('logo_url', 'Logo (URL)', 'url', { max: 1000 }),
      col('login_video_url', 'Vídeo de login (URL)', 'url', { max: 1000 }),
      col('about', 'Sobre', 'longtext', { max: 2000 }),
      ro('last_seen_at', 'Último acesso', 'datetime'),
      ro('created_by', 'Criado por'),
      createdAt(),
    ],
  },
  imoveis: {
    table: 'ig_properties', label: 'Imóveis', title: 'title', idType: 'uuid', touch: true,
    canCreate: true, canDelete: true, order: 't.updated_at DESC',
    columns: [
      col('title', 'Título', 'text', { required: true, max: 200 }),
      tenantRef(),
      ro('slug', 'Slug'),
      select('status', 'Status', PROPERTY_STATUSES, { required: true }),
      select('purpose', 'Finalidade', PURPOSES, { required: true }),
      select('property_type', 'Tipo', PROPERTY_TYPES, { required: true }),
      money('price', 'Preço'),
      money('condo_fee', 'Condomínio'),
      money('iptu', 'IPTU'),
      col('area_m2', 'Área (m²)', 'number', { zero: true }),
      intZero('bedrooms', 'Quartos'),
      intZero('suites', 'Suítes'),
      intZero('bathrooms', 'Banheiros'),
      intZero('parking_spots', 'Vagas'),
      col('neighborhood', 'Bairro', 'text', { max: 160 }),
      col('city', 'Cidade', 'text', { max: 120 }),
      col('state', 'UF', 'text', { max: 4, upper: true }),
      col('address', 'Endereço', 'text', { max: 255 }),
      col('featured', 'Destaque', 'bool'),
      intZero('sort_order', 'Ordem'),
      col('description', 'Descrição', 'longtext', { max: 8000 }),
      col('photo_urls', 'Fotos (uma URL por linha)', 'urls'),
      createdAt(),
    ],
  },
  leads: {
    table: 'ig_leads', label: 'Leads dos sites', title: 'name', idType: 'uuid', touch: true,
    canCreate: true, canDelete: true, order: 't.created_at DESC',
    columns: [
      col('name', 'Nome', 'text', { max: 160 }),
      tenantRef(),
      col('property_id', 'Imóvel', 'relation', { ref: 'properties' }),
      col('status', 'Etapa', 'text', { max: 20, required: true }),
      select('source', 'Origem', LEAD_SOURCES, { required: true }),
      col('phone', 'Telefone', 'text', { max: 40 }),
      col('email', 'E-mail', 'text', { max: 255, lower: true }),
      col('message', 'Mensagem', 'longtext', { max: 1000 }),
      col('notes', 'Notas', 'longtext', { max: 4000 }),
      createdAt(),
    ],
  },
  chamados: {
    table: 'ig_support_tickets', label: 'Chamados', title: 'subject', idType: 'uuid', touch: true,
    canCreate: true, canDelete: true, order: 't.created_at DESC',
    columns: [
      col('subject', 'Assunto', 'text', { required: true, max: 140 }),
      tenantRef(),
      select('status', 'Status', TICKET_STATUSES, { required: true }),
      col('message', 'Mensagem', 'longtext', { required: true, max: 4000 }),
      col('admin_reply', 'Resposta', 'longtext', { max: 4000 }),
      ro('replied_at', 'Respondido em', 'datetime'),
      createdAt(),
    ],
  },
  faturas: {
    table: 'ig_invoices', label: 'Faturas', title: 'reference_month', idType: 'uuid',
    canCreate: true, canDelete: true, order: 't.reference_month DESC, t.created_at DESC',
    // Fatura paga é histórico financeiro: não muda nem sai.
    lockedWhen: (row) => row.status === 'paid',
    columns: [
      col('reference_month', 'Mês (AAAA-MM)', 'month', { required: true, createOnly: true }),
      tenantRef(),
      money('amount', 'Valor', { required: true }),
      col('due_date', 'Vencimento', 'date', { required: true }),
      select('status', 'Status', INVOICE_STATUSES, { required: true }),
      ro('paid_at', 'Paga em', 'datetime'),
      ro('payment_id', 'ID do pagamento'),
      createdAt(),
    ],
  },
  funil: {
    table: 'gt_leads', label: 'Funil de vendas', title: 'name', idType: 'uuid', touch: true,
    canCreate: true, canDelete: true, order: 't.created_at DESC',
    // gt_leads é compartilhada entre produtos.
    where: "t.product_id = 'imobgrowth'",
    fixed: { product_id: 'imobgrowth' },
    columns: [
      col('name', 'Nome', 'text', { required: true, max: 255 }),
      col('status', 'Status', 'text', { required: true, max: 50 }),
      col('phone', 'Telefone', 'text', { max: 50 }),
      col('whatsapp', 'WhatsApp', 'text', { max: 50 }),
      col('email', 'E-mail', 'text', { max: 255, lower: true }),
      col('city', 'Cidade', 'text', { max: 100 }),
      col('niche', 'Nicho', 'text', { max: 255 }),
      col('owner_name', 'Responsável', 'text', { max: 255 }),
      col('next_action_date', 'Próxima ação', 'date'),
      col('source', 'Origem', 'text', { max: 50 }),
      col('website', 'Site', 'url', { max: 500 }),
      col('address', 'Endereço', 'longtext', { max: 1000 }),
      col('notes', 'Notas', 'longtext', { max: 8000 }),
      ro('google_rating', 'Nota no Google', 'number'),
      ro('google_maps_url', 'Google Maps', 'url'),
      createdAt(),
    ],
  },
  suporte: {
    table: 'ig_support_settings', label: 'Suporte', title: 'display_name', idType: 'int', touch: true,
    order: 't.id',
    columns: [
      col('display_name', 'Nome exibido', 'text', { max: 80 }),
      col('whatsapp', 'WhatsApp', 'text', { clean: cleanSupportWhatsapp }),
      col('photo_url', 'Foto (URL)', 'url', { max: 2000 }),
      ro('updated_at', 'Atualizado em', 'datetime'),
    ],
  },
  planos: {
    table: 'ig_plan_catalog', label: 'Planos do site', title: 'published_by', idType: 'int',
    order: 't.id', note: 'Somente leitura: os planos são editados em Precificação.',
    columns: [
      ro('published_by', 'Publicado por'),
      ro('published_at', 'Publicado em', 'datetime'),
      ro('updated_at', 'Atualizado em', 'datetime'),
      ro('draft', 'Rascunho', 'json'),
      ro('published', 'Publicado', 'json'),
    ],
  },
  logins: {
    table: 'auth_users', label: 'Logins', title: 'email', idType: 'int',
    order: 't.created_at DESC', where: LOGIN_FILTER,
    note: 'Somente leitura. Senha e acesso são geridos no cadastro do cliente.',
    columns: [
      ro('email', 'E-mail'),
      ro('username', 'Usuário'),
      ro('role', 'Papel'),
      ro('app', 'App'),
      ro('organization_slug', 'Cliente (slug)'),
      ro('active', 'Ativo', 'bool'),
      ro('last_login_at', 'Último login', 'datetime'),
      createdAt(),
    ],
  },
};

function tableDef(key) {
  if (!Object.hasOwn(IMOB_DB_TABLES, key)) throw imobError('Tabela desconhecida.', 404);
  return IMOB_DB_TABLES[key];
}

function rowId(def, id) {
  const s = String(id ?? '').trim();
  const ok = def.idType === 'int' ? /^\d{1,9}$/.test(s) : UUID_RE.test(s);
  if (!ok) throw imobError('Identificador inválido.');
  return s;
}

const isEmpty = (v) => v === null || v === undefined || (typeof v === 'string' && !v.trim());

/** Valor vindo do app → valor para o banco. `null` significa "vazio". */
export function cleanCell(c, raw) {
  if (c.type === 'bool') return raw === true || raw === 'true';
  if (c.type === 'urls') {
    const lines = String(raw ?? '').split('\n').map((l) => l.trim()).filter(Boolean);
    if (lines.some((l) => !/^https?:\/\//i.test(l))) throw imobError(`${c.label}: cada linha precisa começar com http.`);
    if (lines.length > 40) throw imobError(`${c.label}: no máximo 40.`);
    return JSON.stringify(lines);
  }
  if (isEmpty(raw)) {
    if (c.required) throw imobError(`Preencha ${c.label}.`);
    return c.zero ? 0 : null;
  }
  const s = String(raw).trim();
  if (c.clean) return c.clean(s);
  switch (c.type) {
    case 'int':
    case 'number':
    case 'money': {
      // Aceita "1.500,50", "1.500" e "1500.50" (as colunas têm no máximo 2 casas).
      const br = s.includes(',') || /^\d{1,3}(\.\d{3})+$/.test(s);
      const n = Number(br ? s.replace(/\./g, '').replace(',', '.') : s);
      if (!Number.isFinite(n) || n < 0) throw imobError(`Valor inválido em ${c.label}.`);
      if (c.type === 'int' && !Number.isInteger(n)) throw imobError(`${c.label} deve ser um número inteiro.`);
      if ((c.min !== undefined && n < c.min) || (c.maxValue !== undefined && n > c.maxValue)) {
        throw imobError(`${c.label} deve ficar entre ${c.min} e ${c.maxValue}.`);
      }
      return n;
    }
    case 'date':
      if (!/^\d{4}-\d{2}-\d{2}$/.test(s) || Number.isNaN(Date.parse(s))) throw imobError(`Data inválida em ${c.label}.`);
      return s;
    case 'month':
      if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(s)) throw imobError(`${c.label}: use o formato AAAA-MM.`);
      return s;
    case 'select':
      if (!c.options.some((o) => o.value === s)) throw imobError(`Valor inválido em ${c.label}.`);
      return s;
    case 'relation':
      if (!UUID_RE.test(s)) throw imobError(`Valor inválido em ${c.label}.`);
      return s;
    case 'color':
      if (!/^#[0-9a-fA-F]{6}$/.test(s)) throw imobError(`${c.label}: use o formato #RRGGBB.`);
      return s.toUpperCase();
    case 'url':
      if (!/^(https?:\/\/|\/)/i.test(s)) throw imobError(`${c.label} deve começar com http.`);
      return s.slice(0, c.max || 2000);
    default: {
      let out = s.slice(0, c.max || 255);
      if (c.lower) out = out.toLowerCase();
      if (c.upper) out = out.toUpperCase();
      return out;
    }
  }
}

/** Valor do banco → célula. DATE chega como texto (`::text` no SELECT). */
function toCell(c, v) {
  if (v === null || v === undefined) return null;
  if (c.type === 'date') return String(v).slice(0, 10);
  if (v instanceof Date) return v.toISOString();
  if (c.type === 'urls') return Array.isArray(v) ? v.join('\n') : String(v);
  if (c.type === 'json') return JSON.stringify(v, null, 2);
  if (c.type === 'money' || c.type === 'number' || c.type === 'int') return Number(v);
  return v;
}

const selectList = (def) =>
  ['t.id', ...def.columns.map((c) => (c.type === 'date' ? `t.${c.key}::text AS ${c.key}` : `t.${c.key}`))].join(', ');

const whereSql = (clauses) => (clauses.length ? `WHERE ${clauses.join(' AND ')}` : '');

/** Texto pelo qual uma coluna é buscada e ordenada: relações usam o nome, não o id. */
function displaySql(c) {
  if (c.ref === 'tenants') return `(SELECT r.name FROM ig_tenants r WHERE r.id = t.${c.key})`;
  if (c.ref === 'properties') return `(SELECT r.title FROM ig_properties r WHERE r.id = t.${c.key})`;
  return `t.${c.key}`;
}

function uniqueMessage(err) {
  const where = String(err.constraint || '');
  if (where.includes('custom_domain')) return 'Este domínio já está em uso por outro cliente.';
  if (where.includes('reference_month')) return 'Este cliente já tem fatura nesse mês.';
  return 'Já existe um registro com esses dados.';
}

/**
 * @param {object} deps
 * @param {{query: Function, connect?: Function}} deps.db
 * @param {(req) => Promise<{email: string}>} deps.requireAdmin
 */
export function createImobDatabase({ db, requireAdmin }) {
  async function transaction(fn) {
    if (!db.connect) return fn(db);
    const client = await db.connect();
    try {
      await client.query('BEGIN');
      const result = await fn(client);
      await client.query('COMMIT');
      return result;
    } catch (err) {
      await client.query('ROLLBACK').catch(() => {});
      throw err;
    } finally {
      client.release();
    }
  }

  const audit = (q, admin, action, def, id, before, changes) =>
    q.query(
      `INSERT INTO ig_admin_audit (admin_email, action, table_name, row_id, before, changes)
       VALUES ($1, $2, $3, $4, $5, $6)`,
      [admin.email, action, def.table, String(id), before ? JSON.stringify(before) : null, changes ? JSON.stringify(changes) : null],
    );

  async function findRow(q, def, id) {
    const clauses = ['t.id = $1', ...(def.where ? [def.where] : [])];
    const res = await q.query(`SELECT ${selectList(def)} FROM ${def.table} t ${whereSql(clauses)} LIMIT 1`, [id]);
    if (!res.rows[0]) throw imobError('Registro não encontrado.', 404);
    return res.rows[0];
  }

  async function relationOptions(def) {
    const refs = new Set(def.columns.map((c) => c.ref).filter(Boolean));
    const out = {};
    if (refs.has('tenants')) {
      const res = await db.query('SELECT id, name FROM ig_tenants ORDER BY name');
      out.tenants = res.rows.map((r) => ({ value: r.id, label: r.name }));
    }
    if (refs.has('properties')) {
      const res = await db.query('SELECT id, title, tenant_id FROM ig_properties ORDER BY title LIMIT 3000');
      out.properties = res.rows.map((r) => ({ value: r.id, label: r.title, group: r.tenant_id }));
    }
    return out;
  }

  async function adminDbTables(req) {
    await requireAdmin(req);
    return Promise.all(Object.entries(IMOB_DB_TABLES).map(async ([key, def]) => {
      const res = await db.query(`SELECT COUNT(*)::int AS n FROM ${def.table} t ${whereSql(def.where ? [def.where] : [])}`);
      return { key, label: def.label, count: res.rows[0]?.n ?? 0 };
    }));
  }

  async function adminDbRows(req, args = {}) {
    await requireAdmin(req);
    const def = tableDef(args.table);
    const clauses = def.where ? [def.where] : [];
    const params = [];
    const search = String(args.search ?? '').trim();
    if (search) {
      params.push(`%${search}%`);
      const fields = def.columns.filter((c) => c.type !== 'json').map((c) => `${displaySql(c)}::text`);
      clauses.push(`CONCAT_WS(' ', ${fields.join(', ')}) ILIKE $${params.length}`);
    }
    const sortColumn = def.columns.find((c) => c.key === args.sort);
    const order = sortColumn
      ? `${displaySql(sortColumn)} ${args.desc === true ? 'DESC' : 'ASC'} NULLS LAST, t.id`
      : def.order;
    const pageSize = Math.min(Math.max(Math.round(Number(args.pageSize) || 50), 1), 200);
    const page = Math.max(Math.round(Number(args.page) || 0), 0);
    const where = whereSql(clauses);

    const total = await db.query(`SELECT COUNT(*)::int AS n FROM ${def.table} t ${where}`, params);
    const res = await db.query(
      `SELECT ${selectList(def)} FROM ${def.table} t ${where} ORDER BY ${order} LIMIT ${pageSize} OFFSET ${page * pageSize}`,
      params,
    );
    const refs = await relationOptions(def);

    return {
      key: args.table,
      label: def.label,
      note: def.note || null,
      createMode: def.createMode || (def.canCreate ? 'row' : null),
      canDelete: Boolean(def.canDelete),
      total: total.rows[0]?.n ?? 0,
      page,
      pageSize,
      columns: def.columns.map((c) => ({
        key: c.key,
        label: c.label,
        type: c.type,
        editable: !c.ro && !c.createOnly,
        creatable: !c.ro,
        required: Boolean(c.required),
        options: c.ref ? refs[c.ref] || [] : c.options || [],
      })),
      // Células em lista, na ordem das colunas: o app não depende de nomes de chave.
      rows: res.rows.map((r) => ({
        id: String(r.id),
        title: String(r[def.title] ?? '') || def.label,
        locked: Boolean(def.lockedWhen?.(r)),
        cells: def.columns.map((c) => toCell(c, r[c.key])),
      })),
    };
  }

  /** Só as chaves conhecidas e permitidas; qualquer outra derruba o pedido. */
  function cleanValues(def, values, creating) {
    if (!values || typeof values !== 'object' || Array.isArray(values)) throw imobError('Nada para salvar.');
    const out = {};
    for (const [key, raw] of Object.entries(values)) {
      const c = def.columns.find((x) => x.key === key);
      if (!c || c.ro || (c.createOnly && !creating)) throw imobError(`O campo "${key}" não pode ser alterado.`);
      out[key] = cleanCell(c, raw);
    }
    return out;
  }

  async function checkLeadProperty(q, tenantId, propertyId) {
    if (!propertyId) return;
    const res = await q.query('SELECT id FROM ig_properties WHERE id = $1 AND tenant_id = $2 LIMIT 1', [propertyId, tenantId]);
    if (!res.rows[0]) throw imobError('Este imóvel é de outro cliente.');
  }

  async function createRow(q, admin, def, values) {
    const fields = cleanValues(def, values, true);
    for (const c of def.columns) {
      if (c.required && c.type !== 'select' && (fields[c.key] === undefined || fields[c.key] === null)) {
        throw imobError(`Preencha ${c.label}.`);
      }
    }
    // Vazios ficam de fora para valer o padrão do banco.
    for (const [k, v] of Object.entries(fields)) if (v === null) delete fields[k];
    Object.assign(fields, def.fixed);

    if (def.table === 'ig_leads') await checkLeadProperty(q, fields.tenant_id, fields.property_id);
    if (def.table === 'ig_properties') {
      const base = slugify(fields.title, 'imovel');
      const taken = await q.query('SELECT slug FROM ig_properties WHERE tenant_id = $1 AND slug LIKE $2', [fields.tenant_id, `${base}%`]);
      const used = new Set(taken.rows.map((r) => r.slug));
      let slug = base;
      for (let i = 2; used.has(slug); i += 1) slug = `${base}-${i}`;
      fields.slug = slug;
    }
    if (def.table === 'gt_leads') fields.created_by = admin.email;
    if (def.table === 'ig_invoices' && fields.status === 'paid') fields.paid_at = new Date();

    const cols = Object.keys(fields);
    const res = await q.query(
      `INSERT INTO ${def.table} (${cols.join(', ')}) VALUES (${cols.map((_, i) => `$${i + 1}`).join(', ')}) RETURNING id`,
      cols.map((k) => fields[k]),
    );
    const id = String(res.rows[0].id);
    await audit(q, admin, 'create', def, id, null, fields);
    return { id };
  }

  async function updateRow(q, admin, def, id, values) {
    const fields = cleanValues(def, values, false);
    if (!Object.keys(fields).length) throw imobError('Nada para atualizar.');
    const before = await findRow(q, def, id);
    if (def.lockedWhen?.(before)) throw imobError('Fatura paga não pode ser alterada.', 409);

    if (def.table === 'ig_leads' && fields.property_id) await checkLeadProperty(q, before.tenant_id, fields.property_id);
    if (def.table === 'ig_tenants' && fields.payment_status && fields.canceled_at === undefined) {
      // Mesma regra do cadastro do cliente: a data de cancelamento acompanha o pagamento.
      if (fields.payment_status !== 'cancelado') fields.canceled_at = null;
      else if (!before.canceled_at) fields.canceled_at = new Date().toISOString().slice(0, 10);
    }
    if (def.table === 'ig_support_tickets' && fields.admin_reply !== undefined) {
      fields.replied_at = fields.admin_reply ? new Date() : null;
    }
    if (def.table === 'ig_invoices') {
      if (fields.status === 'paid') fields.paid_at = new Date();
      // O PIX gerado vale para o valor e o vencimento antigos; o próximo acesso gera outro.
      if (fields.amount !== undefined || fields.due_date !== undefined) {
        fields.pix_code = null;
        fields.pix_qr_base64 = null;
      }
    }

    const cols = Object.keys(fields);
    const set = cols.map((c, i) => `${c} = $${i + 2}`).join(', ');
    const guard = def.table === 'ig_invoices' ? " AND status <> 'paid'" : '';
    const res = await q.query(
      `UPDATE ${def.table} SET ${set}${def.touch ? ', updated_at = NOW()' : ''} WHERE id = $1${guard} RETURNING id`,
      [id, ...cols.map((k) => fields[k])],
    );
    if (!res.rows[0]) throw imobError('O registro mudou enquanto você editava. Atualize a tela.', 409);
    await audit(q, admin, 'update', def, id, before, fields);
    return { id };
  }

  async function adminDbSave(req, args = {}) {
    const admin = await requireAdmin(req);
    const def = tableDef(args.table);
    const creating = isEmpty(args.id);
    if (creating && !def.canCreate) {
      throw imobError(def.createMode === 'tenant' ? 'Crie o cliente pelo cadastro de cliente.' : 'Esta tabela não aceita novos registros.', 403);
    }
    if (!def.columns.some((c) => !c.ro)) throw imobError('Esta tabela é somente leitura.', 403);
    try {
      return await transaction((q) =>
        creating ? createRow(q, admin, def, args.values) : updateRow(q, admin, def, rowId(def, args.id), args.values));
    } catch (err) {
      if (err?.code === '23505') throw imobError(uniqueMessage(err), 409);
      if (err?.code === '23503') throw imobError('O cliente ou imóvel escolhido não existe mais.', 409);
      throw err;
    }
  }

  /** O que some junto com a linha, o que impede a exclusão e o que precisa ser digitado para confirmar. */
  async function deletePlan(q, def, id) {
    if (!def.canDelete) throw imobError('Esta tabela não permite excluir.', 403);
    const row = await findRow(q, def, id);
    const plan = { row, title: String(row[def.title] ?? ''), blocked: null, warning: null, requireText: null, cascade: [], children: {} };

    if (def.lockedWhen?.(row)) plan.blocked = 'Fatura paga faz parte do histórico financeiro e não pode ser excluída.';
    else if (def.table === 'ig_invoices' && row.payment_id) {
      plan.warning = 'Há um PIX gerado para esta fatura. Se ele for pago depois da exclusão, a baixa não acontece.';
    }
    if (def.table === 'ig_properties') {
      const leads = await q.query('SELECT COUNT(*)::int AS n FROM ig_leads WHERE property_id = $1', [id]);
      if (leads.rows[0]?.n) plan.cascade.push({ label: 'Leads que ficam sem imóvel', count: leads.rows[0].n });
    }
    if (def.table === 'ig_tenants') {
      plan.requireText = plan.title;
      for (const [name, table, label] of [
        ['properties', 'ig_properties', 'Imóveis excluídos'],
        ['leads', 'ig_leads', 'Leads excluídos'],
        ['tickets', 'ig_support_tickets', 'Chamados excluídos'],
        ['invoices', 'ig_invoices', 'Faturas excluídas'],
      ]) {
        const res = await q.query(`SELECT * FROM ${table} WHERE tenant_id = $1`, [id]);
        plan.children[name] = res.rows;
        if (res.rows.length) plan.cascade.push({ label, count: res.rows.length });
      }
      if (plan.children.invoices.some((i) => i.status === 'paid')) {
        plan.blocked = 'Este cliente tem fatura paga. Em vez de excluir, mude o status para Suspenso e o pagamento para Cancelado.';
      }
      const rents = await q.query(
        `SELECT 1 FROM ig_rent_charges h WHERE h.tenant_id = $1 AND (h.status = 'paid'
            OR EXISTS (SELECT 1 FROM ig_owner_payouts o WHERE o.charge_id = h.id AND o.status = 'paid')) LIMIT 1`,
        [id],
      );
      if (rents.rows.length) plan.blocked = 'Este cliente tem aluguéis baixados ou repasses pagos no ERP. Suspenda em vez de excluir.';
      const logins = await q.query(
        "SELECT email FROM auth_users WHERE organization_slug = $1 AND role IN ('imobgrowth_admin', 'imobgrowth_corretor')",
        [row.slug],
      );
      if (logins.rows.length) plan.cascade.push({ label: 'Logins desativados', count: logins.rows.length });
    }
    return plan;
  }

  async function adminDbDeletePreview(req, args = {}) {
    await requireAdmin(req);
    const def = tableDef(args.table);
    const { title, blocked, warning, requireText, cascade } = await deletePlan(db, def, rowId(def, args.id));
    return { title, blocked, warning, requireText, cascade };
  }

  async function adminDbDelete(req, args = {}) {
    const admin = await requireAdmin(req);
    const def = tableDef(args.table);
    const id = rowId(def, args.id);
    return transaction(async (q) => {
      const plan = await deletePlan(q, def, id);
      if (plan.blocked) throw imobError(plan.blocked, 409);
      if (plan.requireText && String(args.confirm ?? '').trim() !== plan.requireText.trim()) {
        throw imobError(`Digite "${plan.requireText}" para confirmar.`);
      }
      await audit(q, admin, 'delete', def, id, { row: plan.row, ...plan.children }, null);

      const guard =
        def.table === 'ig_invoices' ? " AND status <> 'paid'"
          : def.table === 'ig_tenants' ? " AND NOT EXISTS (SELECT 1 FROM ig_invoices i WHERE i.tenant_id = $1 AND i.status = 'paid')"
            : '';
      const res = await q.query(`DELETE FROM ${def.table} WHERE id = $1${guard} RETURNING id`, [id]);
      if (!res.rows[0]) throw imobError('O registro mudou enquanto você excluía. Atualize a tela.', 409);

      if (def.table === 'ig_tenants') {
        // Quem também tem acesso a outro app continua ativo.
        await q.query(
          `UPDATE auth_users u SET active = false
            WHERE u.organization_slug = $1 AND u.role IN ('imobgrowth_admin', 'imobgrowth_corretor')
              AND NOT EXISTS (SELECT 1 FROM user_app_access a WHERE a.user_id = u.id AND a.app <> 'imobgrowth')`,
          [plan.row.slug],
        );
        await q.query("DELETE FROM user_app_access WHERE app = 'imobgrowth' AND organization_slug = $1", [plan.row.slug]);
      }
      return { ok: true };
    });
  }

  return { adminDbTables, adminDbRows, adminDbDeletePreview, adminDbSave, adminDbDelete };
}
