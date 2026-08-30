import { fitflowPool } from '../db_fitflow.js';
import {
  groupRegistrationsByDivision,
  buildDivisionLabel,
  isRegistrationEligible,
} from './opem_divisions.js';
import { generateSingleElimBracket, setMatchWinner } from './bracket_engine.js';

export async function ensureBracketTable() {
  await fitflowPool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"');
  await fitflowPool.query(`
    CREATE TABLE IF NOT EXISTS fit_event_brackets (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      event_id UUID NOT NULL REFERENCES fit_events(id) ON DELETE CASCADE,
      division_key VARCHAR(200) NOT NULL,
      division_label VARCHAR(200) NOT NULL,
      bracket_json JSONB NOT NULL,
      generated_at TIMESTAMPTZ DEFAULT NOW(),
      updated_at TIMESTAMPTZ DEFAULT NOW(),
      UNIQUE (event_id, division_key)
    )
  `);
}

ensureBracketTable().catch((err) => {
  console.error('[FitFlow Server] Erro ao criar tabela fit_event_brackets:', err.message);
});

export async function fetchEventRegistrationsRaw(eventId) {
  const result = await fitflowPool.query(
    `SELECT r.id as reg_id, r.status, r.belt, r.academy, r.weight, r.modality, r.notes,
            r.price_paid_cents, r.payment_id,
            p.status as payment_status,
            m.id as member_id, m.name, m.email, m.birth_date, m.photo_url
     FROM fit_event_registrations r
     JOIN members m ON r.student_id = m.id
     LEFT JOIN payments p ON r.payment_id = p.id
     WHERE r.event_id = $1
     ORDER BY m.name ASC`,
    [eventId]
  );
  return result.rows;
}

export async function assertEventAccess(eventId, organizationId) {
  const evCheck = await fitflowPool.query(
    'SELECT id, title, starts_at FROM fit_events WHERE id = $1 AND organization_id = $2 LIMIT 1',
    [eventId, organizationId]
  );
  if (evCheck.rows.length === 0) throw new Error('Evento não encontrado.');
  return evCheck.rows[0];
}

export async function listBracketDivisionsForEvent(eventId) {
  const rows = await fetchEventRegistrationsRaw(eventId);
  const eligible = rows.filter(isRegistrationEligible);
  const groups = groupRegistrationsByDivision(eligible);

  const bracketRes = await fitflowPool.query(
    'SELECT division_key, division_label, generated_at FROM fit_event_brackets WHERE event_id = $1',
    [eventId]
  );
  const bracketMap = new Map(bracketRes.rows.map((r) => [r.division_key, r]));

  return groups.map((group) => {
    const saved = bracketMap.get(group.divisionKey);
    const count = group.registrations.length;
    let status = 'pending';
    if (count < 2) status = 'insufficient';
    else if (saved) status = 'generated';

    return {
      divisionKey: group.divisionKey,
      divisionLabel: group.divisionLabel,
      athleteCount: count,
      status,
      generatedAt: saved?.generated_at ? new Date(saved.generated_at).getTime() : null,
      registrationIds: group.registrations.map((r) => r.reg_id),
      athletes: group.registrations.map((r) => ({
        registrationId: r.reg_id,
        name: r.name,
        belt: r.belt || '',
        academy: r.academy || '',
        weight: r.weight || '',
        modality: r.modality || '',
        photoUrl: r.photo_url || null,
      })),
    };
  });
}

export async function getBracketForDivision(eventId, divisionKey) {
  const result = await fitflowPool.query(
    `SELECT id, division_key, division_label, bracket_json, generated_at, updated_at
     FROM fit_event_brackets
     WHERE event_id = $1 AND division_key = $2
     LIMIT 1`,
    [eventId, divisionKey]
  );
  if (result.rows.length === 0) return null;
  const row = result.rows[0];
  return {
    id: row.id,
    divisionKey: row.division_key,
    divisionLabel: row.division_label,
    bracket: row.bracket_json,
    generatedAt: row.generated_at ? new Date(row.generated_at).getTime() : null,
    updatedAt: row.updated_at ? new Date(row.updated_at).getTime() : null,
  };
}

export async function generateBracketForDivision(eventId, divisionKey) {
  const rows = await fetchEventRegistrationsRaw(eventId);
  const eligible = rows.filter(isRegistrationEligible);
  const groups = groupRegistrationsByDivision(eligible);
  const group = groups.find((g) => g.divisionKey === divisionKey);
  if (!group) throw new Error('Divisão não encontrada ou sem atletas elegíveis.');
  if (group.registrations.length < 2) {
    throw new Error('Divisão com menos de 2 atletas. Mescle manualmente antes de gerar.');
  }

  const registrationIds = group.registrations.map((r) => r.reg_id);
  const bracket = generateSingleElimBracket(registrationIds);
  const divisionLabel = group.divisionLabel || buildDivisionLabel(divisionKey);

  await fitflowPool.query(
    `INSERT INTO fit_event_brackets (event_id, division_key, division_label, bracket_json, generated_at, updated_at)
     VALUES ($1, $2, $3, $4, NOW(), NOW())
     ON CONFLICT (event_id, division_key)
     DO UPDATE SET division_label = EXCLUDED.division_label,
                   bracket_json = EXCLUDED.bracket_json,
                   generated_at = NOW(),
                   updated_at = NOW()`,
    [eventId, divisionKey, divisionLabel, JSON.stringify(bracket)]
  );

  return getBracketForDivision(eventId, divisionKey);
}

