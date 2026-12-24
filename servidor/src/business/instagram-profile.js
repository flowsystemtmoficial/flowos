// Retrato do Instagram conectado no Triforce (Posicionamento › Redes Sociais › Instagram) para a tela
// e para o Jarvis. A conexão é a mesma de Operação › Canais & Conexões; aqui só lemos com o token dela.
import { communicationsConfigured, communicationsPool } from '../communications/database.js';
import { instagramConfig, openToken } from '../communications/instagram/config.js';
import { instagramApi } from '../communications/instagram/api.js';

export const STRATEGY_FIELDS = ['objetivo', 'publico', 'pilares', 'frequencia', 'tom', 'cta'];

const text = (value, max) => String(value ?? '').trim().slice(0, max);
const list = value => (Array.isArray(value) ? value : []);
const count = value => {
  const digits = String(value ?? '').trim();
  return /^\d{1,12}$/.test(digits) ? Number(digits) : null;
};

/** Campos do "Editar perfil" preenchidos à mão. Ficam só no Triforce; nada vai para o Instagram. */
export const cleanManualProfile = (args = {}) => ({
  name: text(args.name, 64),
  username: text(args.username, 64).replace(/^@+/, ''),
  pronouns: text(args.pronouns, 60),
  biography: text(args.biography, 1000),
  gender: text(args.gender, 20),
  genderCustom: text(args.genderCustom, 40),
  links: list(args.links)
    .map(link => ({ title: text(link?.title, 80), url: text(link?.url, 500) }))
    .filter(link => link.url)
    .slice(0, 5),
  banners: list(args.banners).map(item => text(item, 80)).filter(Boolean).slice(0, 5),
  aiCreator: args.aiCreator === true,
  followers: count(args.followers),
  follows: count(args.follows),
  posts: count(args.posts),
  pictureId: /^[\w-][\w.-]{0,199}$/.test(String(args.pictureId ?? '')) ? String(args.pictureId) : null,
});

/** Conectado, o dado da Meta vence; o manual vale quando faltar ou estiver desconectado. */
export const mergeProfile = (profile, saved = {}, connected = false) => {
  // Texto vazio conta como não preenchido.
  const manual = Object.fromEntries(Object.entries(saved).filter(([, value]) => value !== ''));
  const pick = key => {
    const [first, second] = connected ? [profile?.[key], manual[key]] : [manual[key], profile?.[key]];
    return first ?? second ?? null;
  };
  const keys = ['name', 'username', 'biography', 'followers', 'follows', 'posts'];
  const merged = Object.fromEntries(keys.map(key => [key, pick(key)]));
  // A foto enviada é um arquivo nosso (pictureId); a da Meta é uma URL (picture).
  const useMeta = Boolean(profile?.picture) && (connected || !manual.pictureId);
  return {
    ...merged,
    picture: useMeta ? profile.picture : null,
    pictureId: useMeta ? null : manual.pictureId ?? null,
    pronouns: manual.pronouns ?? null,
    gender: manual.gender ?? null,
    genderCustom: manual.genderCustom ?? null,
    links: manual.links?.length ? manual.links : profile?.website ? [{ title: '', url: profile.website }] : [],
    banners: manual.banners ?? [],
    aiCreator: manual.aiCreator ?? false,
  };
};

const PROFILE_FIELDS = 'user_id,username,name,account_type,profile_picture_url,followers_count,follows_count,media_count';
const MEDIA_FIELDS = 'id,media_type,media_url,thumbnail_url,permalink,timestamp,like_count,comments_count';
const ACCOUNT_METRICS = ['reach', 'views', 'accounts_engaged', 'total_interactions', 'profile_links_taps'];
const AUDIENCE = { cidades: 'city', idades: 'age', generos: 'gender' };
const DAYS = 28;

// Alguns campos (bio, legenda) a Meta documenta só para o login pelo Facebook: tenta com eles e,
// se a chamada for recusada por isso, repete sem. Token inválido (190) não adianta repetir.
const withFallback = async (full, basic) => {
  try { return await full(); }
  catch (error) { if (error.providerCode === 190) throw error; return basic(); }
};

const isPermissionError = error => error?.providerCode === 10 || error?.providerCode === 200;

