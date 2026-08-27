import { NextResponse } from 'next/server';
import { fitflowPool } from '../../../lib/db_external';

export async function POST(req: Request) {
  try {
    const { nome, email, telefone, academia, faixa, modalidade, peso, observacoes } = await req.json();

    if (!nome || !email) {
      return NextResponse.json(
        { success: false, error: 'Nome e E-mail são obrigatórios.' },
        { status: 400 }
      );
    }

    // 1. Resolver o evento "OPEM ITAPIPOCA"
    let eventRes = await fitflowPool.query(
      `SELECT id, organization_id FROM fit_events WHERE title ILIKE '%OPEM ITAPIPOCA%' LIMIT 1`
    );

    let eventId: string;
    let orgId: string;

    if (eventRes.rows.length === 0) {
      console.log('[API Next.js] Evento OPEM ITAPIPOCA não encontrado. Buscando organização para criar evento de teste...');
      // Busca a primeira organização disponível no banco para testes locais
      const orgRes = await fitflowPool.query(`SELECT id FROM organizations LIMIT 1`);
      if (orgRes.rows.length === 0) {
        return NextResponse.json(
          { success: false, error: 'Nenhuma organização cadastrada no FitFlow.' },
          { status: 500 }
        );
      }
      orgId = orgRes.rows[0].id;

      // Cria um evento fictício "OPEM ITAPIPOCA" para testes
      const newEventRes = await fitflowPool.query(
        `INSERT INTO fit_events 
         (id, organization_id, title, type, visibility, starts_at, price_cents, requires_approval, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, 'OPEM ITAPIPOCA 2026', 'tournament', 'public', $2, 4500, false, NOW(), NOW())
         RETURNING id, organization_id`,
        [orgId, Date.now() + 90 * 24 * 60 * 60 * 1000] // +90 dias
      );
      eventId = newEventRes.rows[0].id;
      console.log(`[API Next.js] ✅ Evento de testes OPEM ITAPIPOCA criado com ID: ${eventId}`);
    } else {
      eventId = eventRes.rows[0].id;
      orgId = eventRes.rows[0].organization_id;
    }

    // 2. Buscar ou criar o aluno (membro) na organização
    let memberRes = await fitflowPool.query(
      `SELECT id FROM members WHERE email = $1 AND organization_id = $2 LIMIT 1`,
      [email, orgId]
    );

    let studentId: string;

    if (memberRes.rows.length === 0) {
      console.log(`[API Next.js] Criando novo aluno para o e-mail: ${email}`);
      const newMemberRes = await fitflowPool.query(
        `INSERT INTO members 
         (id, organization_id, name, email, phone, whatsapp, enrollment_date, status, roles, modalities, payment_status, final_amount, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $4, NOW(), 'active', $5, '[]', 'paid', 0, NOW(), NOW())
         RETURNING id`,
        [orgId, nome, email, telefone || null, ['student']]
      );
      studentId = newMemberRes.rows[0].id;
    } else {
      studentId = memberRes.rows[0].id;
      // Atualiza o nome e o telefone se houver alteração
      await fitflowPool.query(
        `UPDATE members SET name = $1, phone = COALESCE($2, phone), whatsapp = COALESCE($2, whatsapp), updated_at = NOW() WHERE id = $3`,
        [nome, telefone || null, studentId]
      );
    }

    // 3. Registrar a inscrição em fit_event_registrations
    const regRes = await fitflowPool.query(
      `INSERT INTO fit_event_registrations 
       (id, event_id, student_id, status, belt, academy, weight, modality, notes, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, 'pending', $3, $4, $5, $6, $7, NOW(), NOW())
       ON CONFLICT (event_id, student_id) 
       DO UPDATE SET 
         belt = EXCLUDED.belt, 
         academy = EXCLUDED.academy, 
         weight = EXCLUDED.weight, 
         modality = EXCLUDED.modality, 
         notes = EXCLUDED.notes, 
         updated_at = NOW()
       RETURNING id`,
      [eventId, studentId, faixa || null, academia || null, peso || null, modalidade || null, observacoes || null]
    );

    console.log(`[API Next.js] ✅ Atleta ${nome} inscrito com sucesso no evento ${eventId}`);

    return NextResponse.json({
      success: true,
      registrationId: regRes.rows[0].id,
      eventId,
      studentId
    });

  } catch (err: any) {
    console.error('[API Next.js] Erro ao registrar atleta:', err);
    return NextResponse.json(
      { success: false, error: err.message || 'Erro interno do servidor' },
      { status: 500 }
    );
  }
}
