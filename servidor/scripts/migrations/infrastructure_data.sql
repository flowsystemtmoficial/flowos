CREATE TABLE IF NOT EXISTS infra_data_connections (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), owner_email TEXT NOT NULL,
 infrastructure_id UUID NOT NULL, app TEXT NOT NULL CHECK(app='fitflow'), organization_id UUID NOT NULL,
 approved_by TEXT NOT NULL, organization_name TEXT NOT NULL, active BOOLEAN NOT NULL DEFAULT true,
 cursor JSONB NOT NULL DEFAULT '{}', datasets JSONB NOT NULL DEFAULT '{}',
 last_sync_at TIMESTAMPTZ, next_sync_at TIMESTAMPTZ NOT NULL DEFAULT now(), last_error TEXT,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(), UNIQUE(infrastructure_id,app),
 FOREIGN KEY(infrastructure_id,owner_email) REFERENCES aln_business_infrastructures(id,owner_email)
);
CREATE TABLE IF NOT EXISTS infra_data_requests (
 token_hash TEXT PRIMARY KEY, infrastructure_id UUID NOT NULL, owner_email TEXT NOT NULL,
 expires_at TIMESTAMPTZ NOT NULL DEFAULT now()+interval '15 minutes', used_at TIMESTAMPTZ,
 FOREIGN KEY(infrastructure_id,owner_email) REFERENCES aln_business_infrastructures(id,owner_email) ON DELETE CASCADE
);
CREATE TABLE IF NOT EXISTS infra_data_records (
 connection_id UUID NOT NULL REFERENCES infra_data_connections(id) ON DELETE CASCADE,
 dataset TEXT NOT NULL, source_id TEXT NOT NULL, data JSONB NOT NULL, digest TEXT NOT NULL,
 seen_run UUID NOT NULL, observed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 PRIMARY KEY(connection_id,dataset,source_id)
);
CREATE TABLE IF NOT EXISTS infra_data_events (
 id BIGSERIAL PRIMARY KEY, connection_id UUID NOT NULL REFERENCES infra_data_connections(id) ON DELETE CASCADE,
 dataset TEXT NOT NULL, source_id TEXT NOT NULL, kind TEXT NOT NULL CHECK(kind IN ('imported','changed','removed')),
 before_data JSONB, after_data JSONB, observed_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS infra_data_events_connection ON infra_data_events(connection_id,id DESC);
CREATE TABLE IF NOT EXISTS infra_business_memory (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), connection_id UUID NOT NULL REFERENCES infra_data_connections(id) ON DELETE CASCADE,
 title TEXT NOT NULL, content TEXT NOT NULL, evidence TEXT NOT NULL, approved_by TEXT NOT NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS infra_data_audit (
 id BIGSERIAL PRIMARY KEY, connection_id UUID REFERENCES infra_data_connections(id) ON DELETE SET NULL,
 actor TEXT NOT NULL, operation TEXT NOT NULL, details JSONB NOT NULL DEFAULT '{}',created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE infra_data_audit ADD COLUMN IF NOT EXISTS details JSONB NOT NULL DEFAULT '{}';
CREATE TABLE IF NOT EXISTS infra_data_worker_health (
 id INTEGER PRIMARY KEY CHECK(id=1), heartbeat_at TIMESTAMPTZ NOT NULL
);
