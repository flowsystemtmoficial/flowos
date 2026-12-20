// ============================================================
// cerebro_conhecimento_routes.js — Segundo Cérebro: Pesquisas 🔎 · Tópicos 🏷️ · Fontes de inspiração ✨
//   Pesquisas: status, tipo, link, consumido, valor do conhecimento (1–5), frases, fonte de inspiração,
//     habilidades (Triforce) e tópicos.
//   Tópicos: o elo de tudo — pelo nome, encontram livros, cursos, pesquisas e insights marcados com eles;
//     guardam pilares da vida e habilidades (Triforce) e tópicos similares (manuais + sugeridos por co-ocorrência).
//   Fontes de inspiração: rede social, categoria, inspiração (1–5), frases, habilidades, livros e pesquisas.
// ============================================================
import { cerebroPool } from '../db_cerebro.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { requireOwner, httpError, fileUrl } from './alinhamento_routes.js';
import { buscarYoutube, VIDEO_ID_RE, YoutubeBuscaError } from './cerebro_youtube_busca.js';

const NOME_FONTE_AVULSA = 'Vídeos avulsos';

const schemaReady = (async () => {
  try {
    await cerebroPool.query(`
      CREATE TABLE IF NOT EXISTS cer_fontes (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(255) NOT NULL,
        rede_social VARCHAR(20),
        link TEXT,
        categoria VARCHAR(80),
        inspiracao SMALLINT,
        frases JSONB NOT NULL DEFAULT '[]'::jsonb,
        skill_ids TEXT[] NOT NULL DEFAULT '{}',
        notas TEXT,
        ultima_revisao TIMESTAMPTZ,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_fontes_owner ON cer_fontes(owner_email);
      ALTER TABLE cer_fontes ADD COLUMN IF NOT EXISTS yt_channel_id VARCHAR(64);
      ALTER TABLE cer_fontes ADD COLUMN IF NOT EXISTS yt_avatar_url TEXT;
      ALTER TABLE cer_fontes ADD COLUMN IF NOT EXISTS yt_sync_at TIMESTAMPTZ;
      CREATE TABLE IF NOT EXISTS cer_youtube_videos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        fonte_id UUID NOT NULL REFERENCES cer_fontes(id) ON DELETE CASCADE,
        video_id VARCHAR(32) NOT NULL,
        titulo TEXT NOT NULL,
        link TEXT NOT NULL,
        thumbnail TEXT,
        published_at TIMESTAMPTZ NOT NULL,
        visto BOOLEAN NOT NULL DEFAULT false,
        visto_at TIMESTAMPTZ,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE UNIQUE INDEX IF NOT EXISTS uq_cer_yt_video ON cer_youtube_videos(fonte_id, video_id);
      CREATE INDEX IF NOT EXISTS idx_cer_yt_owner_visto ON cer_youtube_videos(owner_email, visto, published_at DESC);
      ALTER TABLE cer_youtube_videos ADD COLUMN IF NOT EXISTS notas TEXT;
      ALTER TABLE cer_youtube_videos ADD COLUMN IF NOT EXISTS prints JSONB NOT NULL DEFAULT '[]'::jsonb;
      ALTER TABLE cer_youtube_videos ADD COLUMN IF NOT EXISTS ignorado BOOLEAN NOT NULL DEFAULT false;
      ALTER TABLE cer_youtube_videos ADD COLUMN IF NOT EXISTS manual BOOLEAN NOT NULL DEFAULT false;
      ALTER TABLE cer_youtube_videos ADD COLUMN IF NOT EXISTS aplicada BOOLEAN NOT NULL DEFAULT false;
      ALTER TABLE cer_youtube_videos ADD COLUMN IF NOT EXISTS aplicada_at TIMESTAMPTZ;
      CREATE TABLE IF NOT EXISTS cer_pesquisas (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        status VARCHAR(20) NOT NULL DEFAULT 'a_pesquisar',
        tipo VARCHAR(20),
        link TEXT,
        consumido BOOLEAN NOT NULL DEFAULT FALSE,
        valor SMALLINT,
        frases JSONB NOT NULL DEFAULT '[]'::jsonb,
        fonte_id UUID REFERENCES cer_fontes(id) ON DELETE SET NULL,
        skill_ids TEXT[] NOT NULL DEFAULT '{}',
        topicos TEXT[] NOT NULL DEFAULT '{}',
        notas TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cer_pesquisas_owner ON cer_pesquisas(owner_email, updated_at DESC);
      CREATE TABLE IF NOT EXISTS cer_topicos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(80) NOT NULL,
        descricao TEXT,
        similares TEXT[] NOT NULL DEFAULT '{}',
        pilar_ids TEXT[] NOT NULL DEFAULT '{}',
        skill_ids TEXT[] NOT NULL DEFAULT '{}',
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE UNIQUE INDEX IF NOT EXISTS uq_cer_topicos_nome ON cer_topicos(owner_email, lower(nome));
      ALTER TABLE cer_topicos ADD COLUMN IF NOT EXISTS sintese TEXT;
    `);
  } catch (err) {
    console.error('[Cerebro] Erro ao criar pesquisas/tópicos/fontes:', err.message);
  }
})();

export const STATUS_PESQUISA = ['a_pesquisar', 'pesquisando', 'consumida', 'aplicada', 'arquivada'];
export const TIPOS_PESQUISA = ['artigo', 'estudo', 'video', 'podcast', 'thread', 'site', 'documentario', 'relatorio', 'aula', 'outro'];
export const REDES = ['instagram', 'youtube', 'tiktok', 'x', 'linkedin', 'podcast', 'blog', 'livro', 'pessoa', 'outro'];
const UUID = /^[0-9a-f-]{36}$/i;
const norm = (s) => String(s || '').trim().toLowerCase();

