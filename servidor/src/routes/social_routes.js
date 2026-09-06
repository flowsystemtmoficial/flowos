import { pool } from '../db.js';
import { toConvex } from './convex_emu_core.js';

const POST_STATUSES = new Set(['idea', 'draft', 'published', 'archived']);

function parseIntSafe(value, fallback = 0) {
  if (value === null || value === undefined || value === '') return fallback;
  const n = parseInt(value, 10);
  return Number.isFinite(n) ? Math.max(0, n) : fallback;
}

function parseDateOrNull(value) {
  if (value === null || value === undefined || value === '') return null;
  if (typeof value === 'number' && Number.isFinite(value)) {
    const d = new Date(value);
    return Number.isNaN(d.getTime()) ? null : d;
  }
  const d = new Date(value);
  return Number.isNaN(d.getTime()) ? null : d;
}

function normalizeStatus(status) {
  const s = (status || 'draft').toString().toLowerCase();
  return POST_STATUSES.has(s) ? s : 'draft';
}

async function insertSnapshot({
  profileId = null,
  postId = null,
  followers = null,
  likes = null,
  comments = null,
  reach = null,
  saves = null,
  shares = null,
}) {
  await pool.query(
    `INSERT INTO gt_social_stat_snapshots
      (id, profile_id, post_id, captured_at, followers, likes, comments, reach, saves, shares)
     VALUES (uuid_generate_v4(), $1, $2, NOW(), $3, $4, $5, $6, $7, $8)`,
    [profileId, postId, followers, likes, comments, reach, saves, shares]
  );
}

export const socialQueries = {
  'gt_social:listProfiles': async () => {
    const result = await pool.query(
      `SELECT p.*,
              (SELECT COUNT(*)::int FROM gt_social_posts sp WHERE sp.profile_id = p.id) AS posts_count
       FROM gt_social_profiles p
       ORDER BY p.updated_at DESC`
    );
    return result.rows.map((row) => toConvex(row));
  },

  'gt_social:getProfile': async (req, args) => {
    if (!args.id) throw new Error('id do perfil é obrigatório.');
    const result = await pool.query(
      `SELECT p.*,
              (SELECT COUNT(*)::int FROM gt_social_posts sp WHERE sp.profile_id = p.id) AS posts_count
       FROM gt_social_profiles p
       WHERE p.id = $1
       LIMIT 1`,
      [args.id]
    );
    if (result.rows.length === 0) return null;
    return toConvex(result.rows[0]);
  },

  'gt_social:listPosts': async (req, args) => {
    if (!args.profileId) throw new Error('profileId é obrigatório.');
    const params = [args.profileId];
    let statusFilter = '';
    if (args.status) {
      statusFilter = ' AND status = $2';
      params.push(normalizeStatus(args.status));
    }
    const result = await pool.query(
      `SELECT * FROM gt_social_posts
       WHERE profile_id = $1${statusFilter}
       ORDER BY COALESCE(published_at, created_at) DESC, created_at DESC`,
      params
    );
    return result.rows.map((row) => toConvex(row));
  },

  'gt_social:getPost': async (req, args) => {
    if (!args.id) throw new Error('id do post é obrigatório.');
    const result = await pool.query('SELECT * FROM gt_social_posts WHERE id = $1 LIMIT 1', [args.id]);
    if (result.rows.length === 0) return null;
    return toConvex(result.rows[0]);
  },
};

