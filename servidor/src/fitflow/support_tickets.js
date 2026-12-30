// Chamados das academias: o gestor abre no painel dele, o FightGrowth responde no painel de gestão.
import { TICKET_STATUSES, MAX_OPEN_TICKETS, cleanTicketInput } from '../grill/support_tickets.js';

const MANAGER_ROLES = /^(admin|manager|fitflow_admin|fitflow_manager)$/i;

function ticketError(message, statusCode = 400) {
  const err = new Error(message);
  err.statusCode = statusCode;
  return err;
}

const toTicket = (r) => ({
  id: r.id,
  tenantId: r.organization_slug,
  tenantSlug: r.organization_slug,
  tenantName: r.tenant_name ?? null,
  tenantWhatsapp: r.tenant_whatsapp ?? null,
  subject: r.subject,
  message: r.message,
  status: r.status,
  adminReply: r.admin_reply,
  repliedAt: r.replied_at,
  createdAt: r.created_at,
});

export function createFitTicketHandlers({ fitflowPool, requireAdmin, getUser, ready }) {
  /** A academia vem do login: os argumentos não escolhem de quem é o chamado. */
  async function requireManager(req) {
    const user = await getUser(req);
    if (!user?.organization_id || !MANAGER_ROLES.test(String(user.role || ''))) {
      throw ticketError('Entre com a conta de gestor da academia para falar com o suporte.', 403);
    }
    await ready();
    const org = await fitflowPool.query(
      'SELECT COALESCE(slug, subdomain) AS slug FROM organizations WHERE id = $1 LIMIT 1',
      [user.organization_id],
    );
    if (!org.rows[0]?.slug) throw ticketError('Academia não encontrada.', 404);
    return { email: user.email, slug: org.rows[0].slug };
  }

  return {
    queries: {
      'fit:listMyTickets': async (req) => {
        const user = await requireManager(req);
        const res = await fitflowPool.query(
          'SELECT * FROM fit_support_tickets WHERE organization_slug = $1 ORDER BY created_at DESC LIMIT 50',
          [user.slug],
        );
        return res.rows.map(toTicket);
      },
      'fit:adminListTickets': async (req, args = {}) => {
        await requireAdmin(req);
        await ready();
        const params = [];
        let where = '';
        if (args.status && args.status !== 'all') {
          if (!TICKET_STATUSES.has(args.status)) throw ticketError('Status inválido.');
          params.push(args.status);
          where = 'WHERE k.status = $1';
        }
        const res = await fitflowPool.query(
          `SELECT k.*, o.name AS tenant_name, o.phone AS tenant_whatsapp
             FROM fit_support_tickets k LEFT JOIN organizations o ON o.slug = k.organization_slug
             ${where}
            ORDER BY (k.status = 'open') DESC, k.created_at DESC LIMIT 300`,
          params,
        );
        return res.rows.map(toTicket);
      },
    },
    mutations: {
      'fit:createTicket': async (req, args = {}) => {
        const user = await requireManager(req);
        const f = cleanTicketInput(args);
        const open = await fitflowPool.query(
          "SELECT COUNT(*)::int AS n FROM fit_support_tickets WHERE organization_slug = $1 AND status <> 'closed'",
          [user.slug],
        );
        if ((open.rows[0]?.n ?? 0) >= MAX_OPEN_TICKETS) {
          throw ticketError('Você já tem vários chamados em aberto. Aguarde a resposta antes de abrir outro.', 429);
        }
        const res = await fitflowPool.query(
          'INSERT INTO fit_support_tickets (organization_slug, opened_by, subject, message) VALUES ($1, $2, $3, $4) RETURNING *',
          [user.slug, user.email ?? null, f.subject, f.message],
        );
        return toTicket(res.rows[0]);
      },
      'fit:adminReplyTicket': async (req, args = {}) => {
        await requireAdmin(req);
        await ready();
        if (!args.id) throw ticketError('id é obrigatório.');
        const reply = args.reply == null ? null : String(args.reply).trim().slice(0, 4000) || null;
        let status = args.status;
        if (status === undefined) status = reply ? 'answered' : null;
        if (status !== null && !TICKET_STATUSES.has(status)) throw ticketError('Status inválido.');
        if (!reply && !status) throw ticketError('Nada para atualizar.');
        const res = await fitflowPool.query(
          `UPDATE fit_support_tickets
              SET admin_reply = COALESCE($2, admin_reply),
                  replied_at = CASE WHEN $2 IS NOT NULL THEN NOW() ELSE replied_at END,
                  status = COALESCE($3, status),
                  updated_at = NOW()
            WHERE id = $1 RETURNING *`,
          [args.id, reply, status],
        );
        if (!res.rows[0]) throw ticketError('Chamado não encontrado.', 404);
        return toTicket(res.rows[0]);
      },
    },
  };
}
