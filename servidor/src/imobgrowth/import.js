// ImobGrowth — importação de planilha (CSV) de leads e imóveis, para quem vem de outro sistema.
// O painel lê o arquivo e manda as linhas como objetos com o cabeçalho normalizado (sem acento, minúsculo).
// Só o gestor importa; nada dispara roleta nem notificação.

import { cleanLeadInput, cleanPropertyInput, imobError } from './core.js';
import { loadEntryStage } from './stages.js';
import { planLimits, requireManager } from './team.js';
import { localPhone } from './whatsapp.js';

export const MAX_ROWS = 500;

const plain = (v) => String(v ?? '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').trim().toLowerCase();
const first = (row, ...keys) => keys.map((k) => String(row?.[k] ?? '').trim()).find(Boolean) ?? '';

const PURPOSE_WORDS = { venda: 'sale', aluguel: 'rent', locacao: 'rent', temporada: 'season' };
const TYPE_WORDS = {
  apartamento: 'apartment', apto: 'apartment', casa: 'house', 'casa em condominio': 'condo_house',
  terreno: 'land', lote: 'land', comercial: 'commercial', sala: 'commercial', loja: 'commercial',
  sitio: 'farm', fazenda: 'farm', chacara: 'farm', studio: 'studio', kitnet: 'studio', outro: 'other',
};
const STATUS_WORDS = { disponivel: 'available', reservado: 'reserved', vendido: 'sold', alugado: 'rented', oculto: 'hidden' };

/** "R$ 1.250,50" → 1250.5; vazio → undefined. */
export function parseNumber(value) {
  let s = String(value ?? '').replace(/[^\d.,-]/g, '');
  if (!s) return undefined;
  if (s.includes(',')) s = s.replace(/\./g, '').replace(',', '.');
  else if (/^-?\d{1,3}(\.\d{3})+$/.test(s)) s = s.replace(/\./g, '');
  return Number(s);
}

/** Palavra da planilha → valor do banco; palavra desconhecida vira erro da linha. */
function word(value, words, label) {
  if (!value) return undefined;
  const found = words[plain(value)];
  if (!found) throw imobError(`${label} não reconhecido: "${value}".`);
  return found;
}

export function mapLeadRow(row) {
  return {
    name: first(row, 'nome', 'name', 'cliente'),
    phone: first(row, 'telefone', 'celular', 'whatsapp', 'phone'),
    email: first(row, 'email', 'e-mail'),
    message: first(row, 'observacoes', 'observacao', 'mensagem', 'interesse'),
  };
}

export function mapPropertyRow(row) {
  const num = (...keys) => parseNumber(first(row, ...keys));
  return {
    title: first(row, 'titulo', 'title'),
    purpose: word(first(row, 'finalidade'), PURPOSE_WORDS, 'Finalidade'),
    propertyType: word(first(row, 'tipo'), TYPE_WORDS, 'Tipo'),
    status: word(first(row, 'situacao', 'status'), STATUS_WORDS, 'Situação'),
    price: num('preco', 'valor'),
    condoFee: num('condominio'),
    iptu: num('iptu'),
    areaM2: num('area', 'area_m2'),
    bedrooms: num('quartos'),
    suites: num('suites'),
    bathrooms: num('banheiros'),
    parkingSpots: num('vagas'),
    neighborhood: first(row, 'bairro') || undefined,
    city: first(row, 'cidade') || undefined,
    state: first(row, 'estado', 'uf') || undefined,
    address: first(row, 'endereco') || undefined,
    zipCode: first(row, 'cep') || undefined,
    description: first(row, 'descricao') || undefined,
    photoUrls: first(row, 'fotos') ? first(row, 'fotos').split(/[\s|]+/) : undefined,
  };
}

function rowsOf(args) {
  if (!Array.isArray(args.rows) || !args.rows.length) throw imobError('A planilha está vazia.');
  if (args.rows.length > MAX_ROWS) throw imobError(`Envie no máximo ${MAX_ROWS} linhas por vez.`);
  return args.rows;
}

/** `line` é o número da linha na planilha (a 1ª é o cabeçalho). */
async function eachRow(rows, offset, insert) {
  const skipped = [];
  let imported = 0;
  for (const [i, row] of rows.entries()) {
    try {
      await insert(row);
      imported += 1;
    } catch (err) {
      if (!err.statusCode) console.error('[ImobGrowth] importação:', err.message);
      skipped.push({ line: offset + i + 2, reason: err.statusCode ? err.message : 'Não foi possível gravar esta linha.' });
    }
  }
  return { imported, skipped };
}

export function createImobImport({ db, getImobTenant, uniquePropertySlug }) {
  async function importLeads(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    const rows = rowsOf(args);
    const status = await loadEntryStage(db, tenant.id);
    const existing = await db.query(
      "SELECT phone, email FROM ig_leads WHERE tenant_id = $1 AND source <> 'whatsapp_click'",
      [tenant.id],
    );
    const keys = (lead) => [
      localPhone(lead.phone).length >= 8 ? localPhone(lead.phone) : null,
      lead.email ? String(lead.email).toLowerCase() : null,
    ].filter(Boolean);
    const seen = new Set(existing.rows.flatMap(keys));

    return eachRow(rows, Number(args.offset) || 0, async (row) => {
      const lead = cleanLeadInput(mapLeadRow(row), 'importado');
      if (!lead.phone && !lead.email) throw imobError('Sem telefone nem e-mail.');
      if (keys(lead).some((k) => seen.has(k))) throw imobError('Contato já cadastrado.');
      await db.query(
        `INSERT INTO ig_leads (tenant_id, name, phone, email, message, source, status, response_tracked)
         VALUES ($1, $2, $3, $4, $5, 'importado', $6, FALSE)`,
        [tenant.id, lead.name, lead.phone, lead.email, lead.message, status],
      );
      keys(lead).forEach((k) => seen.add(k));
    });
  }

  async function importProperties(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    const rows = rowsOf(args);
    const { maxProperties } = await planLimits(db, tenant);
    const existing = await db.query('SELECT title FROM ig_properties WHERE tenant_id = $1', [tenant.id]);
    const titles = new Set(existing.rows.map((r) => plain(r.title)));
    let total = existing.rows.length;

    return eachRow(rows, Number(args.offset) || 0, async (row) => {
      const fields = cleanPropertyInput(mapPropertyRow(row));
      if (!fields.title) throw imobError('Sem título.');
      if (titles.has(plain(fields.title))) throw imobError('Já existe um imóvel com este título.');
      if (!ctx.isAdmin && maxProperties !== null && total >= maxProperties) {
        throw imobError(`Seu plano permite até ${maxProperties} imóveis.`);
      }
      fields.slug = await uniquePropertySlug(tenant.id, fields.title);
      fields.tenant_id = tenant.id;
      fields.imported = true;
      const cols = Object.keys(fields);
      await db.query(
        `INSERT INTO ig_properties (${cols.join(', ')}) VALUES (${cols.map((_, i) => `$${i + 1}`).join(', ')})`,
        cols.map((c) => (c === 'photo_urls' ? JSON.stringify(fields[c]) : fields[c])),
      );
      titles.add(plain(fields.title));
      total += 1;
    });
  }

  return { mutations: { 'imob:importLeads': importLeads, 'imob:importProperties': importProperties } };
}
