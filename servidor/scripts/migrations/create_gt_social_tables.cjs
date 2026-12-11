const { Pool } = require('pg');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../../.env') });

const pool = new Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL
});

async function main() {
  const client = await pool.connect();
  try {
    console.log('Criando tabelas gt_social_* ...');
    await client.query('BEGIN');

    await client.query(`
      CREATE TABLE IF NOT EXISTS gt_social_profiles (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        platform VARCHAR(40) NOT NULL DEFAULT 'instagram',
        handle VARCHAR(120) NOT NULL,
        display_name VARCHAR(200),
        avatar_url TEXT,
        bio TEXT,
        followers_count INTEGER NOT NULL DEFAULT 0,
        following_count INTEGER NOT NULL DEFAULT 0,
        notes TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    `);

    await client.query(`
      CREATE TABLE IF NOT EXISTS gt_social_posts (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        profile_id UUID NOT NULL REFERENCES gt_social_profiles(id) ON DELETE CASCADE,
        title VARCHAR(300),
        caption TEXT,
        image_url TEXT,
        prompt TEXT,
        status VARCHAR(30) NOT NULL DEFAULT 'draft',
        published_at TIMESTAMPTZ,
        permalink TEXT,
        external_id VARCHAR(200),
        likes INTEGER NOT NULL DEFAULT 0,
        comments INTEGER NOT NULL DEFAULT 0,
        reach INTEGER NOT NULL DEFAULT 0,
        saves INTEGER NOT NULL DEFAULT 0,
        shares INTEGER NOT NULL DEFAULT 0,
        stats_updated_at TIMESTAMPTZ,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    `);

    await client.query(`
      CREATE INDEX IF NOT EXISTS idx_gt_social_posts_profile
      ON gt_social_posts(profile_id, created_at DESC);
    `);

    await client.query(`
      CREATE TABLE IF NOT EXISTS gt_social_stat_snapshots (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        profile_id UUID REFERENCES gt_social_profiles(id) ON DELETE CASCADE,
        post_id UUID REFERENCES gt_social_posts(id) ON DELETE CASCADE,
        captured_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        followers INTEGER,
        likes INTEGER,
        comments INTEGER,
        reach INTEGER,
        saves INTEGER,
        shares INTEGER
      );
    `);

    await client.query(`
      CREATE INDEX IF NOT EXISTS idx_gt_social_snapshots_profile
      ON gt_social_stat_snapshots(profile_id, captured_at DESC);
    `);

    await client.query(`
      CREATE INDEX IF NOT EXISTS idx_gt_social_snapshots_post
      ON gt_social_stat_snapshots(post_id, captured_at DESC);
    `);

    await client.query('COMMIT');
    console.log('Tabelas gt_social_* criadas com sucesso.');
  } catch (e) {
    await client.query('ROLLBACK');
    console.error('Erro ao criar tabelas gt_social_*:', e);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
}

main();
