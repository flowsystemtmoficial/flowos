CREATE UNIQUE INDEX IF NOT EXISTS aln_business_company_processes_identity ON aln_business_company_processes(id,owner_email,infrastructure_id);
CREATE TABLE IF NOT EXISTS aln_business_opportunities (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),owner_email VARCHAR(255) NOT NULL,infrastructure_id UUID NOT NULL,
 source_process_id UUID,origin_key TEXT,source_snapshot JSONB NOT NULL DEFAULT '{}',title VARCHAR(160) NOT NULL,
 state VARCHAR(20) NOT NULL DEFAULT 'rascunho' CHECK(state IN ('rascunho','avaliada','planejada','em_teste','em_execucao','concluida','adiada')),
 scores JSONB NOT NULL DEFAULT '{}',details JSONB NOT NULL DEFAULT '{}',due_date DATE,
 revision INTEGER NOT NULL DEFAULT 1,created_at TIMESTAMPTZ NOT NULL DEFAULT now(),updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 UNIQUE(owner_email,infrastructure_id,origin_key),
 FOREIGN KEY(infrastructure_id,owner_email) REFERENCES aln_business_infrastructures(id,owner_email) ON DELETE RESTRICT,
 FOREIGN KEY(source_process_id,owner_email,infrastructure_id) REFERENCES aln_business_company_processes(id,owner_email,infrastructure_id) ON DELETE RESTRICT
);
CREATE INDEX IF NOT EXISTS aln_business_opportunities_owner ON aln_business_opportunities(owner_email,infrastructure_id);
DO $$ BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgname='aln_business_opportunities_audit') THEN
  CREATE TRIGGER aln_business_opportunities_audit AFTER INSERT OR UPDATE OR DELETE ON aln_business_opportunities FOR EACH ROW EXECUTE FUNCTION aln_business_growth_audit_fn();
 END IF;
END $$;
