// Dados fiscais do GrillFlow: apenas cadastro (sem emissão de NF-e/NFC-e).

export const TAX_REGIMES = ['mei', 'simples', 'presumido', 'real'];

const LIMITS = { legalName: 120, tradeName: 100, stateRegistration: 20, municipalRegistration: 20, street: 120, number: 15, complement: 60, neighborhood: 80, city: 80 };

/** Valida CNPJ (14 dígitos, dígitos verificadores, sem sequência repetida). Aceita máscara. */
export function isValidCnpj(value) {
  const d = String(value ?? '').replace(/\D/g, '');
  if (d.length !== 14 || /^(\d)\1+$/.test(d)) return false;
  const calc = (len) => {
    const weights = len === 12 ? [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2] : [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    const sum = weights.reduce((acc, w, i) => acc + Number(d[i]) * w, 0);
    const r = sum % 11;
    return r < 2 ? 0 : 11 - r;
  };
  return calc(12) === Number(d[12]) && calc(13) === Number(d[13]);
}

function text(value, field, label) {
  const s = typeof value === 'string' ? value.replace(/\s+/g, ' ').trim() : '';
  if (s.length > LIMITS[field]) throw new Error(`${label} deve ter até ${LIMITS[field]} caracteres`);
  return s;
}

export function normalizeFiscalProfile(args) {
  const legalName = text(args?.legalName, 'legalName', 'Razão social');
  if (!legalName) throw new Error('Informe a razão social');

  const cnpj = String(args?.cnpj ?? '').replace(/\D/g, '');
  if (!isValidCnpj(cnpj)) throw new Error('CNPJ inválido');

  const taxRegime = String(args?.taxRegime ?? '').trim().toLowerCase();
  if (taxRegime && !TAX_REGIMES.includes(taxRegime)) throw new Error('Regime tributário inválido');

  const state = String(args?.state ?? '').trim().toUpperCase();
  if (state && !/^[A-Z]{2}$/.test(state)) throw new Error('UF inválida');

  const zip = String(args?.zip ?? '').replace(/\D/g, '');
  if (zip && zip.length !== 8) throw new Error('CEP inválido');

  const ie = text(args?.stateRegistration, 'stateRegistration', 'Inscrição estadual').toUpperCase();
  if (ie && ie !== 'ISENTO' && !/^[0-9.\-/]{5,20}$/.test(ie)) throw new Error('Inscrição estadual inválida (use os números ou ISENTO)');

  return {
    legalName,
    tradeName: text(args?.tradeName, 'tradeName', 'Nome fantasia'),
    cnpj,
    stateRegistration: ie,
    municipalRegistration: text(args?.municipalRegistration, 'municipalRegistration', 'Inscrição municipal'),
    taxRegime,
    street: text(args?.street, 'street', 'Rua'),
    number: text(args?.number, 'number', 'Número'),
    complement: text(args?.complement, 'complement', 'Complemento'),
    neighborhood: text(args?.neighborhood, 'neighborhood', 'Bairro'),
    city: text(args?.city, 'city', 'Cidade'),
    state,
    zip,
  };
}
