// Fornecedores do GrillFlow: cadastro de quem vende insumos/produtos à loja.
import { isValidCnpj } from './fiscal_profile.js';

const LIMITS = { name: 100, contact: 80, email: 120, notes: 300 };

/** CPF válido pelos dígitos verificadores (só dígitos, 11, sem sequência repetida). */
export function isValidCpf(value) {
  const d = String(value ?? '').replace(/\D/g, '');
  if (d.length !== 11 || /^(\d)\1+$/.test(d)) return false;
  const calc = (len) => {
    let sum = 0;
    for (let i = 0; i < len; i++) sum += Number(d[i]) * (len + 1 - i);
    const r = (sum * 10) % 11;
    return r === 10 ? 0 : r;
  };
  return calc(9) === Number(d[9]) && calc(10) === Number(d[10]);
}

function text(value, field, label) {
  const s = typeof value === 'string' ? value.replace(/\s+/g, ' ').trim() : '';
  if (s.length > LIMITS[field]) throw new Error(`${label} deve ter até ${LIMITS[field]} caracteres`);
  return s;
}

export function normalizeSupplier(args) {
  const name = text(args?.name, 'name', 'Nome');
  if (!name) throw new Error('Informe o nome do fornecedor');

  const document = String(args?.document ?? '').replace(/\D/g, '');
  if (document) {
    const ok = document.length === 14 ? isValidCnpj(document) : document.length === 11 ? isValidCpf(document) : false;
    if (!ok) throw new Error('CPF/CNPJ inválido');
  }

  const phone = String(args?.phone ?? '').replace(/\D/g, '');
  if (phone && (phone.length < 10 || phone.length > 11)) throw new Error('Telefone inválido');

  const email = text(args?.email, 'email', 'E-mail').toLowerCase();
  if (email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw new Error('E-mail inválido');

  return {
    name,
    document,
    contact: text(args?.contact, 'contact', 'Contato'),
    phone,
    email,
    notes: text(args?.notes, 'notes', 'Observações'),
  };
}
