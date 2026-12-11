CREATE TABLE IF NOT EXISTS aln_business_leads (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  name VARCHAR(160) NOT NULL,
  contact_name VARCHAR(160) NOT NULL DEFAULT '',
  contact_phone VARCHAR(50) NOT NULL DEFAULT '',
  contact_email VARCHAR(160) NOT NULL DEFAULT '',
  market_id UUID,
  status VARCHAR(20) NOT NULL DEFAULT 'novo' CHECK(status IN ('novo','diagnostico','proposta','ganho','perdido')),
  monthly_contacts INTEGER NOT NULL DEFAULT 0,
  conversion_rate NUMERIC(6,2) NOT NULL DEFAULT 0.00,
  average_ticket NUMERIC(12,2) NOT NULL DEFAULT 0.00,
  diagnosis JSONB NOT NULL DEFAULT '{}',
  simulation JSONB NOT NULL DEFAULT '{}',
  notes TEXT NOT NULL DEFAULT '',
  revision INTEGER NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(id, owner_email),
  FOREIGN KEY(market_id, owner_email) REFERENCES aln_business_markets(id, owner_email) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS aln_business_leads_owner_idx ON aln_business_leads(owner_email, status);
CREATE INDEX IF NOT EXISTS aln_business_leads_market_idx ON aln_business_leads(owner_email, market_id);

DO $$ BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgname='aln_business_leads_audit') THEN
  CREATE TRIGGER aln_business_leads_audit AFTER INSERT OR UPDATE OR DELETE ON aln_business_leads FOR EACH ROW EXECUTE FUNCTION aln_business_growth_audit_fn();
 END IF;
END $$;
