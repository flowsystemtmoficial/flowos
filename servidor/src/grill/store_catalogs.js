// Cadastros simples da loja: motivos de cancelamento, status da venda e turnos.
// Regras puras (sem banco) para ficarem testáveis; o acesso ao banco está em routes/grill_pdv_catalogs.js.

export const DEFAULT_CANCEL_REASONS = ['Erro de lançamento', 'Desistência do cliente', 'Item indisponível'];

/** Status padrão: não podem ser removidos (protegidos). */
export const DEFAULT_SALE_STATUSES = [
  { name: 'Aberta', color: '#3B82F6' },
  { name: 'Fechada', color: '#22C55E' },
  { name: 'Cancelada', color: '#EF4444' },
];

export const DEFAULT_SHIFTS = [
  { name: 'Almoço', startTime: '11:00', endTime: '15:00' },
  { name: 'Jantar', startTime: '18:00', endTime: '23:00' },
];

function cleanName(raw, label, max = 60) {
  const name = typeof raw === 'string' ? raw.replace(/\s+/g, ' ').trim() : '';
  if (!name) throw new Error(`${label} obrigatório`);
  if (name.length > max) throw new Error(`${label} deve ter no máximo ${max} caracteres`);
  return name;
}

export function normalizeCancelReason(args) {
  return { name: cleanName(args?.name, 'Motivo') };
}

export function normalizeHexColor(raw, fallback = '#6B7280') {
  const c = typeof raw === 'string' ? raw.trim() : '';
  return /^#[0-9a-fA-F]{6}$/.test(c) ? c.toUpperCase() : fallback;
}

export function normalizeSaleStatus(args) {
  return { name: cleanName(args?.name, 'Nome do status', 40), color: normalizeHexColor(args?.color) };
}

export function normalizeTime(raw, label) {
  const t = typeof raw === 'string' ? raw.trim() : '';
  const m = /^([01]?\d|2[0-3]):([0-5]\d)$/.exec(t);
  if (!m) throw new Error(`${label} inválido (use HH:MM)`);
  return `${m[1].padStart(2, '0')}:${m[2]}`;
}

export function normalizeShift(args) {
  return {
    name: cleanName(args?.name, 'Nome do turno', 40),
    startTime: normalizeTime(args?.startTime, 'Horário inicial'),
    endTime: normalizeTime(args?.endTime, 'Horário final'),
  };
}

/** Motivo livre gravado no cancelamento de mesa/pedido: opcional, sem espaços sobrando, até 200 caracteres. */
export function normalizeCancelReasonText(raw) {
  const text = typeof raw === 'string' ? raw.replace(/\s+/g, ' ').trim() : '';
  return text ? text.slice(0, 200) : null;
}
