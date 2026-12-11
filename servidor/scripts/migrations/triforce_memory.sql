CREATE TABLE IF NOT EXISTS tri_memory_entries (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),owner_email TEXT NOT NULL,title VARCHAR(160) NOT NULL,body TEXT NOT NULL,
 category VARCHAR(30) NOT NULL,scope VARCHAR(30) NOT NULL DEFAULT 'geral',priority VARCHAR(12) NOT NULL DEFAULT 'normal',
 tags TEXT[] NOT NULL DEFAULT '{}',source TEXT NOT NULL DEFAULT '',pinned BOOLEAN NOT NULL DEFAULT false,
 use_in_mentor BOOLEAN NOT NULL DEFAULT true,revision INTEGER NOT NULL DEFAULT 1,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS tri_memory_entries_owner ON tri_memory_entries(owner_email,updated_at DESC);
ALTER TABLE tri_memory_entries ADD COLUMN IF NOT EXISTS embedding JSONB;
