// ============================================================
// cerebro_youtube_busca.js — busca de vídeos do YouTube (Data API v3) para Fontes do Segundo Cérebro.
// Lógica pura (sem banco) para ser testável; o roteamento fica em cerebro_conhecimento_routes.js.
// ============================================================

const API = 'https://www.googleapis.com/youtube/v3';
const CACHE_TTL_MS = 10 * 60 * 1000;
const CACHE_MAX = 200;
const cache = new Map();

export const VIDEO_ID_RE = /^[\w-]{11}$/;
export const CHANNEL_ID_RE = /^UC[\w-]{22}$/;

export class YoutubeBuscaError extends Error {
  constructor(message, status = 400) {
    super(message);
    this.status = status;
  }
}

/** "PT1H2M3S" → "1:02:03" */
export function formatarDuracao(iso) {
  const m = String(iso || '').match(/^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$/);
  if (!m) return null;
  const h = Number(m[1] || 0);
  const min = Number(m[2] || 0);
  const s = Number(m[3] || 0);
  const ss = String(s).padStart(2, '0');
  return h > 0 ? `${h}:${String(min).padStart(2, '0')}:${ss}` : `${min}:${ss}`;
}

function decodeEntidades(s) {
  return String(s || '')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'");
}

export function mapearResultado(item, duracoes = {}) {
  const videoId = item?.id?.videoId;
  const sn = item?.snippet || {};
  if (!videoId || !VIDEO_ID_RE.test(videoId)) return null;
  const thumbs = sn.thumbnails || {};
  return {
    videoId,
    titulo: decodeEntidades(sn.title),
    thumbnail: thumbs.high?.url || thumbs.medium?.url || thumbs.default?.url || `https://i.ytimg.com/vi/${videoId}/hqdefault.jpg`,
    canalId: sn.channelId || null,
    canalNome: decodeEntidades(sn.channelTitle),
    publishedAt: sn.publishedAt || null,
    duracao: duracoes[videoId] || null,
  };
}

async function getJson(url, fetchImpl) {
  const res = await fetchImpl(url, { signal: AbortSignal.timeout(8000) });
  if (!res.ok) {
    let motivo = '';
    try {
      motivo = (await res.json())?.error?.message || '';
    } catch {
      /* ignora corpo inválido */
    }
    if (res.status === 403 && /quota/i.test(motivo)) {
      throw new YoutubeBuscaError('Cota diária da busca do YouTube esgotada. Tente amanhã.', 429);
    }
    throw new YoutubeBuscaError(`YouTube retornou HTTP ${res.status}.`, 502);
  }
  return res.json();
}

/**
 * @param {{q?: string, pageToken?: string, channelId?: string}} args (channelId restringe a busca a um canal)
 * @param {{apiKey?: string, fetchImpl?: typeof fetch, now?: () => number}} [deps]
 */
export async function buscarYoutube(args, deps = {}) {
  const apiKey = deps.apiKey ?? process.env.YOUTUBE_API_KEY;
  const fetchImpl = deps.fetchImpl ?? fetch;
  const now = deps.now ?? Date.now;

  const termo = String(args?.q ?? '').trim().slice(0, 120);
  if (termo.length < 2) throw new YoutubeBuscaError('Digite ao menos 2 letras para buscar.');
  if (!apiKey) throw new YoutubeBuscaError('Busca do YouTube não configurada no servidor.', 503);
  const pageToken = args?.pageToken ? String(args.pageToken).slice(0, 64) : '';
  const canalId = args?.channelId ? String(args.channelId).trim() : '';
  if (canalId && !CHANNEL_ID_RE.test(canalId)) throw new YoutubeBuscaError('Canal do YouTube inválido.');

  const chave = `${termo.toLowerCase()}|${pageToken}|${canalId}`;
  const hit = cache.get(chave);
  if (hit && now() - hit.t < CACHE_TTL_MS) return hit.v;

  const p = new URLSearchParams({
    part: 'snippet',
    type: 'video',
    maxResults: '12',
    q: termo,
    key: apiKey,
    safeSearch: 'none',
  });
  if (pageToken) p.set('pageToken', pageToken);
  if (canalId) p.set('channelId', canalId);
  const busca = await getJson(`${API}/search?${p}`, fetchImpl);

  const itens = Array.isArray(busca?.items) ? busca.items : [];
  const idsEncontrados = itens.map((i) => i?.id?.videoId).filter((id) => id && VIDEO_ID_RE.test(id));
  const duracoes = {};
  if (idsEncontrados.length) {
    try {
      const dp = new URLSearchParams({ part: 'contentDetails', id: idsEncontrados.join(','), key: apiKey });
      const det = await getJson(`${API}/videos?${dp}`, fetchImpl);
      for (const v of det?.items || []) duracoes[v.id] = formatarDuracao(v?.contentDetails?.duration);
    } catch {
      /* duração é opcional */
    }
  }

  const out = {
    resultados: itens.map((i) => mapearResultado(i, duracoes)).filter(Boolean),
    nextPageToken: busca?.nextPageToken || null,
  };
  if (cache.size >= CACHE_MAX) cache.delete(cache.keys().next().value);
  cache.set(chave, { t: now(), v: out });
  return out;
}

export function _limparCacheBuscaYoutube() {
  cache.clear();
}