const texto = (v, max = 255) => {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s ? s.slice(0, max) : null;
};
const tags = (v, max = 80) => {
  if (!Array.isArray(v)) return [];
  const vistos = new Set();
  const out = [];
  for (const raw of v) {
    const t = String(raw ?? '').trim().slice(0, max);
    if (!t || vistos.has(t.toLowerCase())) continue;
    vistos.add(t.toLowerCase());
    out.push(t);
  }
  return out;
};
const ids = (v) => tags(v, 64).filter((x) => UUID.test(x));
const nota5 = (v) => (v == null || v === '' ? null : Math.max(1, Math.min(5, Math.round(Number(v)))));
const frases = (v) =>
  (Array.isArray(v) ? v : [])
    .map((f) => String((typeof f === 'string' ? f : f?.texto) ?? '').trim())
    .filter(Boolean)
    .slice(0, 200)
    .map((t) => ({ texto: t.slice(0, 2000) }));
const link = (v) => {
  const l = texto(v, 1000);
  if (l && !/^https?:\/\/\S+$/i.test(l)) throw httpError('Link inválido (use http:// ou https://).');
  return l;
};
const q = (sql, params) => cerebroPool.query(sql, params).then((r) => r.rows);
const qa = (sql, params) =>
  alinhamentoPool
    .query(sql, params)
    .then((r) => r.rows)
    .catch(() => []);

async function dono(req) {
  await schemaReady;
  return requireOwner(req);
}

// Triforce: habilidades e pilares do dono (para conexões e nomes).
async function triforce(owner) {
  const [skills, pilares] = await Promise.all([
    qa(`SELECT id, nome, tipo, status FROM aln_skills WHERE owner_email = $1 ORDER BY (status = 'ativa') DESC, nome`, [owner]),
    qa('SELECT id, titulo, icone, forca FROM aln_pillars WHERE owner_email = $1 ORDER BY ordem, created_at', [owner]),
  ]);
  return {
    habilidades: skills.map((s) => ({ _id: s.id, nome: s.nome, tipo: s.tipo, status: s.status })),
    pilares: pilares.map((p) => ({ _id: p.id, titulo: p.titulo, icone: p.icone, forca: p.forca })),
  };
}
const refs = (lista, idsArr) => (idsArr || []).map((id) => lista.find((x) => x._id === id)).filter(Boolean);

// ── Pesquisas ──
const PESQ_COLS = `id, titulo, status, tipo, link, consumido, valor, frases, fonte_id, skill_ids, topicos, notas, created_at, updated_at`;

function pesquisaOut(r, tf, fontes) {
  const fonte = fontes.find((f) => f.id === r.fonte_id);
  return {
    ...toConvex(r),
    frases: r.frases || [],
    fonte: fonte ? { _id: fonte.id, nome: fonte.nome, redeSocial: fonte.rede_social } : null,
    habilidades: refs(tf.habilidades, r.skill_ids),
    ultimaEdicao: r.updated_at,
  };
}

// ── Fontes ──
const FONTE_COLS = `id, nome, rede_social, link, categoria, inspiracao, frases, skill_ids, notas, ultima_revisao, yt_channel_id, yt_avatar_url, yt_sync_at, created_at, updated_at`;

const decodeXml = (s) =>
  String(s || '')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'");

async function resolveYoutubeChannelInfo(rawUrl) {
  let u = String(rawUrl || '').trim();
  if (!u) return { channelId: null, avatarUrl: null };
  if (u.startsWith('@')) u = `https://www.youtube.com/${u}`;
  else if (!/^https?:\/\//i.test(u)) u = `https://${u}`;
  const direct = u.match(/youtube\.com\/channel\/(UC[\w-]{20,})/i);
  try {
    const res = await fetch(u, {
      headers: {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept-Language': 'pt-BR,pt;q=0.9,en;q=0.8',
      },
      signal: AbortSignal.timeout(8000),
    });
    if (!res.ok) return { channelId: direct ? direct[1] : null, avatarUrl: null };
    const html = await res.text();
    const m =
      direct ||
      html.match(/<meta\s+itemprop="channelId"\s+content="(UC[\w-]{20,})"/i) ||
      html.match(/"channelId"\s*:\s*"(UC[\w-]{20,})"/) ||
      html.match(/"externalId"\s*:\s*"(UC[\w-]{20,})"/) ||
      html.match(/https:\/\/www\.youtube\.com\/channel\/(UC[\w-]{20,})/);
    const av =
      html.match(/<meta\s+property="og:image"\s+content="(https:\/\/yt3\.googleusercontent\.com\/[^"]+)"/i) ||
      html.match(/<link\s+rel="image_src"\s+href="(https:\/\/yt3\.googleusercontent\.com\/[^"]+)"/i) ||
      html.match(/"avatar"\s*:\s*\{"thumbnails"\s*:\s*\[\{"url"\s*:\s*"(https:\/\/yt3\.googleusercontent\.com\/[^"]+)"/i) ||
      html.match(/<meta\s+property="og:image"\s+content="([^"]+)"/i);
    return {
      channelId: m ? m[1] : null,
      avatarUrl: av ? decodeXml(av[1]) : null,
    };
  } catch {
    return { channelId: direct ? direct[1] : null, avatarUrl: null };
  }
}

function parseYoutubeRss(xml) {
  const entries = [];
  const matches = String(xml || '').matchAll(/<entry>([\s\S]*?)<\/entry>/g);
  for (const m of matches) {
    const block = m[1];
    const entryLink = block.match(/<link[^>]+href="([^"]+)"/i)?.[1] || '';
    if (entryLink.includes('/shorts/')) continue;
    const videoId = block.match(/<yt:videoId>([^<]+)<\/yt:videoId>/)?.[1]?.trim();
    const titulo = decodeXml(block.match(/<title>([\s\S]*?)<\/title>/)?.[1]?.trim());
    const publishedAt = block.match(/<published>([^<]+)<\/published>/)?.[1]?.trim();
    const thumb = block.match(/<media:thumbnail[^>]+url="([^"]+)"/)?.[1];
    if (!videoId || !titulo || !publishedAt) continue;
    entries.push({
      videoId,
      titulo,
      link: `https://www.youtube.com/watch?v=${videoId}`,
      thumbnail: thumb || `https://i.ytimg.com/vi/${videoId}/hqdefault.jpg`,
      publishedAt,
    });
    if (entries.length >= 15) break;
  }
  return entries;
}

