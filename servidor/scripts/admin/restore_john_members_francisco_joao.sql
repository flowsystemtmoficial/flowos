-- Restaura membros do CT John que foram removidos na limpeza OPEM,
-- mantendo as inscrições do evento na organização OPEM ITAPIPOCA.

BEGIN;

INSERT INTO members (
  id,
  organization_id,
  name,
  email,
  phone,
  whatsapp,
  enrollment_date,
  status,
  roles,
  modalities,
  payment_status,
  final_amount,
  photo_url,
  birth_date,
  created_at,
  updated_at
)
SELECT
  gen_random_uuid(),
  '133cd55a-1590-4884-9dc6-f442e84d54aa'::uuid,
  o.name,
  o.email,
  o.phone,
  o.whatsapp,
  COALESCE(o.enrollment_date, NOW()),
  'active',
  ARRAY['student']::text[],
  CASE
    WHEN o.modalities IS NULL THEN '[]'::jsonb
    WHEN jsonb_typeof(o.modalities::jsonb) IS NOT NULL THEN o.modalities::jsonb
    ELSE '[]'::jsonb
  END,
  COALESCE(o.payment_status, 'paid'),
  COALESCE(o.final_amount, 0),
  o.photo_url,
  o.birth_date,
  NOW(),
  NOW()
FROM members o
WHERE o.id IN (
  'd3f65cb8-316d-4e40-aa99-0293c729083d',
  '38e98554-f709-407f-a5dd-4b31c3b972b6'
)
AND NOT EXISTS (
  SELECT 1
  FROM members j
  WHERE j.organization_id = '133cd55a-1590-4884-9dc6-f442e84d54aa'::uuid
    AND lower(j.email) = lower(o.email)
);

COMMIT;

SELECT j.id, j.name, j.email, o.subdomain
FROM members j
JOIN organizations o ON o.id = j.organization_id
WHERE j.organization_id = '133cd55a-1590-4884-9dc6-f442e84d54aa'::uuid
  AND lower(j.email) IN ('eduardo20070023@gmail.com', 'jo4140996@gmail.com')
ORDER BY j.name;
