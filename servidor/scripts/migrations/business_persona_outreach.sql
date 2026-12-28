-- Persona: como chegar até ela (antes ficava solto em `notes`). Aditiva.
ALTER TABLE aln_business_personas ADD COLUMN IF NOT EXISTS triggers TEXT NOT NULL DEFAULT '';
ALTER TABLE aln_business_personas ADD COLUMN IF NOT EXISTS channels TEXT NOT NULL DEFAULT '';
ALTER TABLE aln_business_personas ADD COLUMN IF NOT EXISTS communication_care TEXT NOT NULL DEFAULT '';
-- Persona pertence a um nicho do mercado (id dentro de `niches_json`); vazio = sem vínculo.
ALTER TABLE aln_business_personas ADD COLUMN IF NOT EXISTS niche_id TEXT NOT NULL DEFAULT '';