async function syncYoutubeFonte(owner, fonte, { force = false } = {}) {
  if (!fonte || fonte.rede_social !== 'youtube' || !fonte.link) {
    return { ok: false, motivo: 'Fonte não é um canal do YouTube com link.' };
  }
  const lastSync = fonte.yt_sync_at ? new Date(fonte.yt_sync_at).getTime() : 0;
  if (!force && lastSync && Date.now() - lastSync < 10 * 60 * 1000) {
    return { ok: true, cached: true, channelId: fonte.yt_channel_id };
  }
  let channelId = fonte.yt_channel_id;
  let avatarUrl = fonte.yt_avatar_url;
  if (!channelId || !avatarUrl) {
    const info = await resolveYoutubeChannelInfo(fonte.link);
    channelId = channelId || info.channelId;
    avatarUrl = avatarUrl || info.avatarUrl;
  }
  if (!channelId) {
    await q('UPDATE cer_fontes SET yt_sync_at = NOW() WHERE id = $1 AND owner_email = $2', [fonte.id, owner]);
    return { ok: false, motivo: 'Não foi possível identificar o canal do YouTube neste link.' };
  }
  try {
    let usedLongFormPlaylist = false;
    let res = null;
    if (channelId.startsWith('UC')) {
      const longFormId = `UULF${channelId.slice(2)}`;
      const plRes = await fetch(`https://www.youtube.com/feeds/videos.xml?playlist_id=${encodeURIComponent(longFormId)}`, {
        signal: AbortSignal.timeout(8000),
      }).catch(() => null);
      if (plRes?.ok) {
        res = plRes;
        usedLongFormPlaylist = true;
      }
    }
    if (!res) {
      res = await fetch(`https://www.youtube.com/feeds/videos.xml?channel_id=${encodeURIComponent(channelId)}`, {
        signal: AbortSignal.timeout(8000),
      });
    }
    if (!res.ok) return { ok: false, motivo: `Feed do YouTube retornou HTTP ${res.status}.` };
    const xml = await res.text();
    const videos = parseYoutubeRss(xml);
    if (usedLongFormPlaylist && videos.length) {
      const validIds = videos.map((v) => v.videoId);
      await q(
        `DELETE FROM cer_youtube_videos
          WHERE fonte_id = $1 AND owner_email = $2 AND video_id <> ALL($3::text[])
            AND visto = false AND manual = false AND COALESCE(notas, '') = ''`,
        [fonte.id, owner, validIds]
      );
    }
    const existing = await q('SELECT 1 FROM cer_youtube_videos WHERE fonte_id = $1 LIMIT 1', [fonte.id]);
    const isFirstSync = existing.length === 0;
    for (let i = 0; i < videos.length; i++) {
      const v = videos[i];
      const vistoInicial = isFirstSync && i > 0;
      await q(
        `INSERT INTO cer_youtube_videos (owner_email, fonte_id, video_id, titulo, link, thumbnail, published_at, visto, visto_at)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, CASE WHEN $8 THEN NOW() ELSE NULL END)
         ON CONFLICT (fonte_id, video_id) DO UPDATE SET titulo = EXCLUDED.titulo, thumbnail = EXCLUDED.thumbnail`,
        [owner, fonte.id, v.videoId, v.titulo, v.link, v.thumbnail, v.publishedAt, vistoInicial]
      );
    }
    await q(
      'UPDATE cer_fontes SET yt_channel_id = $1, yt_avatar_url = COALESCE($2, yt_avatar_url), yt_sync_at = NOW() WHERE id = $3 AND owner_email = $4',
      [channelId, avatarUrl, fonte.id, owner]
    );
    return { ok: true, channelId, total: videos.length };
  } catch (err) {
    return { ok: false, motivo: err.message || 'Falha ao buscar feed do YouTube.' };
  }
}

async function registrarPesquisaDeVideoVisto(owner, videoRow) {
  if (!videoRow || !videoRow.link) return;
  const existente = (
    await q('SELECT id, status FROM cer_pesquisas WHERE owner_email = $1 AND link = $2 LIMIT 1', [owner, videoRow.link])
  )[0];
  if (existente) {
    const novoStatus = ['a_pesquisando', 'a_pesquisar', 'pesquisando'].includes(existente.status) ? 'consumida' : existente.status;
    await q(
      `UPDATE cer_pesquisas SET status = $1, consumido = true, fonte_id = COALESCE(fonte_id, $2),
         notas = COALESCE(NULLIF($3, ''), notas), updated_at = NOW()
       WHERE id = $4 AND owner_email = $5`,
      [novoStatus, videoRow.fonte_id, videoRow.notas || '', existente.id, owner]
    );
  } else {
    await q(
      `INSERT INTO cer_pesquisas (titulo, status, tipo, link, consumido, fonte_id, notas, owner_email)
       VALUES ($1, 'consumida', 'video', $2, true, $3, $4, $5)`,
      [String(videoRow.titulo || 'Vídeo do YouTube').slice(0, 255), videoRow.link, videoRow.fonte_id, videoRow.notas || null, owner]
    );
  }
}

