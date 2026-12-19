// Regras puras do cadastro de clientes do GrillFlow (vários endereços por cliente).
// Sem banco aqui: as rotas em routes/grill_pdv_routes.js usam estas funções e os testes cobrem tudo.

export const MAX_CUSTOMER_ADDRESSES = 20;
const MAX_FIELD = 200;

function text(value) {
  if (value === null || value === undefined) return '';
  return String(value).trim().slice(0, MAX_FIELD);
}

/** "Rua das Flores, 120 - apto 3 - Centro - Canoas" (mesmo texto que o PDV C# monta). */
export function composeAddress(addr) {
  if (!addr || typeof addr !== 'object') return '';
  const first = [text(addr.street), text(addr.number)].filter(Boolean).join(', ');
  return [first, text(addr.complement), text(addr.neighborhood), text(addr.city)].filter(Boolean).join(' - ');
}

/** Mantém só endereços com rua, limpa os campos, remove repetidos e limita a quantidade. */
export function normalizeAddresses(input) {
  if (!Array.isArray(input)) return [];
  const out = [];
  const seen = new Set();
  for (const raw of input) {
    if (!raw || typeof raw !== 'object') continue;
    const addr = {
      street: text(raw.street),
      number: text(raw.number),
      complement: text(raw.complement),
      neighborhood: text(raw.neighborhood),
      city: text(raw.city),
      reference: text(raw.reference),
    };
    if (!addr.street) continue;
    const key = composeAddress(addr).toLowerCase();
    if (seen.has(key)) continue;
    seen.add(key);
    out.push(addr);
    if (out.length >= MAX_CUSTOMER_ADDRESSES) break;
  }
  return out;
}

/**
 * Lista de endereços de uma linha de grill_customers. Cliente antigo (só `address` em texto,
 * `addresses` vazio) vira um endereço único com o texto inteiro.
 */
export function legacyAddressList(row) {
  const list = normalizeAddresses(row?.addresses);
  if (list.length > 0) return list;
  const legacy = text(row?.address);
  return legacy ? [{ street: legacy, number: '', complement: '', neighborhood: '', city: '', reference: '' }] : [];
}

/** Valida e normaliza o payload de grill:customers:create / update. */
export function normalizeCustomerInput(args) {
  const name = text(args?.name);
  if (!name) throw new Error('Informe o nome do cliente.');
  const addresses = normalizeAddresses(args?.addresses);
  // Apps antigos mandam só `address` em texto: vira o único endereço.
  const legacy = text(args?.address);
  const list = addresses.length > 0 || !legacy
    ? addresses
    : [{ street: legacy, number: '', complement: '', neighborhood: '', city: '', reference: '' }];
  return {
    name,
    phone: text(args?.phone) || null,
    email: text(args?.email) || null,
    document: text(args?.document).slice(0, 30) || null,
    notes: typeof args?.notes === 'string' && args.notes.trim() ? args.notes.trim().slice(0, 500) : null,
    addresses: list,
    // Texto do endereço principal, para quem ainda lê só `address` (Flutter, sincronização).
    address: list.length > 0 ? composeAddress(list[0]) : null,
  };
}
