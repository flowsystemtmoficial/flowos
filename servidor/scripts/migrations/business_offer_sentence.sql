ALTER TABLE aln_business_offers ADD COLUMN IF NOT EXISTS one_sentence_offer JSONB NOT NULL DEFAULT '{}';
