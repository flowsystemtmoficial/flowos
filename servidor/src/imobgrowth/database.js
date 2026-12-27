// ImobGrowth — tabelas e regras do "Banco de dados" do painel. O motor é comum: ../admin_db/engine.js.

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
import { auditSql, col, createAdminDatabase, createdAt, intZero, money, ro, selectWith } from '../admin_db/engine.js';

export { cleanCell } from '../admin_db/engine.js';

export const IMOB_AUDIT_SQL = auditSql('ig_admin_audit');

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

const select = selectWith(LABELS);
const tenantRef = () => col('tenant_id', 'Cliente', 'relation', { ref: 'tenants', required: true, createOnly: true });

export const IMOB_DB_TABLES = {
  clientes: {
    table: 'ig_tenants', label: 'Clientes', title: 'name', idType: 'uuid', touch: true,
    canDelete: true, createMode: 'tenant', order: 't.created_at DESC',
    deleteGuard: " AND NOT EXISTS (SELECT 1 FROM ig_invoices i WHERE i.tenant_id = $1 AND i.status = 'paid')",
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
    lockedMessage: 'Fatura paga não pode ser alterada.',
    lockedDeleteMessage: 'Fatura paga faz parte do histórico financeiro e não pode ser excluída.',
    updateGuard: " AND status <> 'paid'",
    deleteGuard: " AND status <> 'paid'",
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

async function checkLeadProperty(q, tenantId, propertyId) {
  if (!propertyId) return;
  const res = await q.query('SELECT id FROM ig_properties WHERE id = $1 AND tenant_id = $2 LIMIT 1', [propertyId, tenantId]);
  if (!res.rows[0]) throw imobError('Este imóvel é de outro cliente.');
}

const hooks = {
  uniqueMessage(err) {
    const where = String(err.constraint || '');
    if (where.includes('custom_domain')) return 'Este domínio já está em uso por outro cliente.';
    if (where.includes('reference_month')) return 'Este cliente já tem fatura nesse mês.';
    return null;
  },
  missingRefMessage: 'O cliente ou imóvel escolhido não existe mais.',

  async prepareCreate(q, admin, def, fields) {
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
  },

  async prepareUpdate(q, def, fields, before) {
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
  },

  async deletePlan(q, def, id, plan) {
    const { row } = plan;
    if (def.table === 'ig_invoices' && !plan.blocked && row.payment_id) {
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
  },

  async afterDelete(q, def, plan) {
    if (def.table !== 'ig_tenants') return;
    // Quem também tem acesso a outro app continua ativo.
    await q.query(
      `UPDATE auth_users u SET active = false
        WHERE u.organization_slug = $1 AND u.role IN ('imobgrowth_admin', 'imobgrowth_corretor')
          AND NOT EXISTS (SELECT 1 FROM user_app_access a WHERE a.user_id = u.id AND a.app <> 'imobgrowth')`,
      [plan.row.slug],
    );
    await q.query("DELETE FROM user_app_access WHERE app = 'imobgrowth' AND organization_slug = $1", [plan.row.slug]);
  },
};

/**
 * @param {object} deps
 * @param {{query: Function, connect?: Function}} deps.db
 * @param {(req) => Promise<{email: string}>} deps.requireAdmin
 */
export function createImobDatabase({ db, requireAdmin }) {
  return createAdminDatabase({
    tables: IMOB_DB_TABLES,
    dbFor: () => db,
    requireAdmin,
    auditTable: 'ig_admin_audit',
    hooks,
    relations: {
      tenants: {
        sql: (column) => `(SELECT r.name FROM ig_tenants r WHERE r.id = t.${column})`,
        options: async () => (await db.query('SELECT id, name FROM ig_tenants ORDER BY name')).rows.map((r) => ({ value: r.id, label: r.name })),
      },
      properties: {
        sql: (column) => `(SELECT r.title FROM ig_properties r WHERE r.id = t.${column})`,
        options: async () =>
          (await db.query('SELECT id, title, tenant_id FROM ig_properties ORDER BY title LIMIT 3000')).rows.map((r) => ({ value: r.id, label: r.title, group: r.tenant_id })),
      },
    },
  });
}
