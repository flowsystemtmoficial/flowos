export function formatInstallmentLabel(number: number): string {
  return number === 0 ? "Entrada" : `Parcela ${number}`;
}

export function formatBrlAmount(amount: number): string {
  return amount.toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
}

export function formatDueDatePtBr(isoDate: string): string {
  const [y, m, d] = isoDate.split("-").map(Number);
  if (!y || !m || !d) return isoDate;
  return `${String(d).padStart(2, "0")}/${String(m).padStart(2, "0")}/${y}`;
}

export type InstallmentChargeMessageInput = {
  clientName: string;
  installmentLabel: string;
  amountBrl: number;
  dueDateFormatted: string;
  checkoutUrl: string;
  vehicleName?: string;
};

export function buildInstallmentChargeMessage(input: InstallmentChargeMessageInput): string {
  const amount = formatBrlAmount(input.amountBrl);
  const vehicleLine = input.vehicleName ? `\nVeículo: ${input.vehicleName}` : "";

  return (
    `Olá, ${input.clientName}!` +
    `\n\nLembrete de pagamento: ${input.installmentLabel} no valor de ${amount}, com vencimento em ${input.dueDateFormatted}.${vehicleLine}` +
    `\n\nPague com Pix ou cartão pelo link:\n${input.checkoutUrl}` +
    `\n\nQualquer dúvida, estou à disposição.`
  );
}

export function buildInstallmentChargeEmailHtml(input: InstallmentChargeMessageInput): string {
  const amount = formatBrlAmount(input.amountBrl);
  const vehicleLine = input.vehicleName
    ? `<p><strong>Veículo:</strong> ${escapeHtml(input.vehicleName)}</p>`
    : "";

  return `
    <p>Olá, ${escapeHtml(input.clientName)}!</p>
    <p>Sua <strong>${escapeHtml(input.installmentLabel)}</strong> no valor de <strong>${amount}</strong> vence hoje (${escapeHtml(input.dueDateFormatted)}).</p>
    ${vehicleLine}
    <p><a href="${escapeHtml(input.checkoutUrl)}">Clique aqui para pagar com Pix ou cartão</a></p>
    <p>Ou copie o link: ${escapeHtml(input.checkoutUrl)}</p>
  `.trim();
}

function escapeHtml(value: string): string {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}