export async function novosVideosYoutubePendentes(owner) {
  try {
    await schemaReady;
    const desatualizadas = await qa(
      `SELECT id, rede_social, link, yt_channel_id, yt_sync_at
         FROM cer_fontes
        WHERE owner_email = $1 AND rede_social = 'youtube' AND COALESCE(link, '') <> ''
          AND (yt_sync_at IS NULL OR yt_sync_at < NOW() - INTERVAL '30 minutes')
        LIMIT 5`,
      [owner]
    );
    if (desatualizadas.length) {
      await Promise.race([
        Promise.allSettled(desatualizadas.map((f) => syncYoutubeFonte(owner, f))),
        new Promise((r) => setTimeout(r, 3000)),
      ]);
    }
    const rows = await qa(
      `SELECT v.video_id, v.titulo, f.id AS fonte_id, f.nome AS fonte_nome
         FROM cer_youtube_videos v
         JOIN cer_fontes f ON f.id = v.fonte_id
        WHERE v.owner_email = $1 AND v.visto = false
        ORDER BY v.published_at DESC
        LIMIT 10`,
      [owner]
    );
    return rows.map((r) => ({
      chave: `yt:${r.fonte_id}:${r.video_id}`,
      tipo: 'youtube',
      emoji: '▶️',
      titulo: `Novo vídeo de ${r.fonte_nome}`,
      texto: r.titulo,
      rota: `/cerebro/fontes/${r.fonte_id}`,
    }));
  } catch {
    return [];
  }
}

const ytVideoOut = (req, r) => ({
  ...toConvex(r),
  prints: (Array.isArray(r.prints) ? r.prints : [])
    .map((id) => ({ storageId: String(id), url: fileUrl(req, String(id)) }))
    .filter((p) => p.url),
});

async function fontesComConexoes(owner, rows, tf) {
  if (!rows.length) return [];
  const [livros, pesquisas, ytNovos] = await Promise.all([
    q('SELECT id, titulo, autor, fonte_inspiracao, status FROM cer_livros WHERE owner_email = $1 AND fonte_inspiracao IS NOT NULL', [owner]),
    q('SELECT id, titulo, status, fonte_id FROM cer_pesquisas WHERE owner_email = $1 AND fonte_id IS NOT NULL', [owner]),
    qa('SELECT fonte_id, COUNT(*)::int AS novos FROM cer_youtube_videos WHERE owner_email = $1 AND visto = false AND ignorado = false GROUP BY fonte_id', [owner]),
  ]);
  const ytMap = Object.fromEntries(ytNovos.map((y) => [y.fonte_id, y.novos]));
  return rows.map((f) => {
    const diasRevisao = f.ultima_revisao ? Math.floor((Date.now() - new Date(f.ultima_revisao).getTime()) / 86400000) : null;
    return {
      ...toConvex(f),
      frases: f.frases || [],
      habilidades: refs(tf.habilidades, f.skill_ids),
      // Livros conectados pelo campo "fonte de inspiração" do livro (mesmo nome).
      livros: livros.filter((l) => norm(l.fonte_inspiracao) === norm(f.nome)).map((l) => ({ _id: l.id, titulo: l.titulo, autor: l.autor, status: l.status })),
      pesquisas: pesquisas.filter((p) => p.fonte_id === f.id).map((p) => ({ _id: p.id, titulo: p.titulo, status: p.status })),
      novosVideosYoutube: ytMap[f.id] || 0,
      diasDesdeRevisao: diasRevisao,
      statusRevisao: diasRevisao == null ? '⚪ Nunca revisada' : diasRevisao <= 30 ? '🟢 Revisada' : diasRevisao <= 90 ? '🟡 Revisar em breve' : '🔴 Revisar',
    };
  });
}

// ── Tópicos ──
// Uso de cada nome de tópico em livros, cursos, pesquisas e insights (notas com a tag).
async function usoDosTopicos(owner) {
  const [livros, cursos, pesquisas, notas] = await Promise.all([
    q('SELECT id, titulo, autor, status, topicos FROM cer_livros WHERE owner_email = $1', [owner]),
    q('SELECT id, titulo, criador, status, topicos FROM cer_cursos WHERE owner_email = $1', [owner]).catch(() => []),
    q('SELECT id, titulo, status, topicos FROM cer_pesquisas WHERE owner_email = $1', [owner]),
    q(
      `SELECT id, titulo, texto, tags, updated_at FROM cer_notas WHERE owner_email = $1 AND array_length(tags, 1) > 0
        ORDER BY updated_at DESC LIMIT 1000`,
      [owner]
    ),
  ]);
  return { livros, cursos, pesquisas, notas };
}

function conexoesDoNome(nome, uso) {
  const n = norm(nome);
  const tem = (arr) => (arr || []).some((t) => norm(t) === n);
  return {
    livros: uso.livros.filter((l) => tem(l.topicos)).map((l) => ({ _id: l.id, titulo: l.titulo, autor: l.autor, status: l.status })),
    cursos: uso.cursos.filter((c) => tem(c.topicos)).map((c) => ({ _id: c.id, titulo: c.titulo, criador: c.criador, status: c.status })),
    pesquisas: uso.pesquisas.filter((p) => tem(p.topicos)).map((p) => ({ _id: p.id, titulo: p.titulo, status: p.status })),
    insights: uso.notas
      .filter((x) => tem(x.tags))
      .slice(0, 30)
      .map((x) => ({ _id: x.id, titulo: x.titulo, texto: String(x.texto || '').slice(0, 280), insight: (x.tags || []).includes('insight') })),
  };
}

// Similares sugeridos: tópicos que aparecem juntos nos mesmos itens.
function sugeridos(nome, uso) {
  const n = norm(nome);
  const cont = new Map();
  for (const item of [...uso.livros, ...uso.cursos, ...uso.pesquisas]) {
    const ts = item.topicos || [];
    if (!ts.some((t) => norm(t) === n)) continue;
    for (const t of ts) if (norm(t) !== n) cont.set(t, (cont.get(t) || 0) + 1);
  }
  return [...cont.entries()].sort((a, b) => b[1] - a[1]).slice(0, 8).map(([t, vezes]) => ({ nome: t, vezes }));
}

const TOPICO_COLS = 'id, nome, descricao, sintese, similares, pilar_ids, skill_ids, created_at, updated_at';

function topicoOut(t, uso, tf, todos) {
  const c = conexoesDoNome(t.nome, uso);
  return {
    ...toConvex(t),
    similaresRefs: (t.similares || []).map((id) => todos.find((x) => x.id === id)).filter(Boolean).map((x) => ({ _id: x.id, nome: x.nome })),
    sugeridos: sugeridos(t.nome, uso).filter((s) => !(t.similares || []).some((id) => norm(todos.find((x) => x.id === id)?.nome) === norm(s.nome))),
    pilares: refs(tf.pilares, t.pilar_ids),
    habilidades: refs(tf.habilidades, t.skill_ids),
    ...c,
    total: c.livros.length + c.cursos.length + c.pesquisas.length + c.insights.length,
    ultimaEdicao: t.updated_at,
  };
}

