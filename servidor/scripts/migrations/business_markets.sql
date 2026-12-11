CREATE TABLE IF NOT EXISTS aln_business_markets (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),owner_email VARCHAR(255) NOT NULL,name VARCHAR(160) NOT NULL,
 details JSONB NOT NULL DEFAULT '{}',status VARCHAR(12) NOT NULL DEFAULT 'ativo' CHECK(status IN ('ativo','arquivado')),
 revision INTEGER NOT NULL DEFAULT 1,created_at TIMESTAMPTZ NOT NULL DEFAULT now(),updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),UNIQUE(id,owner_email)
);
CREATE UNIQUE INDEX IF NOT EXISTS aln_business_markets_name ON aln_business_markets(owner_email,lower(trim(name)));
CREATE TABLE IF NOT EXISTS aln_business_market_links (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),owner_email VARCHAR(255) NOT NULL,infrastructure_id UUID NOT NULL,market_id UUID NOT NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),UNIQUE(owner_email,infrastructure_id,market_id),
 FOREIGN KEY(infrastructure_id,owner_email) REFERENCES aln_business_infrastructures(id,owner_email) ON DELETE CASCADE,
 FOREIGN KEY(market_id,owner_email) REFERENCES aln_business_markets(id,owner_email) ON DELETE RESTRICT
);
CREATE INDEX IF NOT EXISTS aln_business_market_links_owner ON aln_business_market_links(owner_email,infrastructure_id);
DO $$ DECLARE t TEXT; BEGIN
 FOREACH t IN ARRAY ARRAY['aln_business_markets','aln_business_market_links'] LOOP
  IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgname=t||'_audit') THEN
   EXECUTE format('CREATE TRIGGER %I AFTER INSERT OR UPDATE OR DELETE ON %I FOR EACH ROW EXECUTE FUNCTION aln_business_growth_audit_fn()',t||'_audit',t);
  END IF;
 END LOOP;
END $$;
