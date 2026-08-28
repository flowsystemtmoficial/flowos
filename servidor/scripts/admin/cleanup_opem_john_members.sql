-- Remove membros OPEM duplicados que ficaram no CT do John (JOHNTOPTEAM).
-- Critérios: sem inscrição ativa apontando para eles E (duplicata na org OPEM OU email opem.*@import.local OU pagamento de evento OPEM)

BEGIN;

CREATE TEMP TABLE opem_john_cleanup AS
SELECT j.id AS member_id
FROM members j
WHERE j.organization_id = '133cd55a-1590-4884-9dc6-f442e84d54aa'
  AND NOT EXISTS (
    SELECT 1 FROM fit_event_registrations r WHERE r.student_id = j.id
  )
  AND (
    j.email LIKE 'opem.%@import.local'
    OR EXISTS (
      SELECT 1 FROM members o
      WHERE o.organization_id = '5c2a0102-2d0e-45d6-b110-c1e636d631c0'
        AND (
          (j.email IS NOT NULL AND TRIM(j.email) <> '' AND lower(j.email) = lower(o.email))
          OR ((j.email IS NULL OR TRIM(j.email) = '') AND j.name = o.name)
        )
    )
    OR EXISTS (
      SELECT 1 FROM payments p
      WHERE p.member_id = j.id
        AND (p.notes ILIKE '%OPEM%' OR p.type = 'event')
    )
  );

-- Remove pagamentos órfãos desses membros no CT do John
DELETE FROM payments p
USING opem_john_cleanup c
WHERE p.member_id = c.member_id;

-- Remove usuários locais do FitFlow vinculados a esses e-mails no CT do John
DELETE FROM users u
USING opem_john_cleanup c, members j
WHERE j.id = c.member_id
  AND lower(u.email) = lower(j.email)
  AND u.organization_id = '133cd55a-1590-4884-9dc6-f442e84d54aa'
  AND j.email IS NOT NULL
  AND TRIM(j.email) <> '';

-- Remove os membros duplicados
DELETE FROM members m
USING opem_john_cleanup c
WHERE m.id = c.member_id;

COMMIT;

-- Verificação
SELECT 'membros_restantes_john' AS label, COUNT(*)::text AS value
FROM members WHERE organization_id = '133cd55a-1590-4884-9dc6-f442e84d54aa'
UNION ALL
SELECT 'inscritos_opem_org', COUNT(*)::text
FROM fit_event_registrations r
JOIN members m ON r.student_id = m.id
WHERE r.event_id = '12ec2d08-1a55-4bb5-9b54-033c13f2438f'
  AND m.organization_id = '5c2a0102-2d0e-45d6-b110-c1e636d631c0';