export const cerebroConhecimentoQueries = {
  'cerebro:listPesquisas': async (req) => {
    const owner = await dono(req);
    const [rows, tf, fontes] = await Promise.all([
      q(`SELECT ${PESQ_COLS} FROM cer_pesquisas WHERE owner_email = $1 ORDER BY updated_at DESC`, [owner]),
      triforce(owner),
      q('SELECT id, nome, rede_social FROM cer_fontes WHERE owner_email = $1 ORDER BY nome', [owner]),
    ]);
    const pesquisas = rows.map((r) => pesquisaOut(r, tf, fontes));
    return {
      pesquisas,
      resumo: {
        total: pesquisas.length,
        consumidas: pesquisas.filter((p) => p.consumido).length,
        aPesquisar: pesquisas.filter((p) => !p.consumido && p.status !== 'arquivada').length,
        valorMedio: (() => {
          const v = pesquisas.map((p) => p.valor).filter((x) => x != null);
          return v.length ? Math.round((v.reduce((a, b) => a + b, 0) / v.length) * 10) / 10 : null;
        })(),
      },
      opcoes: {
        habilidades: tf.habilidades,
        fontes: fontes.map((f) => ({ _id: f.id, nome: f.nome, redeSocial: f.rede_social })),
        topicos: [...new Set(rows.flatMap((r) => r.topicos || []))].sort((a, b) => a.localeCompare(b, 'pt-BR')),
      },
    };
  },

  // Todos os tópicos: cadastrados (com conexões) + nomes em uso ainda sem cadastro.
  'cerebro:listTopicos': async (req) => {
    const owner = await dono(req);
    const [rows, uso, tf] = await Promise.all([
      q(`SELECT ${TOPICO_COLS} FROM cer_topicos WHERE owner_email = $1 ORDER BY lower(nome)`, [owner]),
      usoDosTopicos(owner),
      triforce(owner),
    ]);
    const topicos = rows.map((t) => topicoOut(t, uso, tf, rows));
    const cadastrados = new Set(rows.map((t) => norm(t.nome)));
    const contagem = new Map();
    for (const item of [...uso.livros, ...uso.cursos, ...uso.pesquisas]) {
      for (const t of item.topicos || []) {
        if (cadastrados.has(norm(t))) continue;
        const k = norm(t);
        const atual = contagem.get(k) || { nome: t, vezes: 0 };
        atual.vezes += 1;
        contagem.set(k, atual);
      }
    }
    return {
      topicos: topicos.sort((a, b) => b.total - a.total || a.nome.localeCompare(b.nome, 'pt-BR')),
      soltos: [...contagem.values()].sort((a, b) => b.vezes - a.vezes),
      opcoes: tf,
    };
  },

  // { id } ou { nome } — com nome sem cadastro, devolve as conexões e cadastrado = false.
  'cerebro:getTopico': async (req, args) => {
    const owner = await dono(req);
    const [rows, uso, tf] = await Promise.all([
      q(`SELECT ${TOPICO_COLS} FROM cer_topicos WHERE owner_email = $1`, [owner]),
      usoDosTopicos(owner),
      triforce(owner),
    ]);
    let t = args?.id ? rows.find((x) => x.id === args.id) : rows.find((x) => norm(x.nome) === norm(args?.nome));
    if (!t && args?.id) throw httpError('Tópico não encontrado.', 404);
    const cadastrado = !!t;
    if (!t) t = { id: null, nome: String(args?.nome || '').trim(), descricao: null, sintese: null, similares: [], pilar_ids: [], skill_ids: [], updated_at: null };
    return { topico: { ...topicoOut(t, uso, tf, rows), cadastrado }, opcoes: { ...tf, topicos: rows.map((x) => ({ _id: x.id, nome: x.nome })) } };
  },

  'cerebro:listFontes': async (req) => {
    const owner = await dono(req);
    let [rows, tf] = await Promise.all([
      q(`SELECT ${FONTE_COLS} FROM cer_fontes WHERE owner_email = $1 ORDER BY inspiracao DESC NULLS LAST, nome`, [owner]),
      triforce(owner),
    ]);
    const pendentesSync = rows.filter(
      (f) =>
        f.rede_social === 'youtube' &&
        String(f.link || '').trim() &&
        (!f.yt_sync_at || Date.now() - new Date(f.yt_sync_at).getTime() >= 10 * 60 * 1000)
    );
    if (pendentesSync.length) {
      await Promise.race([
        Promise.allSettled(pendentesSync.slice(0, 5).map((f) => syncYoutubeFonte(owner, f))),
        new Promise((r) => setTimeout(r, 2500)),
      ]);
      rows = await q(`SELECT ${FONTE_COLS} FROM cer_fontes WHERE owner_email = $1 ORDER BY inspiracao DESC NULLS LAST, nome`, [owner]);
    }
    const fontes = await fontesComConexoes(owner, rows, tf);
    return {
      fontes,
      categorias: [...new Set(rows.map((r) => r.categoria).filter(Boolean))].sort((a, b) => a.localeCompare(b, 'pt-BR')),
      opcoes: { habilidades: tf.habilidades },
    };
  },

  'cerebro:videosFonte': async (req, args) => {
    const owner = await dono(req);
    const fonteId = args?.fonteId;
    if (!fonteId) return { videos: [], channelId: null, syncAt: null };
    const f = (await q(`SELECT ${FONTE_COLS} FROM cer_fontes WHERE id = $1 AND owner_email = $2`, [fonteId, owner]))[0];
    if (!f) throw httpError('Fonte não encontrada.', 404);
    if (f.rede_social === 'youtube' && f.link) {
      await syncYoutubeFonte(owner, f);
    }
    const videos = await qa(
      `SELECT id, fonte_id, video_id, titulo, link, thumbnail, published_at, visto, visto_at, ignorado, notas, prints
         FROM cer_youtube_videos
        WHERE fonte_id = $1 AND owner_email = $2
        ORDER BY published_at DESC
        LIMIT 60`,
      [fonteId, owner]
    );
    const atual = (await q('SELECT yt_channel_id, yt_sync_at FROM cer_fontes WHERE id = $1 AND owner_email = $2', [fonteId, owner]))[0];
    return {
      videos: videos.map((v) => ytVideoOut(req, v)),
      channelId: atual?.yt_channel_id || null,
      syncAt: atual?.yt_sync_at || null,
    };
  },

  // { q, pageToken? } → busca qualquer vídeo do YouTube (Data API v3).
  'cerebro:buscarYoutube': async (req, args) => {
    await dono(req);
    try {
      return await buscarYoutube(args);
    } catch (e) {
      if (e instanceof YoutubeBuscaError) throw httpError(e.message, e.status);
      throw e;
    }
  },

  'cerebro:listTodasAnotacoesFontes': async (req) => {
    const owner = await dono(req);
    const rows = await qa(
      `SELECT v.id, v.fonte_id, f.nome AS fonte_nome, f.yt_avatar_url AS fonte_foto,
              v.video_id, v.titulo, v.link, v.thumbnail, v.published_at,
              v.visto, v.ignorado, v.notas, v.prints, v.aplicada, v.aplicada_at
         FROM cer_youtube_videos v
         JOIN cer_fontes f ON f.id = v.fonte_id
        WHERE v.owner_email = $1
          AND (
            COALESCE(TRIM(v.notas), '') <> ''
            OR jsonb_array_length(COALESCE(v.prints, '[]'::jsonb)) > 0
          )
        ORDER BY v.published_at DESC`,
      [owner]
    );
    return {
      anotacoes: rows.map((v) => ({
        ...ytVideoOut(req, v),
        fonteNome: v.fonte_nome || '',
        fonteFoto: v.fonte_foto || null,
      })),
    };
  },
};