export async function generateAllBracketsForEvent(eventId) {
  const divisions = await listBracketDivisionsForEvent(eventId);
  const generated = [];
  const skipped = [];

  for (const division of divisions) {
    if (division.athleteCount < 2) {
      skipped.push({ divisionKey: division.divisionKey, reason: 'Menos de 2 atletas' });
      continue;
    }
    try {
      const bracket = await generateBracketForDivision(eventId, division.divisionKey);
      generated.push(bracket);
    } catch (err) {
      skipped.push({ divisionKey: division.divisionKey, reason: err.message });
    }
  }

  return { generated: generated.length, skipped };
}

export async function deleteBracketForDivision(eventId, divisionKey) {
  const result = await fitflowPool.query(
    `DELETE FROM fit_event_brackets
     WHERE event_id = $1 AND division_key = $2
     RETURNING id`,
    [eventId, divisionKey]
  );
  if (result.rowCount === 0) throw new Error('Chaveamento não encontrado para esta divisão.');
  return { success: true, divisionKey };
}

export async function deleteAllBracketsForEvent(eventId) {
  const result = await fitflowPool.query(
    'DELETE FROM fit_event_brackets WHERE event_id = $1 RETURNING id',
    [eventId]
  );
  return { success: true, deletedCount: result.rowCount };
}

export async function setBracketMatchResult(eventId, divisionKey, matchId, winnerId) {
  const existing = await getBracketForDivision(eventId, divisionKey);
  if (!existing) throw new Error('Chaveamento não encontrado para esta divisão.');

  const updated = setMatchWinner(existing.bracket, matchId, winnerId || undefined);
  await fitflowPool.query(
    `UPDATE fit_event_brackets
     SET bracket_json = $1, updated_at = NOW()
     WHERE event_id = $2 AND division_key = $3`,
    [JSON.stringify(updated), eventId, divisionKey]
  );

  return getBracketForDivision(eventId, divisionKey);
}

function mapRegistrationLookup(rows) {
  const map = new Map();
  for (const r of rows) {
    map.set(r.reg_id, {
      registrationId: r.reg_id,
      name: r.name,
      belt: r.belt || '',
      academy: r.academy || '',
      weight: r.weight || '',
      modality: r.modality || '',
      photoUrl: r.photo_url || null,
    });
  }
  return map;
}

export function enrichBracket(bracket, lookup) {
  const rounds = (bracket?.rounds || []).map((round) => ({
    roundIndex: round.roundIndex,
    matches: round.matches.map((match) => ({
      matchId: match.matchId,
      competitorA: match.competitorA
        ? { id: match.competitorA, ...(lookup.get(match.competitorA) || { name: 'Atleta' }) }
        : null,
      competitorB: match.competitorB
        ? { id: match.competitorB, ...(lookup.get(match.competitorB) || { name: 'Atleta' }) }
        : null,
      winnerId: match.winner || null,
    })),
  }));
  return { ...bracket, rounds };
}

export async function getPublicBracketsForEvent(eventId) {
  const rows = await fetchEventRegistrationsRaw(eventId);
  const lookup = mapRegistrationLookup(rows);

  const bracketRes = await fitflowPool.query(
    `SELECT division_key, division_label, bracket_json, generated_at, updated_at
     FROM fit_event_brackets
     WHERE event_id = $1
     ORDER BY division_label ASC`,
    [eventId]
  );

  return bracketRes.rows.map((row) => ({
    divisionKey: row.division_key,
    divisionLabel: row.division_label,
    generatedAt: row.generated_at ? new Date(row.generated_at).getTime() : null,
    updatedAt: row.updated_at ? new Date(row.updated_at).getTime() : null,
    bracket: enrichBracket(row.bracket_json, lookup),
  }));
}

export async function findAthleteBracket(eventId, registrationId) {
  const brackets = await getPublicBracketsForEvent(eventId);
  for (const item of brackets) {
    for (const round of item.bracket.rounds || []) {
      for (const match of round.matches || []) {
        if (match.competitorA?.id === registrationId || match.competitorB?.id === registrationId) {
          return {
            divisionKey: item.divisionKey,
            divisionLabel: item.divisionLabel,
            bracket: item.bracket,
            myRegistrationId: registrationId,
            currentMatch: match,
            currentRoundIndex: round.roundIndex,
          };
        }
      }
    }
  }
  return null;
}

export { generateSingleElimBracket, setMatchWinner };
