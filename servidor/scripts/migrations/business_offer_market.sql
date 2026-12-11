ALTER TABLE aln_business_offers ADD COLUMN IF NOT EXISTS market_id UUID;
CREATE INDEX IF NOT EXISTS idx_aln_business_offers_market ON aln_business_offers(market_id, owner_email);