export const fetchInstagramData = async (token, api = instagramApi, now = Date.now()) => {
  const profile = await withFallback(
    () => api.graph(token, 'me', { fields: `${PROFILE_FIELDS},biography,website` }),
    () => api.graph(token, 'me', { fields: PROFILE_FIELDS }),
  );
  const list = await withFallback(
    () => api.graph(token, 'me/media', { fields: `${MEDIA_FIELDS},caption,media_product_type`, limit: 25 }),
    () => api.graph(token, 'me/media', { fields: MEDIA_FIELDS, limit: 25 }),
  ).catch(() => ({ data: [] }));
  const media = (list.data || []).map(item => ({
    id: item.id,
    type: item.media_product_type === 'REELS' ? 'REELS' : item.media_type,
    caption: String(item.caption || '').slice(0, 600),
    permalink: item.permalink || null,
    thumbnail: item.thumbnail_url || (item.media_type === 'VIDEO' ? null : item.media_url) || null,
    timestamp: item.timestamp || null,
    likes: item.like_count ?? null,
    comments: item.comments_count ?? null,
  }));

  const until = Math.floor(now / 1000), since = until - DAYS * 86400;
  const insights = { days: DAYS, totals: {}, audience: {}, missingPermission: false };
  // Uma métrica por chamada: se a Meta recusar uma, as outras continuam valendo.
  await Promise.all([
    ...ACCOUNT_METRICS.map(async metric => {
      try {
        const res = await api.graph(token, 'me/insights', { metric, period: 'day', metric_type: 'total_value', since, until });
        const value = res.data?.[0]?.total_value?.value;
        if (value !== undefined) insights.totals[metric] = value;
      } catch (error) { if (isPermissionError(error)) insights.missingPermission = true; }
    }),
    ...Object.entries(AUDIENCE).map(async ([key, breakdown]) => {
      try {
        const res = await api.graph(token, 'me/insights', { metric: 'follower_demographics', period: 'lifetime', timeframe: 'this_month', metric_type: 'total_value', breakdown });
        const results = res.data?.[0]?.total_value?.breakdowns?.[0]?.results || [];
        if (!results.length) return;
        insights.audience[key] = results
          .map(r => ({ label: r.dimension_values?.at(-1) || '', value: Number(r.value) || 0 }))
          .sort((a, b) => b.value - a.value)
          .slice(0, 5);
      } catch (error) { if (isPermissionError(error)) insights.missingPermission = true; }
    }),
  ]);

  return {
    profile: {
      username: profile.username || null,
      name: profile.name || null,
      accountType: profile.account_type || null,
      picture: profile.profile_picture_url || null,
      biography: profile.biography || null,
      website: profile.website || null,
      followers: profile.followers_count ?? null,
      follows: profile.follows_count ?? null,
      posts: profile.media_count ?? null,
    },
    media,
    insights,
  };
};

