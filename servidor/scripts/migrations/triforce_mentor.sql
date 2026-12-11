CREATE TABLE IF NOT EXISTS tri_mentor_sessions (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), owner_email TEXT NOT NULL,title TEXT NOT NULL,
 focus TEXT NOT NULL DEFAULT 'geral',created_at TIMESTAMPTZ NOT NULL DEFAULT now(),updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 UNIQUE(id,owner_email)
);
CREATE INDEX IF NOT EXISTS tri_mentor_sessions_owner ON tri_mentor_sessions(owner_email,updated_at DESC);
CREATE TABLE IF NOT EXISTS tri_mentor_requests (
 id UUID PRIMARY KEY,owner_email TEXT NOT NULL,session_id UUID REFERENCES tri_mentor_sessions(id) ON DELETE SET NULL,
 status TEXT NOT NULL CHECK(status IN ('pending','success','failed','uncertain')),
 model TEXT NOT NULL,prompt_version TEXT NOT NULL DEFAULT 'triforce-mentor-v1',input_tokens INTEGER NOT NULL DEFAULT 0,output_tokens INTEGER NOT NULL DEFAULT 0,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),completed_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS tri_mentor_requests_owner ON tri_mentor_requests(owner_email,created_at);
CREATE TABLE IF NOT EXISTS tri_mentor_messages (
 id BIGSERIAL PRIMARY KEY,session_id UUID NOT NULL,owner_email TEXT NOT NULL,request_id UUID NOT NULL REFERENCES tri_mentor_requests(id),
 role TEXT NOT NULL CHECK(role IN ('user','assistant')),body TEXT NOT NULL,sources JSONB NOT NULL DEFAULT '[]',coverage JSONB NOT NULL DEFAULT '[]',
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),UNIQUE(request_id,role),
 FOREIGN KEY(session_id,owner_email) REFERENCES tri_mentor_sessions(id,owner_email) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS tri_mentor_messages_session ON tri_mentor_messages(session_id,id);
ALTER TABLE tri_mentor_messages ADD COLUMN IF NOT EXISTS research JSONB;
ALTER TABLE tri_mentor_requests ADD COLUMN IF NOT EXISTS research_requested BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE tri_mentor_requests ADD COLUMN IF NOT EXISTS search_queries INTEGER NOT NULL DEFAULT 0;
CREATE INDEX IF NOT EXISTS tri_mentor_research_retention ON tri_mentor_messages(created_at) WHERE research IS NOT NULL;
