-- Manuais da infra: o que sai da Marca (vendas, onboarding, suporte e jurídico). Uma linha por dono e infra.
CREATE TABLE IF NOT EXISTS aln_business_manuals (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  infrastructure_id UUID NOT NULL,
  sales_script TEXT NOT NULL DEFAULT '',
  onboarding_plan TEXT NOT NULL DEFAULT '',
  support_manual TEXT NOT NULL DEFAULT '',
  legal_checklist TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  FOREIGN KEY (infrastructure_id, owner_email) REFERENCES aln_business_infrastructures(id, owner_email) ON DELETE CASCADE,
  UNIQUE (owner_email, infrastructure_id)
);

-- Marca: palavras que só descrevem o serviço, à parte das que falam com o cliente (keywords).
ALTER TABLE aln_business_brands ADD COLUMN IF NOT EXISTS service_terms TEXT NOT NULL DEFAULT '';
