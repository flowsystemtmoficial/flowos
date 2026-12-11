import crypto from 'crypto';
import express from 'express';
import { alinhamentoPool } from '../db_alinhamento.js';
import { requireOwner, httpError } from './alinhamento_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);

const schemaReady = (async () => {
  try {
    await alinhamentoPool.query(`
      CREATE TABLE IF NOT EXISTS aln_spotify_accounts (
        owner_email VARCHAR(255) PRIMARY KEY,
        client_id VARCHAR(255),
        client_secret VARCHAR(255),
        spotify_user_id VARCHAR(120),
        display_name VARCHAR(255),
        avatar_url TEXT,
        product VARCHAR(40),
        access_token TEXT,
        refresh_token TEXT,
        expires_at TIMESTAMPTZ,
        scope TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
    `);
  } catch (err) {
    console.error('[Spotify] Erro ao criar tabela aln_spotify_accounts:', err.message);
  }
})();

const SCOPES = [
  'user-read-private',
  'user-read-playback-state',
  'user-modify-playback-state',
  'user-read-currently-playing',
  'playlist-read-private',
  'playlist-read-collaborative',
  'user-library-read',
].join(' ');

const redirectUriFor = (req) => {
  if (process.env.SPOTIFY_REDIRECT_URI) return process.env.SPOTIFY_REDIRECT_URI;
  const host = req?.get?.('host') || 'api.fgaos.com.br';
  const proto = req?.get?.('x-forwarded-proto') || req?.protocol || 'https';
  return `${proto}://${host}/api/spotify/callback`;
};

const stateSecret = () => process.env.JWT_SECRET || process.env.SPOTIFY_CLIENT_SECRET || 'triforce-spotify-state-secret';

function signState(owner) {
  const payload = Buffer.from(JSON.stringify({ owner, ts: Date.now() })).toString('base64url');
  const sig = crypto.createHmac('sha256', stateSecret()).update(payload).digest('base64url');
  return `${payload}.${sig}`;
}

function verifyState(state) {
  const [payload, sig] = String(state || '').split('.');
  if (!payload || !sig) return null;
  const expected = crypto.createHmac('sha256', stateSecret()).update(payload).digest('base64url');
  if (!crypto.timingSafeEqual(Buffer.from(sig), Buffer.from(expected))) return null;
  try {
    const data = JSON.parse(Buffer.from(payload, 'base64url').toString('utf8'));
    if (!data?.owner || Date.now() - Number(data.ts || 0) > 20 * 60 * 1000) return null;
    return String(data.owner);
  } catch {
    return null;
  }
}

async function getCreds(owner) {
  await schemaReady;
  const row = (await q('SELECT * FROM aln_spotify_accounts WHERE owner_email = $1', [owner]))[0];
  const clientId = row?.client_id || process.env.SPOTIFY_CLIENT_ID || '';
  const clientSecret = row?.client_secret || process.env.SPOTIFY_CLIENT_SECRET || '';
  return { row, clientId, clientSecret };
}

async function getValidToken(owner) {
  const { row, clientId, clientSecret } = await getCreds(owner);
  if (!row?.access_token || !row?.refresh_token) {
    throw httpError('Spotify não conectado. Conecte sua conta nas Configurações.', 401);
  }
  const exp = row.expires_at ? new Date(row.expires_at).getTime() : 0;
  if (Date.now() < exp - 60 * 1000) return row.access_token;

  if (!clientId || !clientSecret) {
    throw httpError('Credenciais do app Spotify (Client ID / Secret) não configuradas.', 400);
  }
  const basic = Buffer.from(`${clientId}:${clientSecret}`).toString('base64');
  const body = new URLSearchParams({
    grant_type: 'refresh_token',
    refresh_token: row.refresh_token,
  });
  const res = await fetch('https://accounts.spotify.com/api/token', {
    method: 'POST',
    headers: { Authorization: `Basic ${basic}`, 'Content-Type': 'application/x-www-form-urlencoded' },
    body,
    signal: AbortSignal.timeout(8000),
  });
  const json = await res.json().catch(() => ({}));
  if (!res.ok || !json.access_token) {
    throw httpError('Sessão do Spotify expirou. Reconecte sua conta nas Configurações.', 401);
  }
  const expiresAt = new Date(Date.now() + (Number(json.expires_in) || 3600) * 1000);
  await q(
    `UPDATE aln_spotify_accounts
        SET access_token = $1, refresh_token = COALESCE($2, refresh_token), expires_at = $3, updated_at = NOW()
      WHERE owner_email = $4`,
    [json.access_token, json.refresh_token || null, expiresAt, owner]
  );
  return json.access_token;
}

