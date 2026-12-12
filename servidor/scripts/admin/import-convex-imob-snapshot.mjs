// Importa os imóveis de um snapshot do Convex (tabela `properties`) para um cliente ImobGrowth,
// usando a API pública (mesmos endpoints do app): sobe as fotos em /auth/upload e cria cada
// imóvel com imob:createProperty (tenantSlug = cliente de destino).
//
// Uso (PowerShell, a partir de servidor/):
//   node scripts/admin/import-convex-imob-snapshot.mjs --snapshot <pasta> --tenant assisalmeida            # simulação (padrão)
//   $env:IMOB_IMPORT_TOKEN = '<JWT de admin>'
//   node scripts/admin/import-convex-imob-snapshot.mjs --snapshot <pasta> --tenant assisalmeida --apply    # grava de verdade
//
// Opções: --api https://api.fgaos.com.br  --agency <id do Convex>  (importa só essa agência; padrão: todas)
// Reexecutável: fotos já enviadas ficam em <snapshot>/.imob-import-cache.json e imóveis com o mesmo
// título já existentes no cliente são ignorados.
import { readFile, writeFile } from 'node:fs/promises';
import { existsSync, readdirSync } from 'node:fs';
import path from 'node:path';

const args = process.argv.slice(2);
const opt = (name, fallback) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 && args[i + 1] && !args[i + 1].startsWith('--') ? args[i + 1] : fallback;
};
const snapshot = opt('snapshot');
const tenant = opt('tenant');
const api = (opt('api', 'https://api.fgaos.com.br') || '').replace(/\/$/, '');
const agency = opt('agency');
const apply = args.includes('--apply');
const token = process.env.IMOB_IMPORT_TOKEN || '';

if (!snapshot || !tenant) {
  console.error('Informe --snapshot <pasta> e --tenant <slug>.');
  process.exit(1);
}
if (apply && !token) {
  console.error('Defina IMOB_IMPORT_TOKEN (JWT de admin) para usar --apply.');
  process.exit(1);
}

const TYPE_MAP = { subdivision: 'land' }; // "loteamento" não existe no ImobGrowth
const STATUS_MAP = { available: 'available', sold: 'sold', inactive: 'hidden', reserved: 'reserved', rented: 'rented' };
const VALID_TYPES = new Set(['apartment', 'house', 'condo_house', 'land', 'commercial', 'farm', 'studio', 'other']);

const rows = (await readFile(path.join(snapshot, 'properties', 'documents.jsonl'), 'utf8'))
  .split('\n').filter(Boolean).map((l) => JSON.parse(l))
  .filter((p) => !agency || p.agencyId === agency)
  .sort((a, b) => (a.createdAt || 0) - (b.createdAt || 0));

const storageDir = path.join(snapshot, '_storage');
const storageFiles = readdirSync(storageDir);
const fileFor = (id) => storageFiles.find((f) => f.startsWith(`${id}.`) || f === id);

const cachePath = path.join(snapshot, '.imob-import-cache.json');
const cache = existsSync(cachePath) ? JSON.parse(await readFile(cachePath, 'utf8')) : {};

async function call(kind, route, body) {
  const res = await fetch(`${api}/api/${kind}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}`, 'X-App-Flavor': 'imobgrowth' },
    body: JSON.stringify({ path: route, args: body, format: 'json' }),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok || data.status !== 'success') throw new Error(`${route}: ${data.errorMessage || data.error || res.status}`);
  return data.value;
}

async function uploadPhoto(storageId) {
  if (cache[storageId]) return cache[storageId];
  const file = fileFor(storageId);
  if (!file) throw new Error(`Foto ${storageId} ausente no snapshot.`);
  // Mesmo fluxo do app (auth:generateUploadUrl + POST binário): evita o limite de 60/15 min de /auth/upload.
  const postUrl = String(await call('mutation', 'auth:generateUploadUrl', {}));
  const ext = file.split('.').pop().toLowerCase();
  const type = { png: 'image/png', webp: 'image/webp', gif: 'image/gif' }[ext] || 'image/jpeg';
  const res = await fetch(postUrl, { method: 'POST', headers: { 'Content-Type': type }, body: await readFile(path.join(storageDir, file)) });
  const data = await res.json().catch(() => ({}));
  if (!res.ok || !data.storageId) throw new Error(`upload ${file}: ${data.error || res.status}`);
  const url = `${postUrl.replace(/\/api\/convex_upload\/?$/, '')}/uploads/${data.storageId}`;
  cache[storageId] = url;
  await writeFile(cachePath, JSON.stringify(cache, null, 1));
  return url;
}

function toArgs(p, photoUrls) {
  const type = TYPE_MAP[p.propertyType] || p.propertyType;
  return {
    tenantSlug: tenant,
    title: p.title,
    purpose: p.purpose === 'rent' ? 'rent' : 'sale',
    propertyType: VALID_TYPES.has(type) ? type : 'other',
    status: STATUS_MAP[p.status] || 'available',
    price: p.price ?? 0,
    areaM2: p.areaM2 ?? 0,
    bedrooms: p.bedrooms ?? 0,
    bathrooms: p.bathrooms ?? 0,
    parkingSpots: p.parkingSpots ?? 0,
    neighborhood: (p.neighborhood || '').trim(),
    city: (p.city || '').trim(),
    state: p.state || '',
    address: (p.address || '').trim(),
    description: p.description || '',
    featured: !!p.featured,
    photoUrls,
  };
}

console.log(`${apply ? 'APLICANDO' : 'SIMULAÇÃO'} · ${rows.length} imóveis · destino: ${tenant} @ ${api}`);
const byType = {}; const byStatus = {};
for (const p of rows) {
  const a = toArgs(p, []);
  byType[a.propertyType] = (byType[a.propertyType] || 0) + 1;
  byStatus[a.status] = (byStatus[a.status] || 0) + 1;
}
console.log('Tipos:', byType, 'Status:', byStatus);
console.log('Fotos:', rows.reduce((n, p) => n + p.photos.length, 0), '· excedem 40 por imóvel:', rows.filter((p) => p.photos.length > 40).length);
if (!apply) {
  console.log('Nada foi gravado. Rode com --apply e IMOB_IMPORT_TOKEN para importar.');
  process.exit(0);
}

// Contagem por título: permite importar títulos repetidos do snapshot sem duplicar o que já existe.
const existing = new Map();
for (const x of await call('query', 'imob:listProperties', { tenantSlug: tenant })) {
  const k = String(x.title).trim().toLowerCase();
  existing.set(k, (existing.get(k) || 0) + 1);
}
let ok = 0; let skipped = 0; const failed = [];
for (const [i, p] of rows.entries()) {
  const label = `[${i + 1}/${rows.length}] ${p.title}`;
  const key = String(p.title).trim().toLowerCase();
  if ((existing.get(key) || 0) > 0) { existing.set(key, existing.get(key) - 1); skipped++; console.log(`${label} — já existe, ignorado`); continue; }
  try {
    const photoUrls = [];
    for (const ph of [...p.photos].sort((a, b) => a.order - b.order)) photoUrls.push(await uploadPhoto(ph.storageId));
    await call('mutation', 'imob:createProperty', toArgs(p, photoUrls));
    ok++; console.log(`${label} — ok (${photoUrls.length} fotos)`);
  } catch (e) {
    failed.push(`${p.title}: ${e.message}`); console.error(`${label} — ERRO ${e.message}`);
  }
}
console.log(`\nConcluído: ${ok} criados, ${skipped} ignorados, ${failed.length} com erro.`);
if (failed.length) console.log(failed.join('\n'));