export const socialMutations = {
  'gt_social:createProfile': async (req, args) => {
    const handle = (args.handle || '').toString().trim().replace(/^@/, '');
    if (!handle) throw new Error('handle é obrigatório.');

    const result = await pool.query(
      `INSERT INTO gt_social_profiles
        (id, platform, handle, display_name, avatar_url, bio, followers_count, following_count, notes, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, NOW(), NOW())
       RETURNING id`,
      [
        (args.platform || 'instagram').toString().trim() || 'instagram',
        handle,
        args.displayName || null,
        args.avatarUrl || null,
        args.bio || null,
        parseIntSafe(args.followersCount),
        parseIntSafe(args.followingCount),
        args.notes || null,
      ]
    );
    return result.rows[0].id;
  },

  'gt_social:updateProfile': async (req, args) => {
    if (!args.id) throw new Error('id do perfil é obrigatório.');
    const handle = (args.handle || '').toString().trim().replace(/^@/, '');
    if (!handle) throw new Error('handle é obrigatório.');

    await pool.query(
      `UPDATE gt_social_profiles
       SET platform = $1,
           handle = $2,
           display_name = $3,
           avatar_url = $4,
           bio = $5,
           notes = $6,
           updated_at = NOW()
       WHERE id = $7`,
      [
        (args.platform || 'instagram').toString().trim() || 'instagram',
        handle,
        args.displayName || null,
        args.avatarUrl || null,
        args.bio || null,
        args.notes || null,
        args.id,
      ]
    );
    return args.id;
  },

  'gt_social:updateProfileStats': async (req, args) => {
    if (!args.id) throw new Error('id do perfil é obrigatório.');
    const followers = parseIntSafe(args.followersCount);
    const following = parseIntSafe(args.followingCount);

    await pool.query(
      `UPDATE gt_social_profiles
       SET followers_count = $1,
           following_count = $2,
           updated_at = NOW()
       WHERE id = $3`,
      [followers, following, args.id]
    );

    await insertSnapshot({
      profileId: args.id,
      followers,
    });

    return true;
  },

  'gt_social:removeProfile': async (req, args) => {
    if (!args.id) throw new Error('id do perfil é obrigatório.');
    await pool.query('DELETE FROM gt_social_profiles WHERE id = $1', [args.id]);
    return true;
  },

  'gt_social:createPost': async (req, args) => {
    if (!args.profileId) throw new Error('profileId é obrigatório.');
    const status = normalizeStatus(args.status);
    const publishedAt =
      status === 'published'
        ? parseDateOrNull(args.publishedAt) || new Date()
        : parseDateOrNull(args.publishedAt);

    const result = await pool.query(
      `INSERT INTO gt_social_posts
        (id, profile_id, title, caption, image_url, prompt, status, published_at, permalink, external_id,
         likes, comments, reach, saves, shares, stats_updated_at, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, NULL, NOW(), NOW())
       RETURNING id`,
      [
        args.profileId,
        args.title || null,
        args.caption || null,
        args.imageUrl || null,
        args.prompt || null,
        status,
        publishedAt,
        args.permalink || null,
        args.externalId || null,
        parseIntSafe(args.likes),
        parseIntSafe(args.comments),
        parseIntSafe(args.reach),
        parseIntSafe(args.saves),
        parseIntSafe(args.shares),
      ]
    );
    return result.rows[0].id;
  },

  'gt_social:updatePost': async (req, args) => {
    if (!args.id) throw new Error('id do post é obrigatório.');
    const status = normalizeStatus(args.status);
    let publishedAt = parseDateOrNull(args.publishedAt);
    if (status === 'published' && !publishedAt) {
      const existing = await pool.query(
        'SELECT published_at FROM gt_social_posts WHERE id = $1',
        [args.id]
      );
      publishedAt = existing.rows[0]?.published_at || new Date();
    }

    await pool.query(
      `UPDATE gt_social_posts
       SET title = $1,
           caption = $2,
           image_url = $3,
           prompt = $4,
           status = $5,
           published_at = $6,
           permalink = $7,
           external_id = $8,
           updated_at = NOW()
       WHERE id = $9`,
      [
        args.title || null,
        args.caption || null,
        args.imageUrl || null,
        args.prompt || null,
        status,
        publishedAt,
        args.permalink || null,
        args.externalId || null,
        args.id,
      ]
    );
    return args.id;
  },

  'gt_social:updatePostStats': async (req, args) => {
    if (!args.id) throw new Error('id do post é obrigatório.');
    const likes = parseIntSafe(args.likes);
    const comments = parseIntSafe(args.comments);
    const reach = parseIntSafe(args.reach);
    const saves = parseIntSafe(args.saves);
    const shares = parseIntSafe(args.shares);

    const result = await pool.query(
      `UPDATE gt_social_posts
       SET likes = $1,
           comments = $2,
           reach = $3,
           saves = $4,
           shares = $5,
           stats_updated_at = NOW(),
           updated_at = NOW()
       WHERE id = $6
       RETURNING profile_id`,
      [likes, comments, reach, saves, shares, args.id]
    );

    if (result.rows.length === 0) throw new Error('Post não encontrado.');

    await insertSnapshot({
      profileId: result.rows[0].profile_id,
      postId: args.id,
      likes,
      comments,
      reach,
      saves,
      shares,
    });

    return true;
  },

  'gt_social:removePost': async (req, args) => {
    if (!args.id) throw new Error('id do post é obrigatório.');
    await pool.query('DELETE FROM gt_social_posts WHERE id = $1', [args.id]);
    return true;
  },
};