async function spFetch(owner, path, { method = 'GET', body } = {}) {
  const token = await getValidToken(owner);
  const res = await fetch(`https://api.spotify.com/v1${path}`, {
    method,
    headers: {
      Authorization: `Bearer ${token}`,
      ...(body ? { 'Content-Type': 'application/json' } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
    signal: AbortSignal.timeout(8000),
  });
  if (res.status === 204) return null;
  const text = await res.text();
  if (!res.ok) {
    let msg = `Spotify HTTP ${res.status}`;
    try {
      const err = JSON.parse(text);
      msg = err?.error?.message || msg;
    } catch {}
    throw httpError(msg, res.status);
  }
  return text ? JSON.parse(text) : null;
}

export const spotifyRouter = express.Router();

spotifyRouter.get('/callback', async (req, res) => {
  const htmlPage = (titulo, msg, ok = true) => `<!DOCTYPE html>
<html lang="pt-BR"><head><meta charset="utf-8"><title>${titulo}</title>
<style>body{background:#0b0c10;color:#fff;font-family:Inter,system-ui,sans-serif;display:flex;align-items:center;justify-content:center;height:100vh;margin:0}
.card{background:#141722;border:1px solid ${ok ? '#1DB954' : '#EF4444'};border-radius:16px;padding:28px 32px;max-width:420px;text-align:center}
h2{margin:0 0 8px;color:${ok ? '#1DB954' : '#FCA5A5'}}p{color:#94a3b8;font-size:14px;line-height:1.5}</style></head>
<body><div class="card"><h2>${titulo}</h2><p>${msg}</p></div>
${ok ? '<script>setTimeout(()=>window.close(),1800)</script>' : ''}</body></html>`;

  const code = String(req.query.code || '');
  const owner = verifyState(req.query.state);
  if (req.query.error) {
    return res.status(400).send(htmlPage('Conexão cancelada', `Spotify retornou: ${String(req.query.error)}`, false));
  }
  if (!code || !owner) {
    return res.status(400).send(htmlPage('Estado inválido', 'Não foi possível validar a autorização do Spotify.', false));
  }
  try {
    const { clientId, clientSecret } = await getCreds(owner);
    if (!clientId || !clientSecret) {
      return res.status(400).send(htmlPage('Configuração ausente', 'Client ID ou Client Secret do Spotify não configurados.', false));
    }
    const basic = Buffer.from(`${clientId}:${clientSecret}`).toString('base64');
    const tokenRes = await fetch('https://accounts.spotify.com/api/token', {
      method: 'POST',
      headers: { Authorization: `Basic ${basic}`, 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'authorization_code',
        code,
        redirect_uri: redirectUriFor(req),
      }),
      signal: AbortSignal.timeout(8000),
    });
    const tok = await tokenRes.json().catch(() => ({}));
    if (!tokenRes.ok || !tok.access_token) {
      return res.status(400).send(htmlPage('Falha no token', tok.error_description || 'Erro ao trocar código no Spotify.', false));
    }
    const meRes = await fetch('https://api.spotify.com/v1/me', {
      headers: { Authorization: `Bearer ${tok.access_token}` },
      signal: AbortSignal.timeout(8000),
    });
    const me = meRes.ok ? await meRes.json().catch(() => ({})) : {};
    const expiresAt = new Date(Date.now() + (Number(tok.expires_in) || 3600) * 1000);
    await q(
      `INSERT INTO aln_spotify_accounts
         (owner_email, spotify_user_id, display_name, avatar_url, product, access_token, refresh_token, expires_at, scope, updated_at)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,NOW())
       ON CONFLICT (owner_email) DO UPDATE SET
         spotify_user_id = EXCLUDED.spotify_user_id,
         display_name = EXCLUDED.display_name,
         avatar_url = EXCLUDED.avatar_url,
         product = EXCLUDED.product,
         access_token = EXCLUDED.access_token,
         refresh_token = COALESCE(EXCLUDED.refresh_token, aln_spotify_accounts.refresh_token),
         expires_at = EXCLUDED.expires_at,
         scope = EXCLUDED.scope,
         updated_at = NOW()`,
      [
        owner,
        me.id || null,
        me.display_name || me.id || null,
        me.images?.[0]?.url || null,
        me.product || null,
        tok.access_token,
        tok.refresh_token || null,
        expiresAt,
        tok.scope || SCOPES,
      ]
    );
    return res.send(htmlPage('Spotify conectado! 🎧', 'Sua conta foi conectada ao Triforce. Volte para o app e clique em Atualizar.'));
  } catch (err) {
    return res.status(500).send(htmlPage('Erro ao conectar', err.message || 'Falha inesperada.', false));
  }
});

export const spotifyQueries = {
  'spotify:status': async (req) => {
    const owner = await requireOwner(req);
    const { row, clientId, clientSecret } = await getCreds(owner);
    return {
      configured: Boolean(clientId && clientSecret),
      hasCustomCreds: Boolean(row?.client_id && row?.client_secret),
      clientId: row?.client_id || '',
      connected: Boolean(row?.access_token && row?.refresh_token),
      displayName: row?.display_name || null,
      avatarUrl: row?.avatar_url || null,
      product: row?.product || null,
      redirectUri: redirectUriFor(req),
    };
  },

  'spotify:authUrl': async (req) => {
    const owner = await requireOwner(req);
    const { clientId, clientSecret } = await getCreds(owner);
    if (!clientId || !clientSecret) {
      throw httpError('Informe o Client ID e Client Secret do seu app no Spotify Developer Dashboard primeiro.', 400);
    }
    const params = new URLSearchParams({
      response_type: 'code',
      client_id: clientId,
      scope: SCOPES,
      redirect_uri: redirectUriFor(req),
      state: signState(owner),
      show_dialog: 'true',
    });
    return { url: `https://accounts.spotify.com/authorize?${params.toString()}` };
  },

  'spotify:playerState': async (req) => {
    const owner = await requireOwner(req);
    const data = await spFetch(owner, '/me/player?additional_types=track,episode');
    if (!data) return { active: false, playing: false };
    const item = data.item;
    return {
      active: true,
      playing: Boolean(data.is_playing),
      progressMs: data.progress_ms || 0,
      durationMs: item?.duration_ms || 0,
      device: data.device
        ? {
            id: data.device.id,
            name: data.device.name,
            type: data.device.type,
            volumePercent: data.device.volume_percent ?? 100,
          }
        : null,
      track: item
        ? {
            id: item.id,
            name: item.name,
            artist: item.artists ? item.artists.map((a) => a.name).join(', ') : item.show?.name || '',
            album: item.album?.name || item.show?.publisher || '',
            imageUrl: item.album?.images?.[0]?.url || item.images?.[0]?.url || item.show?.images?.[0]?.url || null,
            uri: item.uri,
            type: item.type,
          }
        : null,
    };
  },

  'spotify:playlists': async (req) => {
    const owner = await requireOwner(req);
    const data = await spFetch(owner, '/me/playlists?limit=30');
    return (data?.items || []).map((p) => ({
      id: p.id,
      name: p.name,
      imageUrl: p.images?.[0]?.url || null,
      tracksTotal: p.tracks?.total || 0,
      uri: p.uri,
    }));
  },

  'spotify:podcasts': async (req) => {
    const owner = await requireOwner(req);
    const data = await spFetch(owner, '/me/shows?limit=30');
    return (data?.items || []).map(({ show }) => ({
      id: show.id,
      name: show.name,
      publisher: show.publisher || '',
      imageUrl: show.images?.[0]?.url || null,
      totalEpisodes: show.total_episodes || 0,
      uri: show.uri,
      externalUrl: show.external_urls?.spotify || null,
    }));
  },

  'spotify:podcastEpisodios': async (req, args) => {
    const owner = await requireOwner(req);
    const showId = String(args?.showId || '').trim();
    if (!showId) return [];
    const data = await spFetch(owner, `/shows/${encodeURIComponent(showId)}/episodes?limit=15`);
    return (data?.items || []).map((e) => ({
      id: e.id,
      name: e.name,
      description: String(e.description || '').slice(0, 240),
      durationMs: e.duration_ms || 0,
      releaseDate: e.release_date || '',
      imageUrl: e.images?.[0]?.url || null,
      uri: e.uri,
      externalUrl: e.external_urls?.spotify || null,
    }));
  },
};

export const spotifyMutations = {
  'spotify:salvarCredenciais': async (req, args) => {
    const owner = await requireOwner(req);
    await schemaReady;
    const clientId = String(args?.clientId || '').trim();
    const clientSecret = String(args?.clientSecret || '').trim();
    if (!clientId || !clientSecret) throw httpError('Informe o Client ID e o Client Secret.');
    await q(
      `INSERT INTO aln_spotify_accounts (owner_email, client_id, client_secret, updated_at)
       VALUES ($1, $2, $3, NOW())
       ON CONFLICT (owner_email) DO UPDATE SET client_id = $2, client_secret = $3, updated_at = NOW()`,
      [owner, clientId, clientSecret]
    );
    return { success: true };
  },

  'spotify:desconectar': async (req) => {
    const owner = await requireOwner(req);
    await schemaReady;
    await q(
      `UPDATE aln_spotify_accounts
          SET spotify_user_id = NULL, display_name = NULL, avatar_url = NULL, product = NULL,
              access_token = NULL, refresh_token = NULL, expires_at = NULL, updated_at = NOW()
        WHERE owner_email = $1`,
      [owner]
    );
    return { success: true };
  },

  'spotify:comando': async (req, args) => {
    const owner = await requireOwner(req);
    const action = String(args?.action || '');
    if (action === 'pause') {
      await spFetch(owner, '/me/player/pause', { method: 'PUT' });
    } else if (action === 'play') {
      await spFetch(owner, '/me/player/play', { method: 'PUT' });
    } else if (action === 'next') {
      await spFetch(owner, '/me/player/next', { method: 'POST' });
    } else if (action === 'prev') {
      await spFetch(owner, '/me/player/previous', { method: 'POST' });
    } else if (action === 'volume') {
      const vol = Math.max(0, Math.min(100, Math.round(Number(args?.volumePercent ?? 50))));
      await spFetch(owner, `/me/player/volume?volume_percent=${vol}`, { method: 'PUT' });
    } else if (action === 'play_uri' && args?.uri) {
      const uri = String(args.uri);
      const body = uri.includes(':track:') || uri.includes(':episode:') ? { uris: [uri] } : { context_uri: uri };
      await spFetch(owner, '/me/player/play', { method: 'PUT', body });
    } else {
      throw httpError('Comando Spotify inválido.');
    }
    return { success: true };
  },
};
