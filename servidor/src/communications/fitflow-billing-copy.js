const months=['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro','novembro','dezembro'];

export function monthlyReference(value) {
  const text=value instanceof Date && !Number.isNaN(value.getTime()) ? value.toISOString() : String(value || '');
  const match=/^(\d{4})-(\d{2})(?:-|$)/.exec(text);
  const month=Number(match?.[2]);
  return match && month>=1 && month<=12 ? `${months[month-1]}/${match[1]}` : null;
}

export function billingReminderCopy(ct,payment) {
  const amount=(Number(payment.expected_amount)/100).toLocaleString('pt-BR',{style:'currency',currency:'BRL'});
  const reference=monthlyReference(payment.reference_month);
  const overdue=payment.days_until!=null ? Number(payment.days_until)<0 : payment.status==='late';
  return `Oi! Tudo bem? 😊 Sou a Lia, assistente virtual do ${ct}.\n\nPassando para lembrar que sua mensalidade${reference ? ` referente a ${reference}` : ' (mês de referência não informado no cadastro)'} de ${amount} ${overdue ? 'está atrasada' : 'está em aberto'} no sistema.\n\nSe quiser consultar e pagar pelo Pix, é só escrever mensalidade que eu te ajudo. 🥊\nSe você acabou de pagar, pode levar um tempinho para a confirmação aparecer por aqui.`;
}
