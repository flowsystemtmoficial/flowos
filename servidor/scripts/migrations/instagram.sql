BEGIN;
ALTER TABLE comm_channels ADD COLUMN IF NOT EXISTS provider TEXT NOT NULL DEFAULT 'whatsapp' CHECK(provider IN ('whatsapp','instagram'));
ALTER TABLE comm_channels DROP CONSTRAINT IF EXISTS comm_channels_app_organization_id_key;
CREATE UNIQUE INDEX IF NOT EXISTS comm_channels_scope_provider ON comm_channels(app,organization_id,provider);
CREATE TABLE IF NOT EXISTS comm_instagram_accounts (
  channel_id UUID PRIMARY KEY REFERENCES comm_channels(id), account_id TEXT UNIQUE, username TEXT,
  token_cipher TEXT, token_expires_at TIMESTAMPTZ, token_refreshed_at TIMESTAMPTZ,
  connection_epoch INTEGER NOT NULL DEFAULT 0, last_error TEXT,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE comm_instagram_accounts ADD COLUMN IF NOT EXISTS connected_at TIMESTAMPTZ;
CREATE TABLE IF NOT EXISTS comm_instagram_oauth (
  state_hash TEXT PRIMARY KEY, channel_id UUID NOT NULL REFERENCES comm_channels(id), actor TEXT NOT NULL,
  connection_epoch INTEGER NOT NULL, expires_at TIMESTAMPTZ NOT NULL, used_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS comm_instagram_oauth_expiry ON comm_instagram_oauth(expires_at);
CREATE TABLE IF NOT EXISTS comm_instagram_events (
  id UUID PRIMARY KEY, channel_id UUID NOT NULL REFERENCES comm_channels(id), event_key TEXT NOT NULL,
  payload JSONB NOT NULL, received_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(channel_id,event_key)
);
ALTER TABLE comm_messages ADD COLUMN IF NOT EXISTS next_attempt_at TIMESTAMPTZ;
ALTER TABLE comm_messages ADD COLUMN IF NOT EXISTS send_attempts INTEGER NOT NULL DEFAULT 0;
COMMIT;
