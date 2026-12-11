BEGIN;
CREATE TABLE IF NOT EXISTS comm_channels (
  id uuid PRIMARY KEY, app text NOT NULL, organization_id uuid NOT NULL,
  instance text NOT NULL UNIQUE, enabled boolean NOT NULL DEFAULT false,
  billing_enabled boolean NOT NULL DEFAULT false, state text NOT NULL DEFAULT 'disconnected',
  timezone text NOT NULL DEFAULT 'America/Sao_Paulo', public_info jsonb NOT NULL DEFAULT '{}',
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(app, organization_id), UNIQUE(id, app, organization_id)
);
CREATE TABLE IF NOT EXISTS comm_contacts (
  channel_id uuid NOT NULL REFERENCES comm_channels(id), remote_jid text NOT NULL,
  member_id uuid, consent_at timestamptz, consent_source text, consent_actor text,
  opted_out boolean NOT NULL DEFAULT false, PRIMARY KEY(channel_id, remote_jid)
);
CREATE TABLE IF NOT EXISTS comm_conversations (
  id uuid PRIMARY KEY, channel_id uuid NOT NULL REFERENCES comm_channels(id),
  remote_jid text NOT NULL, mode text NOT NULL DEFAULT 'automatic' CHECK(mode IN ('automatic','human')),
  pending_reason text, updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(channel_id, remote_jid), UNIQUE(id,channel_id)
);
CREATE TABLE IF NOT EXISTS comm_messages (
  id uuid PRIMARY KEY, channel_id uuid NOT NULL REFERENCES comm_channels(id), conversation_id uuid NOT NULL,
  provider_id text, direction text NOT NULL CHECK(direction IN ('in','out')),
  kind text NOT NULL DEFAULT 'text', body text NOT NULL DEFAULT '', status text NOT NULL DEFAULT 'received',
  source text NOT NULL DEFAULT 'whatsapp', dedupe_key text, payment_id uuid, stage text,
  created_at timestamptz NOT NULL DEFAULT now(), processed_at timestamptz,
  FOREIGN KEY(conversation_id,channel_id) REFERENCES comm_conversations(id,channel_id),
  UNIQUE(channel_id, provider_id), UNIQUE(channel_id,dedupe_key)
);
CREATE INDEX IF NOT EXISTS comm_messages_conversation_idx ON comm_messages(conversation_id,created_at);
CREATE INDEX IF NOT EXISTS comm_messages_pending_idx ON comm_messages(created_at) WHERE processed_at IS NULL;
CREATE TABLE IF NOT EXISTS comm_audit (
  id bigserial PRIMARY KEY, channel_id uuid REFERENCES comm_channels(id), actor text NOT NULL,
  action text NOT NULL, details jsonb NOT NULL DEFAULT '{}', created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS comm_digests (
  channel_id uuid REFERENCES comm_channels(id), day date NOT NULL, summary jsonb NOT NULL,
  notified_at timestamptz, PRIMARY KEY(channel_id,day)
);
CREATE TABLE IF NOT EXISTS comm_scheduler_runs (
  channel_id uuid REFERENCES comm_channels(id),day date NOT NULL,kind text NOT NULL,
  completed_at timestamptz NOT NULL DEFAULT now(),PRIMARY KEY(channel_id,day,kind)
);
CREATE TABLE IF NOT EXISTS ai_usage (
  id uuid PRIMARY KEY, channel_id uuid NOT NULL REFERENCES comm_channels(id),
  provider text NOT NULL DEFAULT 'gemini', model text NOT NULL, mode text NOT NULL DEFAULT 'demo',
  status text NOT NULL DEFAULT 'reserved', input_tokens integer NOT NULL DEFAULT 0,
  output_tokens integer NOT NULL DEFAULT 0, created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS comm_worker_health (
  id integer PRIMARY KEY CHECK(id=1), heartbeat_at timestamptz NOT NULL,
  metrics jsonb NOT NULL DEFAULT '{}'
);
CREATE TABLE IF NOT EXISTS comm_metrics (
  id bigserial PRIMARY KEY, created_at timestamptz NOT NULL DEFAULT now(), metrics jsonb NOT NULL
);
CREATE INDEX IF NOT EXISTS comm_metrics_created_idx ON comm_metrics(created_at);
ALTER TABLE comm_conversations ADD COLUMN IF NOT EXISTS app_identity jsonb NOT NULL DEFAULT '{}';
ALTER TABLE comm_conversations ADD COLUMN IF NOT EXISTS business_state jsonb NOT NULL DEFAULT '{}';
ALTER TABLE comm_conversations ADD COLUMN IF NOT EXISTS service_status text NOT NULL DEFAULT 'open';
ALTER TABLE comm_conversations ADD COLUMN IF NOT EXISTS service_summary text NOT NULL DEFAULT '';
ALTER TABLE comm_conversations ADD COLUMN IF NOT EXISTS assigned_to text;
ALTER TABLE comm_conversations ADD COLUMN IF NOT EXISTS followup_due_at timestamptz;
ALTER TABLE comm_channels ADD COLUMN IF NOT EXISTS ai_enabled boolean NOT NULL DEFAULT false;
UPDATE comm_conversations SET service_status='waiting_team',followup_due_at=coalesce(followup_due_at,now()+interval '4 hours') WHERE mode='human' AND service_status='open';
CREATE INDEX IF NOT EXISTS comm_conversations_followup_idx ON comm_conversations(channel_id,followup_due_at) WHERE service_status <> 'resolved';
CREATE TABLE IF NOT EXISTS comm_admin_access (
  channel_id uuid REFERENCES comm_channels(id) ON DELETE CASCADE,remote_jid text NOT NULL,actor text NOT NULL,
  code_hash text,salt text NOT NULL,code_expires_at timestamptz NOT NULL,attempts integer NOT NULL DEFAULT 0,
  authorized_until timestamptz,PRIMARY KEY(channel_id,remote_jid)
);
ALTER TABLE comm_messages ADD COLUMN IF NOT EXISTS media_reference jsonb;
ALTER TABLE comm_messages ADD COLUMN IF NOT EXISTS interactive jsonb;
ALTER TABLE comm_contacts ADD COLUMN IF NOT EXISTS billing_paused boolean NOT NULL DEFAULT false;
ALTER TABLE comm_messages ADD COLUMN IF NOT EXISTS media_id uuid;
CREATE TABLE IF NOT EXISTS comm_media (
  id uuid PRIMARY KEY,channel_id uuid NOT NULL REFERENCES comm_channels(id),mime text NOT NULL,
  filename text NOT NULL,bytes bytea NOT NULL,created_at timestamptz NOT NULL DEFAULT now(),UNIQUE(id,channel_id)
);
CREATE TABLE IF NOT EXISTS comm_payment_receipts (
  id uuid PRIMARY KEY,channel_id uuid NOT NULL REFERENCES comm_channels(id),conversation_id uuid NOT NULL,
  message_id uuid NOT NULL UNIQUE REFERENCES comm_messages(id),member_id uuid NOT NULL,payment_id uuid,
  media_id uuid,notified_at timestamptz,created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE comm_conversations ADD COLUMN IF NOT EXISTS departed boolean NOT NULL DEFAULT false;
CREATE TABLE IF NOT EXISTS comm_label_jobs (
  conversation_id uuid PRIMARY KEY,channel_id uuid NOT NULL REFERENCES comm_channels(id),desired boolean NOT NULL,
  status text NOT NULL DEFAULT 'pending',attempts integer NOT NULL DEFAULT 0,next_attempt_at timestamptz NOT NULL DEFAULT now(),
  provider_label_id text,submitted_at timestamptz,last_error text,
  FOREIGN KEY(conversation_id,channel_id) REFERENCES comm_conversations(id,channel_id)
);
CREATE INDEX IF NOT EXISTS comm_label_jobs_pending ON comm_label_jobs(channel_id,next_attempt_at) WHERE status='pending';
CREATE TABLE IF NOT EXISTS comm_payment_reviews (
  id uuid PRIMARY KEY,channel_id uuid NOT NULL REFERENCES comm_channels(id),conversation_id uuid NOT NULL,
  member_id uuid NOT NULL,claim_message_id uuid NOT NULL UNIQUE REFERENCES comm_messages(id),claim_text text NOT NULL,
  payment_ids uuid[] NOT NULL,status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','confirmed')),
  confirmed_by uuid,confirmed_at timestamptz,confirmed_payment_ids uuid[],created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY(conversation_id,channel_id) REFERENCES comm_conversations(id,channel_id)
);
CREATE INDEX IF NOT EXISTS comm_payment_reviews_pending ON comm_payment_reviews(channel_id) WHERE status='pending';
ALTER TABLE comm_payment_reviews DROP CONSTRAINT IF EXISTS comm_payment_reviews_status_check;
ALTER TABLE comm_payment_reviews ADD CONSTRAINT comm_payment_reviews_status_check CHECK(status IN ('pending','confirmed','rejected'));
CREATE TABLE IF NOT EXISTS comm_payment_promises (
  id uuid PRIMARY KEY,channel_id uuid NOT NULL REFERENCES comm_channels(id),conversation_id uuid NOT NULL,
  member_id uuid NOT NULL,payment_ids uuid[] NOT NULL,due_at timestamptz NOT NULL,request_key text NOT NULL,
  status text NOT NULL DEFAULT 'waiting' CHECK(status IN ('waiting','queued','asked','answered','paid','cancelled')),
  created_at timestamptz NOT NULL DEFAULT now(),UNIQUE(channel_id,request_key),UNIQUE(channel_id,member_id,due_at),
  FOREIGN KEY(conversation_id,channel_id) REFERENCES comm_conversations(id,channel_id)
);
CREATE INDEX IF NOT EXISTS comm_payment_promises_due ON comm_payment_promises(channel_id,due_at) WHERE status IN ('waiting','queued');
CREATE TABLE IF NOT EXISTS comm_admin_member_operations (
  id uuid PRIMARY KEY,channel_id uuid NOT NULL REFERENCES comm_channels(id),conversation_id uuid NOT NULL,
  actor_id uuid NOT NULL,action text NOT NULL CHECK(action IN ('create','inactivate')),request_key text NOT NULL,
  payload jsonb NOT NULL,status text NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','processing','completed','uncertain','cancelled')),
  member_id uuid,created_at timestamptz NOT NULL DEFAULT now(),updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(channel_id,request_key),FOREIGN KEY(conversation_id,channel_id) REFERENCES comm_conversations(id,channel_id)
);
CREATE TABLE IF NOT EXISTS comm_admin_whatsapp_numbers (
  id uuid PRIMARY KEY,channel_id uuid NOT NULL REFERENCES comm_channels(id),user_id uuid NOT NULL,
  phone text NOT NULL,phone_key text NOT NULL UNIQUE,label text NOT NULL DEFAULT '',created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS comm_admin_whatsapp_numbers_user ON comm_admin_whatsapp_numbers(channel_id,user_id);
ALTER TABLE comm_messages ADD COLUMN IF NOT EXISTS provider_jid text;
ALTER TABLE comm_messages ADD COLUMN IF NOT EXISTS display_body text;
ALTER TABLE comm_messages ADD COLUMN IF NOT EXISTS display_buttons jsonb;
ALTER TABLE comm_messages ADD COLUMN IF NOT EXISTS provider_timestamp timestamptz;
ALTER TABLE comm_conversations ADD COLUMN IF NOT EXISTS profile_picture_url text;
ALTER TABLE comm_conversations ADD COLUMN IF NOT EXISTS contact_name text;
ALTER TABLE comm_conversations ADD COLUMN IF NOT EXISTS merged_into uuid;
CREATE INDEX IF NOT EXISTS comm_conversations_merged ON comm_conversations(channel_id,merged_into) WHERE merged_into IS NOT NULL;
DO $$ BEGIN
  IF NOT EXISTS(SELECT 1 FROM pg_constraint WHERE conname='comm_conversation_merge_scope') THEN
    ALTER TABLE comm_conversations ADD CONSTRAINT comm_conversation_merge_scope FOREIGN KEY(merged_into,channel_id) REFERENCES comm_conversations(id,channel_id);
    ALTER TABLE comm_conversations ADD CONSTRAINT comm_conversation_merge_self CHECK(merged_into IS NULL OR merged_into<>id);
  END IF;
END $$;
CREATE TABLE IF NOT EXISTS comm_agent_runs (
  id uuid PRIMARY KEY,
  channel_id uuid NOT NULL REFERENCES comm_channels(id) ON DELETE CASCADE,
  agent_key text NOT NULL,
  run_key text NOT NULL,
  status text NOT NULL DEFAULT 'running' CHECK(status IN ('running','completed','failed','skipped')),
  context jsonb NOT NULL DEFAULT '{}',
  output text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  completed_at timestamptz,
  UNIQUE(channel_id,agent_key,run_key)
);
CREATE INDEX IF NOT EXISTS comm_agent_runs_channel_idx ON comm_agent_runs(channel_id,agent_key,created_at DESC);
COMMIT;
