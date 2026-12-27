// ChefGrowth — tabelas e regras do "Banco de dados" do painel. O motor é comum: ../admin_db/engine.js.
import { col, createAdminDatabase, createdAt, ro, selectWith } from '../admin_db/engine.js';
import { IMOB_DB_TABLES } from '../imobgrowth/database.js';
import { GRILL_ORG_STATUSES, GRILL_PAYMENT_OVERRIDES } from './platform_admin.js';
import { TICKET_STATUSES } from './support_tickets.js';

const select = selectWith({
  active: 'Ativo', suspended: 'Suspenso', em_dia: 'Em dia', atrasado: 'Atrasado', teste: 'Em teste', expirado: 'Expirado',
  open: 'Aberto', answered: 'Respondido', closed: 'Fechado',
});

// `gt_invoices` é compartilhada entre produtos: só as faturas marcadas como GrillFlow.
const INVOICE_FILTER = "t.notes LIKE 'grillflow:%'";
const LOGIN_FILTER = `(t.role LIKE 'grill%' OR EXISTS (SELECT 1 FROM user_app_access a WHERE a.user_id = t.id AND a.app = 'grillflow'))`;

export const GRILL_DB_TABLES = {
  clientes: {
    pool: 'grill', table: 'organizations', label: 'Restaurantes', title: 'name', idColumn: 'slug', idType: 'text',
    order: 't.created_at DESC',
    note: 'O restaurante nasce no cadastro do app. Para tirar o acesso, mude o Status para Suspenso.',
    columns: [
      col('name', 'Nome', 'text', { required: true, max: 255 }),
      ro('slug', 'Slug'),
      col('app_name', 'Nome do app', 'text', { max: 100 }),
      col('whatsapp', 'WhatsApp', 'text', { max: 40 }),
      col('city', 'Cidade', 'text', { max: 120 }),
      select('status', 'Status', GRILL_ORG_STATUSES, { required: true }),
      select('payment_override', 'Pagamento (manual)', GRILL_PAYMENT_OVERRIDES),
      col('billing_monthly_fee', 'Mensalidade', 'money'),
      col('billing_setup_fee', 'Implantação', 'money'),
      col('billing_day', 'Dia de vencimento', 'int', { min: 1, maxValue: 31 }),
      col('billing_notes', 'Notas de cobrança', 'longtext', { max: 2000 }),
      col('primary_color', 'Cor principal', 'color'),
      col('secondary_color', 'Cor secundária', 'color'),
      col('logo_url', 'Logo (URL)', 'url', { max: 512 }),
      col('login_video_url', 'Vídeo de login (URL)', 'url', { max: 512 }),
      createdAt(),
    ],
  },
  chamados: {
    pool: 'grill', table: 'grill_support_tickets', label: 'Chamados', title: 'subject', idType: 'uuid', touch: true,
    canCreate: true, canDelete: true, order: 't.created_at DESC',
    columns: [
      col('subject', 'Assunto', 'text', { required: true, max: 140 }),
      col('organization_slug', 'Restaurante', 'relation', { ref: 'restaurants', required: true, createOnly: true, clean: (s) => s }),
      select('status', 'Status', TICKET_STATUSES, { required: true }),
      col('message', 'Mensagem', 'longtext', { required: true, max: 4000 }),
      col('admin_reply', 'Resposta', 'longtext', { max: 4000 }),
      ro('replied_at', 'Respondido em', 'datetime'),
      ro('opened_by', 'Aberto por'),
      createdAt(),
    ],
  },
  faturas: {
    pool: 'global', table: 'gt_invoices', label: 'Faturas', title: 'notes', idType: 'uuid',
    order: 't.due_date DESC NULLS LAST, t.created_at DESC', where: INVOICE_FILTER,
    note: 'Somente leitura: a cobrança segue o fluxo atual do PIX.',
    columns: [
      ro('client_id', 'Cliente', 'relation', { ref: 'billingClients' }),
      ro('amount', 'Valor', 'money'),
      ro('due_date', 'Vencimento', 'date'),
      ro('status', 'Status'),
      ro('payment_method', 'Forma'),
      ro('notes', 'Plano'),
      ro('payment_id', 'ID do pagamento'),
      createdAt(),
    ],
  },
  // Mesmas colunas do funil do ImobGrowth; só muda o produto em `gt_leads`.
  funil: {
    ...IMOB_DB_TABLES.funil,
    pool: 'global',
    where: "t.product_id = 'grillflow'",
    fixed: { product_id: 'grillflow' },
  },
  planos: {
    pool: 'grill', table: 'grill_plan_catalog', label: 'Planos do site', title: 'published_by', idType: 'int',
    order: 't.id', note: 'Somente leitura: os planos são editados em Precificação.',
    columns: IMOB_DB_TABLES.planos.columns,
  },
  logins: {
    pool: 'global', table: 'auth_users', label: 'Logins', title: 'email', idType: 'int',
    order: 't.created_at DESC', where: LOGIN_FILTER,
    note: 'Somente leitura. Senha e acesso são geridos na ficha do restaurante.',
    columns: [
      ro('email', 'E-mail'),
      ro('username', 'Usuário'),
      ro('role', 'Papel'),
      ro('organization_slug', 'Restaurante (slug)'),
      ro('grill_os_plan', 'Plano'),
      ro('grill_os_paid_until', 'Acesso até', 'datetime'),
      ro('active', 'Ativo', 'bool'),
      ro('last_login_at', 'Último login', 'datetime'),
      createdAt(),
    ],
  },
};

export function createGrillDatabase({ grillPool, pool, requireAdmin, ready }) {
  const restaurants = async () =>
    (await grillPool.query('SELECT slug, name FROM organizations ORDER BY name')).rows.map((r) => ({ value: r.slug, label: r.name }));

  return createAdminDatabase({
    tables: GRILL_DB_TABLES,
    dbFor: (def) => (def.pool === 'grill' ? grillPool : pool),
    requireAdmin,
    auditTable: 'grill_admin_audit',
    ready,
    relations: {
      restaurants: {
        sql: (column) => `(SELECT o.name FROM organizations o WHERE o.slug = t.${column})`,
        options: restaurants,
      },
      billingClients: {
        sql: (column) => `(SELECT c.name FROM gt_clients c WHERE c.id = t.${column})`,
        options: async () =>
          (await pool.query(
            "SELECT id, name FROM gt_clients c WHERE EXISTS (SELECT 1 FROM gt_invoices i WHERE i.client_id = c.id AND i.notes LIKE 'grillflow:%') ORDER BY name",
          )).rows.map((r) => ({ value: r.id, label: r.name })),
      },
    },
    hooks: {
      async prepareCreate(q, admin, def, fields) {
        if (def.table === 'gt_leads') fields.created_by = admin.email;
        if (def.table === 'grill_support_tickets') {
          const found = await q.query('SELECT 1 FROM organizations WHERE slug = $1 LIMIT 1', [fields.organization_slug]);
          if (!found.rows[0]) {
            const err = new Error('Restaurante não encontrado.');
            err.statusCode = 404;
            throw err;
          }
        }
      },
      async prepareUpdate(q, def, fields) {
        if (def.table === 'grill_support_tickets' && fields.admin_reply !== undefined) {
          fields.replied_at = fields.admin_reply ? new Date() : null;
        }
      },
    },
  });
}
