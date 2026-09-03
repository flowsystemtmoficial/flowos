-- Migra inscritos externos do OPEM do CT do John para a organização OPEM ITAPIPOCA.
-- Executar com cuidado em produção.

DO $$
DECLARE
  v_event_id UUID;
  v_john_org UUID;
  v_opem_org UUID;
  rec RECORD;
  v_new_member_id UUID;
BEGIN
  SELECT id INTO v_event_id FROM fit_events WHERE title ILIKE '%OPEN ITAPIPOCA%' OR title ILIKE '%OPEM ITAPIPOCA%' LIMIT 1;
  SELECT id INTO v_john_org FROM organizations WHERE subdomain = 'ctjhowntopteam' LIMIT 1;
  SELECT id INTO v_opem_org FROM organizations WHERE slug = 'opemitapipoca' LIMIT 1;

  IF v_event_id IS NULL OR v_opem_org IS NULL THEN
    RAISE EXCEPTION 'Evento OPEM ou organização opemitapipoca não encontrados';
  END IF;

  FOR rec IN
    SELECT r.id AS reg_id, m.id AS old_member_id, m.name, m.email, m.phone, m.whatsapp, m.photo_url
    FROM fit_event_registrations r
    JOIN members m ON r.student_id = m.id
    WHERE r.event_id = v_event_id
      AND m.organization_id = v_john_org
  LOOP
    v_new_member_id := NULL;

    IF rec.email IS NOT NULL AND TRIM(rec.email) <> '' THEN
      SELECT id INTO v_new_member_id
      FROM members
      WHERE lower(email) = lower(rec.email) AND organization_id = v_opem_org
      LIMIT 1;
    ELSE
      SELECT id INTO v_new_member_id
      FROM members
      WHERE organization_id = v_opem_org
        AND name = rec.name
        AND (email IS NULL OR TRIM(email) = '')
      LIMIT 1;
    END IF;

    IF v_new_member_id IS NULL THEN
      v_new_member_id := gen_random_uuid();
      INSERT INTO members (
        id, organization_id, name, email, phone, whatsapp, enrollment_date,
        status, roles, modalities, payment_status, final_amount, photo_url, created_at, updated_at
      ) VALUES (
        v_new_member_id, v_opem_org, rec.name, rec.email, rec.phone, rec.whatsapp,
        NOW(), 'active', ARRAY['student']::text[], '[]', 'paid', 0, rec.photo_url, NOW(), NOW()
      );
    END IF;

    UPDATE fit_event_registrations
    SET student_id = v_new_member_id, updated_at = NOW()
    WHERE id = rec.reg_id;
  END LOOP;
END $$;
