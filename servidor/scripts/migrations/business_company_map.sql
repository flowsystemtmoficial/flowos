CREATE TABLE IF NOT EXISTS aln_business_company_maps (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),owner_email VARCHAR(255) NOT NULL,infrastructure_id UUID NOT NULL,
 profile JSONB NOT NULL DEFAULT '{}',value_flow JSONB NOT NULL DEFAULT '{}',revision INTEGER NOT NULL DEFAULT 1,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 UNIQUE(infrastructure_id,owner_email),
 FOREIGN KEY(infrastructure_id,owner_email) REFERENCES aln_business_infrastructures(id,owner_email) ON DELETE RESTRICT
);
CREATE TABLE IF NOT EXISTS aln_business_company_processes (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),owner_email VARCHAR(255) NOT NULL,infrastructure_id UUID NOT NULL,
 area_id VARCHAR(30) NOT NULL,activity_id VARCHAR(80) NOT NULL,name VARCHAR(160) NOT NULL,
 applicability VARCHAR(20) NOT NULL DEFAULT 'avaliar' CHECK(applicability IN ('avaliar','aplica','nao_aplica')),
 maturity VARCHAR(20) NOT NULL DEFAULT 'desconhecida' CHECK(maturity IN ('desconhecida','manual','padronizada','automatizada')),
 priority VARCHAR(12) NOT NULL DEFAULT 'media' CHECK(priority IN ('baixa','media','alta')),
 details JSONB NOT NULL DEFAULT '{}',revision INTEGER NOT NULL DEFAULT 1,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 UNIQUE(infrastructure_id,owner_email,activity_id),
 FOREIGN KEY(infrastructure_id,owner_email) REFERENCES aln_business_infrastructures(id,owner_email) ON DELETE RESTRICT
);
CREATE INDEX IF NOT EXISTS aln_business_company_processes_owner ON aln_business_company_processes(owner_email,infrastructure_id);
DO $$ DECLARE t TEXT; BEGIN
 FOREACH t IN ARRAY ARRAY['aln_business_company_maps','aln_business_company_processes'] LOOP
  IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgname=t||'_audit') THEN
   EXECUTE format('CREATE TRIGGER %I AFTER INSERT OR UPDATE OR DELETE ON %I FOR EACH ROW EXECUTE FUNCTION aln_business_growth_audit_fn()',t||'_audit',t);
  END IF;
 END LOOP;
END $$;

