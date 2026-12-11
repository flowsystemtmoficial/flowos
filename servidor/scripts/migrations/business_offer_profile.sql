ALTER TABLE aln_business_offers ADD COLUMN IF NOT EXISTS category TEXT NOT NULL DEFAULT 'Oferta';
ALTER TABLE aln_business_offers ADD COLUMN IF NOT EXISTS description TEXT NOT NULL DEFAULT '';
ALTER TABLE aln_business_offers ADD COLUMN IF NOT EXISTS expanded_promise TEXT NOT NULL DEFAULT '';
ALTER TABLE aln_business_offers ADD COLUMN IF NOT EXISTS positioning VARCHAR(1000) NOT NULL DEFAULT '';
ALTER TABLE aln_business_offers ADD COLUMN IF NOT EXISTS personality VARCHAR(1000) NOT NULL DEFAULT '';
ALTER TABLE aln_business_offers ADD COLUMN IF NOT EXISTS plans JSONB NOT NULL DEFAULT '[]'::jsonb;
ALTER TABLE aln_business_offers ALTER COLUMN category TYPE TEXT;
UPDATE aln_business_offers SET category='Oferta' WHERE category IS NULL OR category='';

CREATE TABLE IF NOT EXISTS aln_business_offer_plans (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  offer_id UUID NOT NULL,
  name VARCHAR(120) NOT NULL,
  model VARCHAR(3) NOT NULL DEFAULT 'DIY' CHECK (model IN ('DIY','DWY','DFY')),
  headline VARCHAR(255) NOT NULL DEFAULT '',
  bullets TEXT[] NOT NULL DEFAULT '{}',
  setup_price NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (setup_price >= 0),
  monthly_price NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (monthly_price >= 0),
  order_index INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  FOREIGN KEY (offer_id, owner_email) REFERENCES aln_business_offers(id, owner_email) ON DELETE CASCADE,
  UNIQUE (id, owner_email)
);
CREATE INDEX IF NOT EXISTS idx_aln_business_offer_plans_offer ON aln_business_offer_plans(offer_id, owner_email, order_index);

-- Migra planos que já estavam gravados no JSONB para a entidade relacional.
WITH legacy AS (
  SELECT o.id AS offer_id, o.owner_email, item.plan, item.ord::int - 1 AS order_index
  FROM aln_business_offers o
  CROSS JOIN LATERAL jsonb_array_elements(
    CASE WHEN jsonb_typeof(o.plans) = 'array' THEN o.plans ELSE '[]'::jsonb END
  ) WITH ORDINALITY AS item(plan, ord)
)
INSERT INTO aln_business_offer_plans
  (owner_email, offer_id, name, model, headline, bullets, setup_price, monthly_price, order_index)
SELECT
  l.owner_email,
  l.offer_id,
  COALESCE(NULLIF(l.plan->>'name', ''), 'Plano ' || (l.order_index + 1)::text),
  CASE WHEN upper(COALESCE(l.plan->>'model', 'DIY')) IN ('DIY','DWY','DFY') THEN upper(l.plan->>'model') ELSE 'DIY' END,
  COALESCE(l.plan->>'headline', ''),
  CASE WHEN jsonb_typeof(l.plan->'bullets') = 'array' THEN ARRAY(SELECT jsonb_array_elements_text(l.plan->'bullets')) ELSE '{}' END,
  CASE WHEN COALESCE(l.plan->>'setup_price', '') ~ '^[0-9]+(\.[0-9]+)?$' THEN (l.plan->>'setup_price')::numeric ELSE 0 END,
  CASE WHEN COALESCE(l.plan->>'monthly_price', '') ~ '^[0-9]+(\.[0-9]+)?$' THEN (l.plan->>'monthly_price')::numeric ELSE 0 END,
  l.order_index
FROM legacy l
WHERE NOT EXISTS (
  SELECT 1 FROM aln_business_offer_plans p
  WHERE p.offer_id = l.offer_id AND p.owner_email = l.owner_email AND p.order_index = l.order_index
);
