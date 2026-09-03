-- Restaura pagamentos de inscrição OPEM no histórico financeiro do CT John
-- para Francisco Eduardo da Silva e João Vitor.

BEGIN;

DO $$
DECLARE
  v_john_org UUID := '133cd55a-1590-4884-9dc6-f442e84d54aa';
  v_francisco_member UUID := '4284c8ce-0f7b-4a3b-8512-d1e8a198c577';
  v_joao_member UUID := '88e93eb5-9660-42b3-a191-18c12fb21869';
  v_francisco_reg UUID := 'f56bc752-aad0-48af-bdad-644615f309f5';
  v_joao_reg UUID := 'b101bc61-c52b-4dca-8997-6da223794578';
  v_amount INTEGER := 4000;
  v_francisco_payment UUID;
  v_joao_payment UUID;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM payments
    WHERE member_id = v_francisco_member
      AND organization_id = v_john_org
      AND type = 'event'
      AND notes ILIKE '%OPEN ITAPIPOCA%'
  ) THEN
    v_francisco_payment := gen_random_uuid();
    INSERT INTO payments (
      id, organization_id, member_id, reference_month, type,
      expected_amount, paid_amount, due_date, status, payment_method,
      paid_at, notes, created_at, updated_at
    ) VALUES (
      v_francisco_payment,
      v_john_org,
      v_francisco_member,
      '2026-08',
      'event',
      v_amount,
      v_amount,
      TIMESTAMPTZ '2026-08-28 18:06:05+00',
      'paid',
      'pix',
      TIMESTAMPTZ '2026-08-28 18:06:05+00',
      'Inscrição Evento: OPEN ITAPIPOCA — PRIMEIRO LOTE',
      TIMESTAMPTZ '2026-08-28 18:06:05+00',
      NOW()
    );

    UPDATE fit_event_registrations
    SET payment_id = v_francisco_payment,
        price_paid_cents = v_amount,
        updated_at = NOW()
    WHERE id = v_francisco_reg;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM payments
    WHERE member_id = v_joao_member
      AND organization_id = v_john_org
      AND type = 'event'
      AND notes ILIKE '%OPEN ITAPIPOCA%'
  ) THEN
    v_joao_payment := gen_random_uuid();
    INSERT INTO payments (
      id, organization_id, member_id, reference_month, type,
      expected_amount, paid_amount, due_date, status, payment_method,
      paid_at, notes, created_at, updated_at
    ) VALUES (
      v_joao_payment,
      v_john_org,
      v_joao_member,
      '2026-08',
      'event',
      v_amount,
      v_amount,
      TIMESTAMPTZ '2026-08-30 01:04:32+00',
      'paid',
      'pix',
      TIMESTAMPTZ '2026-08-30 01:04:32+00',
      'Inscrição Evento: OPEN ITAPIPOCA — PRIMEIRO LOTE',
      TIMESTAMPTZ '2026-08-30 01:04:32+00',
      NOW()
    );

    UPDATE fit_event_registrations
    SET payment_id = v_joao_payment,
        price_paid_cents = v_amount,
        updated_at = NOW()
    WHERE id = v_joao_reg;
  END IF;
END $$;

COMMIT;

SELECT m.name, m.email, p.type, p.status, p.expected_amount, p.paid_amount, p.notes, p.paid_at
FROM payments p
JOIN members m ON m.id = p.member_id
WHERE m.id IN (
  '4284c8ce-0f7b-4a3b-8512-d1e8a198c577',
  '88e93eb5-9660-42b3-a191-18c12fb21869'
)
ORDER BY m.name;
