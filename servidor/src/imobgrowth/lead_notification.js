// Aviso por e-mail ao corretor quando chega um lead (site, portal ou integração).

const esc = (v) =>
  String(v ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');

/** Monta assunto, texto e HTML do aviso. Todo valor vindo do visitante é escapado. */
export function buildLeadEmail({ tenant, lead, propertyTitle }) {
  const who = lead.name || 'Alguém';
  const subject = propertyTitle ? `Novo lead: ${who} — ${propertyTitle}` : `Novo lead: ${who}`;
  const rows = [
    ['Nome', lead.name],
    ['Telefone', lead.phone],
    ['E-mail', lead.email],
    ['Imóvel', propertyTitle],
    ['Mensagem', lead.message],
  ].filter(([, v]) => v);
  const via = { olx: 'pelos portais', integracao: 'por uma integração' }[lead.source] || 'pelo seu site';
  const text = [`Você recebeu um novo contato ${via} (${tenant.name}).`, '', ...rows.map(([k, v]) => `${k}: ${v}`)].join('\n');
  const html =
    `<p>Você recebeu um novo contato ${via} (<strong>${esc(tenant.name)}</strong>).</p><ul>` +
    rows.map(([k, v]) => `<li><strong>${k}:</strong> ${esc(v)}</li>`).join('') +
    '</ul><p>Responda rápido: contatos atendidos em minutos fecham mais.</p>';
  return { subject, text, html };
}

/** Cria o `notify` do serviço a partir de um `sendEmail({ to, subject, html, text, from })`. */
export function createLeadNotifier(sendEmail) {
  return async ({ tenant, lead, propertyTitle }) => {
    // Sem IMOB_EMAIL_FROM, vale o remetente padrão (RESEND_FROM_EMAIL).
    const from = process.env.IMOB_EMAIL_FROM;
    await sendEmail({ to: tenant.email, ...(from ? { from } : {}), ...buildLeadEmail({ tenant, lead, propertyTitle }) });
  };
}
