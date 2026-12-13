// ============================================================
// cerebro_cadernos_helpers.js — validação pura dos traços do Caderno de Notas (sem banco).
// Traço: { c: '#RRGGBB', w: espessura, k: 'caneta'|'marca'|'borracha', p: [x,y,x,y,...] } (x,y normalizados 0–1 pela largura).
// ============================================================

export const FUNDOS_CADERNO = ['liso', 'pautado', 'quadriculado', 'pontilhado'];
export const TIPOS_TRACO = ['caneta', 'marca', 'borracha'];
export const MAX_TRACOS = 5000;
export const MAX_PONTOS_TRACO = 4000; // pares x,y por traço
export const MAX_BYTES_TRACOS = 2 * 1024 * 1024;

const COR = /^#[0-9a-fA-F]{6}$/;
const arred = (n) => Math.round(n * 10000) / 10000;

/** Normaliza um traço; devolve null se for inválido. */
export function normalizarTraco(raw) {
  if (!raw || typeof raw !== 'object') return null;
  const k = TIPOS_TRACO.includes(raw.k) ? raw.k : 'caneta';
  const c = COR.test(String(raw.c)) ? String(raw.c) : '#F5F5F5';
  const w = Math.min(60, Math.max(0.5, Number(raw.w) || 2));
  if (!Array.isArray(raw.p)) return null;
  const nums = raw.p.slice(0, MAX_PONTOS_TRACO * 2).map(Number);
  const pares = nums.length - (nums.length % 2);
  const p = [];
  for (let i = 0; i < pares; i++) {
    const v = nums[i];
    if (!Number.isFinite(v)) return null;
    // y pode passar de 1 (a página é mais alta que larga); só limita a faixa razoável.
    p.push(arred(Math.min(10, Math.max(-1, v))));
  }
  if (p.length < 2) return null;
  return { c, w: arred(w), k, p };
}

/** Normaliza a lista de traços; lança Error se estourar os limites. */
export function normalizarTracos(lista) {
  if (lista == null) return [];
  if (!Array.isArray(lista)) throw new Error('Traços inválidos.');
  if (lista.length > MAX_TRACOS) throw new Error('Página com traços demais. Crie uma nova página.');
  const out = [];
  for (const t of lista) {
    const n = normalizarTraco(t);
    if (n) out.push(n);
  }
  if (Buffer.byteLength(JSON.stringify(out)) > MAX_BYTES_TRACOS) {
    throw new Error('Página grande demais. Crie uma nova página.');
  }
  return out;
}

export const normalizarFundo = (v, padrao = 'pautado') => (FUNDOS_CADERNO.includes(v) ? v : padrao);