export const cerebroConhecimentoMutations = {
  // { id?, titulo, status?, tipo?, link?, consumido?, valor?, frases?, fonteId?, habilidades?, topicos?, notas? }
  'cerebro:salvarPesquisa': async (req, args) => {
    const owner = await dono(req);
    const cur = args?.id ? (await q(`SELECT ${PESQ_COLS} FROM cer_pesquisas WHERE id = $1 AND owner_email = $2`, [args.id, owner]))[0] : null;
    if (args?.id && !cur) throw httpError('Pesquisa não encontrada.', 404);
    const pick = (k, col) => (args[k] !== undefined ? args[k] : cur?.[col]);
    const titulo = texto(pick('titulo', 'titulo'));
    if (!titulo) throw httpError('Dê um nome à pesquisa.');
    let status = pick('status', 'status') || 'a_pesquisar';
    if (!STATUS_PESQUISA.includes(status)) throw httpError('Status inválido.');
    const tipo = pick('tipo', 'tipo') || null;
    if (tipo && !TIPOS_PESQUISA.includes(tipo)) throw httpError('Tipo inválido.');
    let consumido = !!pick('consumido', 'consumido');
    // Consumido ↔ status: marcar consumido avança o status; status consumida/aplicada marca consumido.
    if (args.consumido === true && ['a_pesquisar', 'pesquisando'].includes(status)) status = 'consumida';
    if (args.status !== undefined) consumido = ['consumida', 'aplicada'].includes(status) || (args.consumido ?? false);
    let fonteId = pick('fonteId', 'fonte_id') || null;
    if (fonteId) {
      const f = await q('SELECT id FROM cer_fontes WHERE id = $1 AND owner_email = $2', [fonteId, owner]);
      if (!f[0]) fonteId = null;
    }
    const vals = [
      titulo,
      status,
      tipo,
      link(pick('link', 'link')),
      consumido,
      nota5(pick('valor', 'valor')),
      JSON.stringify(args.frases !== undefined ? frases(args.frases) : cur?.frases || []),
      fonteId,
      args.habilidades !== undefined ? ids(args.habilidades) : cur?.skill_ids || [],
      args.topicos !== undefined ? tags(args.topicos) : cur?.topicos || [],
      texto(pick('notas', 'notas'), 20000),
    ];
    const r = cur
      ? await q(
          `UPDATE cer_pesquisas SET titulo = $1, status = $2, tipo = $3, link = $4, consumido = $5, valor = $6, frases = $7::jsonb,
             fonte_id = $8, skill_ids = $9, topicos = $10, notas = $11, updated_at = NOW()
           WHERE id = $12 AND owner_email = $13 RETURNING id`,
          [...vals, cur.id, owner]
        )
      : await q(
          `INSERT INTO cer_pesquisas (titulo, status, tipo, link, consumido, valor, frases, fonte_id, skill_ids, topicos, notas, owner_email)
           VALUES ($1,$2,$3,$4,$5,$6,$7::jsonb,$8,$9,$10,$11,$12) RETURNING id`,
          [...vals, owner]
        );
    return { id: r[0].id };
  },

  'cerebro:excluirPesquisa': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM cer_pesquisas WHERE id = $1 AND owner_email = $2', [args?.id, owner]);
    return { success: true };
  },

  // { id?, nome, descricao?, similares?: [topicoId], pilares?: [pillarId], habilidades?: [skillId] }
  'cerebro:salvarTopico': async (req, args) => {
    const owner = await dono(req);
    const cur = args?.id ? (await q(`SELECT ${TOPICO_COLS} FROM cer_topicos WHERE id = $1 AND owner_email = $2`, [args.id, owner]))[0] : null;
    if (args?.id && !cur) throw httpError('Tópico não encontrado.', 404);
    const nome = texto(args.nome !== undefined ? args.nome : cur?.nome, 80);
    if (!nome) throw httpError('Dê um nome ao tópico.');
    const dup = await q('SELECT id FROM cer_topicos WHERE owner_email = $1 AND lower(nome) = lower($2) AND id IS DISTINCT FROM $3', [
      owner,
      nome,
      cur?.id || null,
    ]);
    if (dup[0]) throw httpError('Já existe um tópico com esse nome.');
    const vals = [
      nome,
      texto(args.descricao !== undefined ? args.descricao : cur?.descricao, 5000),
      texto(args.sintese !== undefined ? args.sintese : cur?.sintese, 20000),
      (args.similares !== undefined ? ids(args.similares) : cur?.similares || []).filter((x) => x !== cur?.id),
      args.pilares !== undefined ? ids(args.pilares) : cur?.pilar_ids || [],
      args.habilidades !== undefined ? ids(args.habilidades) : cur?.skill_ids || [],
    ];
    // Renomear o tópico atualiza o nome nos livros, cursos e pesquisas (a conexão é pelo nome).
    if (cur && norm(cur.nome) !== norm(nome)) {
      for (const tabela of ['cer_livros', 'cer_cursos', 'cer_pesquisas']) {
        await q(
          `UPDATE ${tabela} SET topicos = array_replace(topicos, $1, $2) WHERE owner_email = $3 AND $1 = ANY(topicos)`,
          [cur.nome, nome, owner]
        ).catch(() => null);
      }
    }
    const r = cur
      ? await q(
          `UPDATE cer_topicos SET nome = $1, descricao = $2, sintese = $3, similares = $4, pilar_ids = $5, skill_ids = $6, updated_at = NOW()
           WHERE id = $7 AND owner_email = $8 RETURNING id`,
          [...vals, cur.id, owner]
        )
      : await q(
          `INSERT INTO cer_topicos (nome, descricao, sintese, similares, pilar_ids, skill_ids, owner_email) VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING id`,
          [...vals, owner]
        );
    return { id: r[0].id };
  },

  'cerebro:excluirTopico': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM cer_topicos WHERE id = $1 AND owner_email = $2', [args?.id, owner]);
    return { success: true };
  },

  // { id?, nome, redeSocial?, link?, categoria?, inspiracao?, frases?, habilidades?, notas? }
  'cerebro:salvarFonte': async (req, args) => {
    const owner = await dono(req);
    const cur = args?.id ? (await q(`SELECT ${FONTE_COLS} FROM cer_fontes WHERE id = $1 AND owner_email = $2`, [args.id, owner]))[0] : null;
    if (args?.id && !cur) throw httpError('Fonte não encontrada.', 404);
    const pick = (k, col) => (args[k] !== undefined ? args[k] : cur?.[col]);
    const nome = texto(pick('nome', 'nome'));
    if (!nome) throw httpError('Dê um nome à fonte de inspiração.');
    const rede = pick('redeSocial', 'rede_social') || null;
    if (rede && !REDES.includes(rede)) throw httpError('Rede social inválida.');
    const vals = [
      nome,
      rede,
      link(pick('link', 'link')),
      texto(pick('categoria', 'categoria'), 80),
      nota5(pick('inspiracao', 'inspiracao')),
      JSON.stringify(args.frases !== undefined ? frases(args.frases) : cur?.frases || []),
      args.habilidades !== undefined ? ids(args.habilidades) : cur?.skill_ids || [],
      texto(pick('notas', 'notas'), 20000),
    ];
    const r = cur
      ? await q(
          `UPDATE cer_fontes SET nome = $1, rede_social = $2, link = $3, categoria = $4, inspiracao = $5, frases = $6::jsonb,
             skill_ids = $7, notas = $8, updated_at = NOW() WHERE id = $9 AND owner_email = $10 RETURNING id`,
          [...vals, cur.id, owner]
        )
      : await q(
          `INSERT INTO cer_fontes (nome, rede_social, link, categoria, inspiracao, frases, skill_ids, notas, ultima_revisao, owner_email)
           VALUES ($1,$2,$3,$4,$5,$6::jsonb,$7,$8,NOW(),$9) RETURNING id`,
          [...vals, owner]
        );
    const fonteId = r[0].id;
    const fonteAtual = (await q(`SELECT ${FONTE_COLS} FROM cer_fontes WHERE id = $1 AND owner_email = $2`, [fonteId, owner]))[0];
    if (fonteAtual?.rede_social === 'youtube' && fonteAtual?.link) {
      await Promise.race([syncYoutubeFonte(owner, fonteAtual, { force: true }), new Promise((res) => setTimeout(res, 3500))]).catch(() => {});
    }
    return { id: fonteId };
  },

  // { videoId, titulo, thumbnail?, publishedAt?, fonteId? } → guarda o vídeo na fonte indicada (do YouTube)
  // ou, sem fonteId, na fonte "Vídeos avulsos". Vídeos salvos à mão (manual = true) não são removidos pelo sync.
  'cerebro:salvarVideoAvulso': async (req, args) => {
    const owner = await dono(req);
    const videoId = String(args?.videoId || '').trim();
    if (!VIDEO_ID_RE.test(videoId)) throw httpError('Vídeo do YouTube inválido.');
    const titulo = texto(args?.titulo, 500) || 'Vídeo do YouTube';
    const thumbnail = texto(args?.thumbnail, 1000) || `https://i.ytimg.com/vi/${videoId}/hqdefault.jpg`;
    const pub = args?.publishedAt ? new Date(args.publishedAt) : new Date();
    const publishedAt = Number.isNaN(pub.getTime()) ? new Date() : pub;

    let fonte;
    if (args?.fonteId) {
      fonte = (
        await q(`SELECT id FROM cer_fontes WHERE id = $1 AND owner_email = $2 AND rede_social = 'youtube'`, [
          UUID.test(String(args.fonteId)) ? args.fonteId : null,
          owner,
        ])
      )[0];
      if (!fonte) throw httpError('Fonte do YouTube não encontrada.', 404);
    } else {
      fonte = (
        await q(
          `SELECT id FROM cer_fontes WHERE owner_email = $1 AND nome = $2 AND rede_social = 'youtube' AND COALESCE(link, '') = '' LIMIT 1`,
          [owner, NOME_FONTE_AVULSA]
        )
      )[0];
    }
    if (!fonte) {
      fonte = (
        await q(
          `INSERT INTO cer_fontes (nome, rede_social, categoria, owner_email)
           VALUES ($1, 'youtube', 'Avulsos', $2) RETURNING id`,
          [NOME_FONTE_AVULSA, owner]
        )
      )[0];
    }
    const r = await q(
      `INSERT INTO cer_youtube_videos (owner_email, fonte_id, video_id, titulo, link, thumbnail, published_at, visto, manual)
       VALUES ($1, $2, $3, $4, $5, $6, $7, false, true)
       ON CONFLICT (fonte_id, video_id) DO UPDATE SET titulo = EXCLUDED.titulo, thumbnail = EXCLUDED.thumbnail
       RETURNING id`,
      [owner, fonte.id, videoId, titulo, `https://www.youtube.com/watch?v=${videoId}`, thumbnail, publishedAt]
    );
    return { fonteId: fonte.id, id: r[0].id, videoId };
  },

  'cerebro:sincronizarYoutubeFonte': async (req, args) => {
    const owner = await dono(req);
    const fonteId = args?.fonteId;
    const f = (await q(`SELECT ${FONTE_COLS} FROM cer_fontes WHERE id = $1 AND owner_email = $2`, [fonteId, owner]))[0];
    if (!f) throw httpError('Fonte não encontrada.', 404);
    const res = await syncYoutubeFonte(
      owner,
      { ...f, yt_channel_id: args?.resetChannel ? null : f.yt_channel_id, yt_avatar_url: args?.resetChannel ? null : f.yt_avatar_url },
      { force: true }
    );
    const videos = await qa(
      `SELECT id, fonte_id, video_id, titulo, link, thumbnail, published_at, visto, visto_at, ignorado, notas, prints
         FROM cer_youtube_videos
        WHERE fonte_id = $1 AND owner_email = $2
        ORDER BY published_at DESC
        LIMIT 60`,
      [fonteId, owner]
    );
    return { ...res, videos: videos.map((v) => ytVideoOut(req, v)) };
  },

  'cerebro:marcarVideoVisto': async (req, args) => {
    const owner = await dono(req);
    if (args?.ignorado !== undefined) {
      const ignorado = args.ignorado === true;
      await q(
        `UPDATE cer_youtube_videos SET ignorado = $1
          WHERE id = $2 AND owner_email = $3`,
        [ignorado, args?.id, owner]
      );
      return { success: true };
    }
    if (args?.fonteId && args?.todos) {
      const marcados = await q(
        `UPDATE cer_youtube_videos SET visto = true, visto_at = NOW()
          WHERE fonte_id = $1 AND owner_email = $2 AND visto = false AND ignorado = false
          RETURNING id, fonte_id, titulo, link, notas`,
        [args.fonteId, owner]
      );
      for (const v of marcados) await registrarPesquisaDeVideoVisto(owner, v);
      return { success: true };
    }
    const visto = args?.visto !== false;
    const rows = await q(
      `UPDATE cer_youtube_videos SET visto = $1, visto_at = CASE WHEN $1 THEN NOW() ELSE NULL END
        WHERE id = $2 AND owner_email = $3
        RETURNING id, fonte_id, titulo, link, notas`,
      [visto, args?.id, owner]
    );
    if (visto && rows[0]) await registrarPesquisaDeVideoVisto(owner, rows[0]);
    return { success: true };
  },

  // { id, aplicada } → marca a anotação do vídeo como aplicada (ou não).
  'cerebro:marcarNotaAplicada': async (req, args) => {
    const owner = await dono(req);
    const aplicada = args?.aplicada === true;
    const rows = await q(
      `UPDATE cer_youtube_videos
          SET aplicada = $1, aplicada_at = CASE WHEN $1 THEN NOW() ELSE NULL END
        WHERE id = $2 AND owner_email = $3
        RETURNING id`,
      [aplicada, args?.id, owner]
    );
    if (!rows[0]) throw httpError('Anotação não encontrada.', 404);
    return { success: true };
  },

  'cerebro:salvarNotasVideo': async (req, args) => {
    const owner = await dono(req);
    const notas = texto(args?.notas, 20000);
    let rows;
    if (Array.isArray(args?.prints)) {
      const prints = args.prints.map((x) => String(x || '').trim()).filter(Boolean).slice(0, 30);
      rows = await q(
        'UPDATE cer_youtube_videos SET notas = $1, prints = $2::jsonb WHERE id = $3 AND owner_email = $4 RETURNING link',
        [notas, JSON.stringify(prints), args?.id, owner]
      );
    } else {
      rows = await q('UPDATE cer_youtube_videos SET notas = $1 WHERE id = $2 AND owner_email = $3 RETURNING link', [
        notas,
        args?.id,
        owner,
      ]);
    }
    if (rows[0]?.link && notas) {
      await q('UPDATE cer_pesquisas SET notas = $1, updated_at = NOW() WHERE owner_email = $2 AND link = $3', [
        notas,
        owner,
        rows[0].link,
      ]);
    }
    return { success: true };
  },

  // Registra a revisão da fonte (ainda me inspira? continuo seguindo?).
  'cerebro:revisarFonte': async (req, args) => {
    const owner = await dono(req);
    await q(
      `UPDATE cer_fontes SET ultima_revisao = NOW(), inspiracao = COALESCE($1, inspiracao), updated_at = NOW()
        WHERE id = $2 AND owner_email = $3`,
      [nota5(args?.inspiracao), args?.id, owner]
    );
    return { success: true };
  },

  'cerebro:excluirFonte': async (req, args) => {
    const owner = await dono(req);
    await q('DELETE FROM cer_fontes WHERE id = $1 AND owner_email = $2', [args?.id, owner]);
    return { success: true };
  },
};
