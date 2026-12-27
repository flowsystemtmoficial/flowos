// Chamados do GrillFlow: o restaurante abre no app, o ChefGrowth responde no painel.

export const TICKET_STATUSES = new Set(['open', 'answered', 'closed']);
export const MAX_OPEN_TICKETS = 10;

function ticketError(message, statusCode = 400) {
  const err = new Error(message);
  err.statusCode = statusCode;
  return err;
}

export function cleanTicketInput(args = {}) {
  const subject = String(args.subject ?? '').trim().slice(0, 140);
  const message = String(args.message ?? '').trim().slice(0, 4000);
  if (subject.length < 3) throw ticketError('Escreva o assunto do chamado.');
  if (message.length < 5) throw ticketError('Conte o que está acontecendo.');
  return { subject, message };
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

export function createGrillTicketHandlers({ grillPool, requireAdmin, getUser, ready }) {
  async function requireMember(req) {
    const user = await getUser(req);
    if (!user?.orgSlug) throw ticketError('Entre com a conta do restaurante para falar com o suporte.', 403);
    await ready();
    return user;
  }

  return {
    queries: {
      'grill:listMyTickets': async (req) => {
        const user = await requireMember(req);
        const res = await grillPool.query(
          'SELECT * FROM grill_support_tickets WHERE organization_slug = $1 ORDER BY created_at DESC LIMIT 50',
          [user.orgSlug],
        );
        return res.rows.map(toTicket);
      },
      'grill:adminListTickets': async (req, args = {}) => {
        await requireAdmin(req);
        await ready();
        const params = [];
        let where = '';
        if (args.status && args.status !== 'all') {
          if (!TICKET_STATUSES.has(args.status)) throw ticketError('Status inválido.');
          params.push(args.status);
          where = 'WHERE k.status = $1';
        }
        const res = await grillPool.query(
          `SELECT k.*, o.name AS tenant_name, o.whatsapp AS tenant_whatsapp
             FROM grill_support_tickets k LEFT JOIN organizations o ON o.slug = k.organization_slug
             ${where}
            ORDER BY (k.status = 'open') DESC, k.created_at DESC LIMIT 300`,
          params,
        );
        return res.rows.map(toTicket);
      },
    },
    mutations: {
      'grill:createTicket': async (req, args = {}) => {
        const user = await requireMember(req);
        const f = cleanTicketInput(args);
        const open = await grillPool.query(
          "SELECT COUNT(*)::int AS n FROM grill_support_tickets WHERE organization_slug = $1 AND status <> 'closed'",
          [user.orgSlug],
        );
        if ((open.rows[0]?.n ?? 0) >= MAX_OPEN_TICKETS) {
          throw ticketError('Você já tem vários chamados em aberto. Aguarde a resposta antes de abrir outro.', 429);
        }
        const res = await grillPool.query(
          'INSERT INTO grill_support_tickets (organization_slug, opened_by, subject, message) VALUES ($1, $2, $3, $4) RETURNING *',
          [user.orgSlug, user.email ?? null, f.subject, f.message],
        );
        return toTicket(res.rows[0]);
      },
      'grill:adminReplyTicket': async (req, args = {}) => {
        await requireAdmin(req);
        await ready();
        if (!args.id) throw ticketError('id é obrigatório.');
        const reply = args.reply == null ? null : String(args.reply).trim().slice(0, 4000) || null;
        let status = args.status;
        if (status === undefined) status = reply ? 'answered' : null;
        if (status !== null && !TICKET_STATUSES.has(status)) throw ticketError('Status inválido.');
        if (!reply && !status) throw ticketError('Nada para atualizar.');
        const res = await grillPool.query(
          `UPDATE grill_support_tickets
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
