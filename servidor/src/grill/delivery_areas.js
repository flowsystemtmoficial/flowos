// Áreas de entrega do GrillFlow: bairro/região com taxa, pedido mínimo e tempo estimado.

const MAX_NAME = 80;
const MAX_ETA_MINUTES = 600;

function money(value, label) {
  const n = Number(value ?? 0);
  if (!Number.isFinite(n) || n < 0) throw new Error(`${label} inválido`);
  return Math.round(n * 100) / 100;
}

/** Valida e normaliza os campos de uma área recebida do app. */
export function normalizeDeliveryArea(args) {
  const name = typeof args?.name === 'string' ? args.name.replace(/\s+/g, ' ').trim() : '';
  if (!name) throw new Error('Informe o nome da área de entrega');
  if (name.length > MAX_NAME) throw new Error(`O nome da área deve ter até ${MAX_NAME} caracteres`);

  const fee = money(args?.fee, 'Taxa de entrega');
  const minOrder = money(args?.minOrder, 'Pedido mínimo');

  let etaMinutes = null;
  if (args?.etaMinutes !== undefined && args?.etaMinutes !== null && args?.etaMinutes !== '') {
    const eta = Number(args.etaMinutes);
    if (!Number.isInteger(eta) || eta < 0 || eta > MAX_ETA_MINUTES) throw new Error('Tempo estimado inválido');
    etaMinutes = eta === 0 ? null : eta;
  }

  return { name, fee, minOrder, etaMinutes };
}
