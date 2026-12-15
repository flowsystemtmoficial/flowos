// Aviso por e-mail ao corretor quando chega um lead pelo formulário do site.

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
  const text = [`Você recebeu um novo contato pelo seu site (${tenant.name}).`, '', ...rows.map(([k, v]) => `${k}: ${v}`)].join('\n');
  const html =
    `<p>Você recebeu um novo contato pelo seu site (<strong>${esc(tenant.name)}</strong>).</p><ul>` +
    rows.map(([k, v]) => `<li><strong>${k}:</strong> ${esc(v)}</li>`).join('') +
    '</ul><p>Responda rápido: contatos atendidos em minutos fecham mais.</p>';
  return { subject, text, html };
}

/** Cria o `notify` do serviço a partir de um `sendEmail({ to, subject, html, text })`. */
export function createLeadNotifier(sendEmail) {
  return async ({ tenant, lead, propertyTitle }) => {
    await sendEmail({ to: tenant.email, ...buildLeadEmail({ tenant, lead, propertyTitle }) });
  };
}
