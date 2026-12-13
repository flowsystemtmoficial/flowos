-- Banco de Módulos do ImobGrowth: entregáveis, imagem de capa e vínculo com o produto.
-- Aditiva e idempotente: compatível com o código anterior.
ALTER TABLE aln_business_modules ADD COLUMN IF NOT EXISTS deliverables TEXT[] NOT NULL DEFAULT '{}';
ALTER TABLE aln_business_modules ADD COLUMN IF NOT EXISTS cover_url TEXT NOT NULL DEFAULT '';
ALTER TABLE aln_business_modules ADD COLUMN IF NOT EXISTS product VARCHAR(40) NOT NULL DEFAULT 'imobgrowth';
UPDATE aln_business_modules SET product = 'imobgrowth' WHERE product IS DISTINCT FROM 'imobgrowth';
-- Módulo ativo/inativo (aditiva: módulos existentes continuam ativos).
ALTER TABLE aln_business_modules ADD COLUMN IF NOT EXISTS status VARCHAR(20) NOT NULL DEFAULT 'ativo';
