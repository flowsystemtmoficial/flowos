// FightGrowth — tabelas e regras do "Banco de dados" do painel. O motor é comum: ../admin_db/engine.js.
import { col, createAdminDatabase, createdAt, ro, selectWith } from '../admin_db/engine.js';
import { IMOB_DB_TABLES } from '../imobgrowth/database.js';
import { TICKET_STATUSES } from '../grill/support_tickets.js';

const select = selectWith({ open: 'Aberto', answered: 'Respondido', closed: 'Fechado' });

// Alunos (`fitflow_user`) ficam de fora: aqui só a equipe das academias.
const LOGIN_FILTER = `((t.role LIKE 'fitflow%' AND t.role <> 'fitflow_user') OR EXISTS (SELECT 1 FROM user_app_access a WHERE a.user_id = t.id AND a.app = 'fitflow' AND a.role <> 'fitflow_user'))`;

export const FIT_DB_TABLES = {
  clientes: {
    pool: 'fitflow', table: 'organizations', label: 'Academias', title: 'name', idColumn: 'slug', idType: 'text',
    order: 't.created_at DESC',
    note: 'A academia nasce em Clientes › Nova academia. Contrato e situação se mudam na ficha dela.',
    columns: [
      col('name', 'Nome', 'text', { required: true, max: 255 }),
      ro('slug', 'Slug'),
      col('app_name', 'Nome do app', 'text', { max: 100 }),
      col('owner_name', 'Dono', 'text', { max: 255 }),
      col('phone', 'WhatsApp', 'text', { max: 40 }),
      ro('lifecycle_status', 'Situação'),
      col('billing_day', 'Dia de vencimento', 'int', { min: 1, maxValue: 31 }),
      col('lifecycle_notes', 'Notas', 'longtext', { max: 2000 }),
      col('primary_color', 'Cor principal', 'color'),
      col('secondary_color', 'Cor secundária', 'color'),
      col('logo_url', 'Logo (URL)', 'url', { max: 512 }),
      createdAt(),
    ],
  },
  chamados: {
    pool: 'fitflow', table: 'fit_support_tickets', label: 'Chamados', title: 'subject', idType: 'uuid', touch: true,
    canCreate: true, canDelete: true, order: 't.created_at DESC',
    columns: [
      col('subject', 'Assunto', 'text', { required: true, max: 140 }),
      col('organization_slug', 'Academia', 'relation', { ref: 'academies', required: true, createOnly: true, clean: (s) => s }),
      select('status', 'Status', TICKET_STATUSES, { required: true }),
      col('message', 'Mensagem', 'longtext', { required: true, max: 4000 }),
      col('admin_reply', 'Resposta', 'longtext', { max: 4000 }),
      ro('replied_at', 'Respondido em', 'datetime'),
      ro('opened_by', 'Aberto por'),
      createdAt(),
    ],
  },
  faturas: {
    pool: 'fitflow', table: 'fit_invoices', label: 'Faturas', title: 'plan_name', idType: 'uuid',
    order: 't.due_date DESC NULLS LAST, t.created_at DESC',
    note: 'Somente leitura: a cobrança segue o fluxo atual do PIX.',
    columns: [
      ro('organization_id', 'Academia', 'relation', { ref: 'academiesById' }),
      ro('invoice_type', 'Tipo'),
      ro('amount_cents', 'Valor (centavos)', 'int'),
      ro('due_date', 'Vencimento', 'date'),
      ro('status', 'Status'),
      ro('plan_name', 'Plano'),
      ro('payment_id', 'ID do pagamento'),
      createdAt(),
    ],
  },
  // Mesmas colunas do funil do ImobGrowth; só muda o produto em `gt_leads`.
  funil: {
    ...IMOB_DB_TABLES.funil,
    pool: 'global',
    where: "t.product_id = 'fitflow'",
    fixed: { product_id: 'fitflow' },
  },
  planos: {
    pool: 'fitflow', table: 'fit_plan_catalog', label: 'Planos do site', title: 'published_by', idType: 'int',
    order: 't.id', note: 'Somente leitura: os planos são editados em Precificação.',
    columns: IMOB_DB_TABLES.planos.columns,
  },
  logins: {
    pool: 'global', table: 'auth_users', label: 'Logins', title: 'email', idType: 'int',
    order: 't.created_at DESC', where: LOGIN_FILTER,
    note: 'Somente leitura. Senha e acesso são geridos em Usuários.',
    columns: [
      ro('email', 'E-mail'),
      ro('username', 'Usuário'),
      ro('role', 'Papel'),
      ro('organization_slug', 'Academia (slug)'),
      ro('active', 'Ativo', 'bool'),
      ro('last_login_at', 'Último login', 'datetime'),
      createdAt(),
    ],
  },
};

export function createFitDatabase({ fitflowPool, pool, requireAdmin, ready }) {
  const academies = async (value) =>
    (await fitflowPool.query(`SELECT ${value} AS value, name FROM organizations ORDER BY name`)).rows.map((r) => ({ value: r.value, label: r.name }));

  return createAdminDatabase({
    tables: FIT_DB_TABLES,
    dbFor: (def) => (def.pool === 'fitflow' ? fitflowPool : pool),
    requireAdmin,
    auditTable: 'fit_admin_audit',
    ready,
    relations: {
      academies: {
        sql: (column) => `(SELECT o.name FROM organizations o WHERE o.slug = t.${column})`,
        options: () => academies('slug'),
      },
      academiesById: {
        sql: (column) => `(SELECT o.name FROM organizations o WHERE o.id = t.${column})`,
        options: () => academies('id'),
      },
    },
    hooks: {
      async prepareCreate(q, admin, def, fields) {
        if (def.table === 'gt_leads') fields.created_by = admin.email;
        if (def.table === 'fit_support_tickets') {
          const found = await q.query('SELECT 1 FROM organizations WHERE slug = $1 LIMIT 1', [fields.organization_slug]);
          if (!found.rows[0]) {
            const err = new Error('Academia não encontrada.');
            err.statusCode = 404;
            throw err;
          }
        }
      },
      async prepareUpdate(q, def, fields) {
        if (def.table === 'fit_support_tickets' && fields.admin_reply !== undefined) {
          fields.replied_at = fields.admin_reply ? new Date() : null;
        }
      },
    },
  });
}
