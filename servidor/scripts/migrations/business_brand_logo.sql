-- Adiciona coluna logo_url para diretrizes de marca (identidade visual)
ALTER TABLE aln_business_brands ADD COLUMN IF NOT EXISTS logo_url TEXT NOT NULL DEFAULT '';
