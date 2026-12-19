// Dados da loja do GrillFlow: cadastro de identificação e contato (sem dados fiscais).

const LIMITS = {
  name: 100, phone: 20, whatsapp: 20, email: 120, instagram: 60, description: 500, hours: 400,
  street: 120, number: 15, complement: 60, neighborhood: 80, city: 80,
};

function text(value, field, { required = false, label } = {}) {
  const s = typeof value === 'string' ? value.replace(/\s+/g, ' ').trim() : '';
  if (required && !s) throw new Error(`Informe ${label}`);
  if (s.length > LIMITS[field]) throw new Error(`${label ?? field} deve ter até ${LIMITS[field]} caracteres`);
  return s;
}

function digits(value, label, { min, max }) {
  const d = String(value ?? '').replace(/\D/g, '');
  if (!d) return '';
  if (d.length < min || d.length > max) throw new Error(`${label} inválido`);
  return d;
}

/** Valida e normaliza o cadastro recebido do app. Campos opcionais vazios viram "". */
export function normalizeStoreProfile(args) {
  const email = text(args?.email, 'email', { label: 'E-mail' }).toLowerCase();
  if (email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw new Error('E-mail inválido');

  const state = String(args?.state ?? '').trim().toUpperCase();
  if (state && !/^[A-Z]{2}$/.test(state)) throw new Error('UF inválida');

  return {
    name: text(args?.name, 'name', { required: true, label: 'o nome da loja' }),
    description: text(args?.description, 'description', { label: 'Descrição' }),
    phone: digits(args?.phone, 'Telefone', { min: 10, max: 11 }),
    whatsapp: digits(args?.whatsapp, 'WhatsApp', { min: 10, max: 11 }),
    email,
    instagram: text(args?.instagram, 'instagram', { label: 'Instagram' }).replace(/^@/, ''),
    street: text(args?.street, 'street', { label: 'Rua' }),
    number: text(args?.number, 'number', { label: 'Número' }),
    complement: text(args?.complement, 'complement', { label: 'Complemento' }),
    neighborhood: text(args?.neighborhood, 'neighborhood', { label: 'Bairro' }),
    city: text(args?.city, 'city', { label: 'Cidade' }),
    state,
    zip: digits(args?.zip, 'CEP', { min: 8, max: 8 }),
    hours: text(args?.hours, 'hours', { label: 'Horário de funcionamento' }),
  };
}
