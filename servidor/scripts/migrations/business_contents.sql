CREATE TABLE IF NOT EXISTS aln_business_contents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  title VARCHAR(255) NOT NULL,
  objective TEXT NOT NULL DEFAULT '',
  visual_idea TEXT NOT NULL DEFAULT '',
  ready_text TEXT NOT NULL DEFAULT '',
  call_to_action TEXT NOT NULL DEFAULT '',
  status VARCHAR(40) NOT NULL DEFAULT 'a_fazer',
  content_type VARCHAR(40) NOT NULL DEFAULT 'imagem',
  attachments_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  revision INTEGER NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_aln_business_contents_owner ON aln_business_contents (owner_email);
CREATE INDEX IF NOT EXISTS idx_aln_business_contents_status ON aln_business_contents (owner_email, status);

