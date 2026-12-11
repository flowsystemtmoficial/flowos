ALTER TABLE aln_business_company_maps ADD COLUMN IF NOT EXISTS lead_id UUID;

DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'aln_business_company_maps_lead_fk'
  ) THEN
    ALTER TABLE aln_business_company_maps
    ADD CONSTRAINT aln_business_company_maps_lead_fk
    FOREIGN KEY (lead_id, owner_email) REFERENCES aln_business_leads(id, owner_email) ON DELETE CASCADE;
  END IF;
END $$;

CREATE UNIQUE INDEX IF NOT EXISTS aln_business_company_maps_lead ON aln_business_company_maps(lead_id, owner_email) WHERE lead_id IS NOT NULL;

ALTER TABLE aln_business_company_processes ADD COLUMN IF NOT EXISTS lead_id UUID;

DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'aln_business_company_processes_lead_fk'
  ) THEN
    ALTER TABLE aln_business_company_processes
    ADD CONSTRAINT aln_business_company_processes_lead_fk
    FOREIGN KEY (lead_id, owner_email) REFERENCES aln_business_leads(id, owner_email) ON DELETE CASCADE;
  END IF;
END $$;

CREATE UNIQUE INDEX IF NOT EXISTS aln_business_company_processes_lead_act ON aln_business_company_processes(lead_id, owner_email, activity_id) WHERE lead_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS aln_business_company_processes_lead_idx ON aln_business_company_processes(owner_email, lead_id);