export function createInstagramProfileService(db, communications = communicationsPool, api = instagramApi) {
  let schema;
  const ready = () => schema ??= db.query(`CREATE TABLE IF NOT EXISTS aln_instagram_snapshots (
    owner_email TEXT NOT NULL,
    captured_on DATE NOT NULL DEFAULT CURRENT_DATE,
    profile JSONB NOT NULL DEFAULT '{}',
    media JSONB NOT NULL DEFAULT '[]',
    insights JSONB NOT NULL DEFAULT '{}',
    synced_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (owner_email, captured_on)
  );
  CREATE TABLE IF NOT EXISTS aln_instagram_strategy (
    owner_email TEXT PRIMARY KEY,
    data JSONB NOT NULL DEFAULT '{}',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
  );
  ALTER TABLE aln_instagram_strategy ADD COLUMN IF NOT EXISTS manual JSONB NOT NULL DEFAULT '{}';`).catch(error => { schema = null; throw error; });

  // Só o canal do Triforce que este e-mail conectou.
  const account = async owner => (await communications.query(
    `SELECT a.token_cipher, a.token_expires_at, a.account_id, a.username, a.last_error
       FROM comm_channels c JOIN comm_instagram_accounts a ON a.channel_id=c.id
      WHERE c.app='triforce' AND c.provider='instagram'
        AND EXISTS (SELECT 1 FROM comm_instagram_oauth o WHERE o.channel_id=c.id AND lower(o.actor)=lower($1) AND o.used_at IS NOT NULL)
      ORDER BY a.account_id IS NULL, a.connected_at DESC NULLS LAST LIMIT 1`,
    [owner],
  )).rows[0];

  const usable = row => Boolean(row?.account_id && row.token_cipher && new Date(row.token_expires_at) > new Date());

  const get = async owner => {
    await ready();
    const [snapshots, strategy, linked] = await Promise.all([
      db.query('SELECT captured_on::text AS day, profile, media, insights, synced_at FROM aln_instagram_snapshots WHERE owner_email=$1 ORDER BY captured_on DESC LIMIT 30', [owner]),
      db.query('SELECT data, manual FROM aln_instagram_strategy WHERE owner_email=$1', [owner]),
      account(owner).catch(() => null),
    ]);
    const latest = snapshots.rows[0] || null;
    const connected = usable(linked);
    const saved = strategy.rows[0];
    // A bio morava na estratégia: vale até o perfil ser salvo pela primeira vez.
    const manual = { ...saved?.manual };
    manual.biography ??= saved?.data?.bio || '';
    return {
      connected,
      manual,
      view: mergeProfile(latest?.profile, manual, connected),
      username: linked?.username || latest?.profile?.username || null,
      lastError: linked?.last_error || null,
      syncedAt: latest?.synced_at || null,
      profile: latest?.profile || null,
      media: latest?.media || [],
      insights: latest?.insights || null,
      history: snapshots.rows.map(r => ({ day: r.day, followers: r.profile?.followers ?? null })).reverse(),
      strategy: Object.fromEntries(STRATEGY_FIELDS.map(key => [key, saved?.data?.[key] || ''])),
    };
  };

  const sync = async owner => {
    await ready();
    const linked = await account(owner);
    if (!usable(linked)) throw new Error('Conecte o Instagram em Operação › Canais & Conexões.');
    const data = await fetchInstagramData(openToken(linked.token_cipher, instagramConfig().key), api);
    await db.query(
      `INSERT INTO aln_instagram_snapshots(owner_email, profile, media, insights) VALUES($1,$2,$3,$4)
       ON CONFLICT (owner_email, captured_on) DO UPDATE SET profile=EXCLUDED.profile, media=EXCLUDED.media, insights=EXCLUDED.insights, synced_at=now()`,
      [owner, JSON.stringify(data.profile), JSON.stringify(data.media), JSON.stringify(data.insights)],
    );
    return get(owner);
  };

  const saveStrategy = async (owner, args = {}) => {
    await ready();
    const data = Object.fromEntries(STRATEGY_FIELDS.map(key => [key, String(args[key] ?? '').trim().slice(0, 1000)]));
    await db.query(
      // Mescla para não apagar a bio antiga, que saiu desta lista de campos.
      'INSERT INTO aln_instagram_strategy(owner_email, data) VALUES($1,$2) ON CONFLICT (owner_email) DO UPDATE SET data=aln_instagram_strategy.data || EXCLUDED.data, updated_at=now()',
      [owner, JSON.stringify(data)],
    );
    return { ok: true };
  };

  const saveProfile = async (owner, args = {}) => {
    await ready();
    await db.query(
      'INSERT INTO aln_instagram_strategy(owner_email, manual) VALUES($1,$2) ON CONFLICT (owner_email) DO UPDATE SET manual=EXCLUDED.manual, updated_at=now()',
      [owner, JSON.stringify(cleanManualProfile(args))],
    );
    return get(owner);
  };

  /** Troca só a bio do perfil preenchido à mão; `saveProfile` substituiria o objeto inteiro. */
  const saveBio = async (owner, biography) => {
    await ready();
    await db.query(
      'INSERT INTO aln_instagram_strategy(owner_email, manual) VALUES($1,$2) ON CONFLICT (owner_email) DO UPDATE SET manual=aln_instagram_strategy.manual || EXCLUDED.manual, updated_at=now()',
      [owner, JSON.stringify({ biography: text(biography, 1000) })],
    );
  };

  return { get, sync, saveStrategy, saveProfile, saveBio };
}

const mentorServices = new WeakMap();

/** Registro "Meu Instagram" para o contexto do Jarvis; `null` quando não há nada a mostrar. */
export const instagramMentorRecord = async (db, owner) => {
  if (!db || !communicationsConfigured()) return null;
  try {
    if (!mentorServices.has(db)) mentorServices.set(db, createInstagramProfileService(db));
    const service = mentorServices.get(db);
    let view = await service.get(owner);
    const stale = !view.syncedAt || Date.now() - new Date(view.syncedAt) > 86400000;
    if (stale && view.connected) view = await service.sync(owner).catch(() => view);
    const strategy = Object.fromEntries(Object.entries(view.strategy).filter(([, value]) => value));
    const { picture, pictureId, ...perfil } = view.view;
    const hasProfile = Object.values(perfil).some(value => Array.isArray(value) ? value.length : value !== null && value !== false && value !== '');
    if (!hasProfile && !Object.keys(strategy).length) return null;
    const followers = view.history.filter(h => h.followers !== null);
    return {
      source: 'triforce:instagram',
      label: 'Meu Instagram (perfil, métricas, posts e estratégia)',
      route: '/alinhamento/operacao/empresa/posicionamento/redes-sociais/instagram',
      data: {
        conectado: view.connected,
        origem: view.connected ? 'Instagram conectado' : 'preenchido à mão no Triforce, não conferido com o Instagram',
        dadosDe: view.syncedAt,
        perfil: hasProfile ? { ...view.profile, picture: undefined, ...perfil } : null,
        estrategia: strategy,
        metricas: view.insights,
        seguidoresNoPeriodo: followers.length > 1
          ? { de: followers[0], ate: followers.at(-1) }
          : null,
        postsRecentes: view.media.slice(0, 12).map(p => ({ tipo: p.type, data: p.timestamp, curtidas: p.likes, comentarios: p.comments, legenda: p.caption.slice(0, 220) })),
      },
    };
  } catch { return null; }
};
