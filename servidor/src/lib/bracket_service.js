import { fitflowPool } from '../db_fitflow.js';
import {
  groupRegistrationsByDivision,
  buildDivisionLabel,
  isRegistrationEligible,
  normalizeGender,
  extractModalities,
} from './opem_divisions.js';
import { generateEmptyBracket, setMatchWinner, setMatchCompetitor } from './bracket_engine.js';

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
    `SELECT r.id as reg_id, r.status, r.belt, r.academy, r.weight, r.modality, r.gender, r.notes,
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
    if (saved) status = 'generated';
    else if (count < 2) status = 'insufficient';

    return {
      divisionKey: group.divisionKey,
      divisionLabel: group.divisionLabel,
      athleteCount: count,
      status,
      generatedAt: saved?.generated_at ? new Date(saved.generated_at).getTime() : null,
      registrationIds: group.registrations.map((r) => r.reg_id),
      athletes: group.registrations.map((r) => {
        const isPaid = Boolean(r.payment_status === 'paid' || r.status === 'paid' || (r.price_paid_cents != null && r.price_paid_cents > 0));
        let birthDate = '';
        if (r.birth_date instanceof Date) {
          birthDate = r.birth_date.toISOString().split('T')[0];
        } else if (r.birth_date && typeof r.birth_date === 'string') {
          birthDate = r.birth_date.split('T')[0];
        }
        return {
          registrationId: r.reg_id,
          name: r.name,
          status: r.status || 'pending',
          gender: normalizeGender(r.gender),
          belt: r.belt || '',
          academy: r.academy || '',
          weight: r.weight || '',
          modality: r.modality || '',
          birthDate,
          photoUrl: r.photo_url || null,
          paymentStatus: r.payment_status || (isPaid ? 'paid' : 'pending'),
          isPaid,
        };
      }),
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

export async function generateBracketForDivision(eventId, divisionKey, desiredSize) {
  const rows = await fetchEventRegistrationsRaw(eventId);
  const eligible = rows.filter(isRegistrationEligible);
  const groups = groupRegistrationsByDivision(eligible);
  const group = groups.find((g) => g.divisionKey === divisionKey);
  if (!group) throw new Error('Divisão não encontrada ou sem atletas elegíveis.');

  const effectiveCount = desiredSize && Number(desiredSize) > 1
    ? Number(desiredSize)
    : Math.max(group.registrations.length, 2);

  const bracket = generateEmptyBracket(effectiveCount);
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

export function getDivisionModalityBucket(divisionKeyOrLabel = '') {
  const raw = (divisionKeyOrLabel || '').toString().toUpperCase().trim();
  const firstPart = raw.split('|')[0].trim();
  if (firstPart.includes('ABSOLUTO') || raw.includes('ABSOLUTO')) return 'ABSOLUTO';
  if (firstPart.includes('NO-GI') || firstPart.includes('NOGI') || raw.startsWith('NO-GI')) return 'NO-GI';
  return 'GI';
}

export function getAthleteAllowedModalityBuckets(rawModality) {
  const mods = extractModalities(rawModality);
  const buckets = new Set();
  for (const m of mods) {
    const u = m.toUpperCase().trim();
    if (u.includes('ABSOLUTO')) buckets.add('ABSOLUTO');
    else if (u.includes('NO-GI') || u.includes('NOGI') || u === 'NO GI') buckets.add('NO-GI');
    else buckets.add('GI');
  }
  if (buckets.size === 0) buckets.add('GI');
  return buckets;
}

export async function setBracketMatchCompetitor(eventId, divisionKey, matchId, slot, registrationId) {
  const existing = await getBracketForDivision(eventId, divisionKey);
  if (!existing) throw new Error('Chaveamento não encontrado para esta divisão.');

  if (registrationId) {
    const rows = await fetchEventRegistrationsRaw(eventId);
    const athleteReg = rows.find((r) => r.reg_id === registrationId);
    if (!athleteReg) throw new Error('Atleta não encontrado no evento.');
    if (!isRegistrationEligible(athleteReg)) {
      throw new Error('Não é permitido casar luta com atleta cujo status está Cancelado.');
    }

    const round0 = existing.bracket?.rounds?.[0];

    if (round0) {
      // 1. Não permitir selecionar atleta que já esteja em qualquer confronto desta chave
      for (const m of round0.matches) {
        if (m.matchId === matchId) {
          const oppositeId = slot === 'A' ? m.competitorB : m.competitorA;
          if (oppositeId === registrationId) {
            throw new Error('O mesmo atleta não pode ser selecionado nos dois lados do confronto.');
          }
        } else {
          if (m.competitorA === registrationId || m.competitorB === registrationId) {
            throw new Error('Este atleta já está selecionado em outro confronto desta chave.');
          }
        }
      }

      // 2. Não permitir confronto entre Masculino e Feminino
      const currentMatch = round0.matches.find((m) => m.matchId === matchId);
      const opponentId = slot === 'A' ? currentMatch?.competitorB : currentMatch?.competitorA;
      if (opponentId) {
        const opponentReg = rows.find((r) => r.reg_id === opponentId);
        if (opponentReg && athleteReg) {
          const gThis = normalizeGender(athleteReg.gender);
          const gOpp = normalizeGender(opponentReg.gender);
          if (gThis !== gOpp) {
            throw new Error('Não é permitido montar chave com confronto entre atletas Masculino e Feminino.');
          }
        }
      }
    }

    // 3. Regra de limite de chaveamentos por modalidade inscrita:
    // - Inscrito em 1 modalidade (ex: GI ou NO-GI) -> máximo 1 chaveamento (naquela modalidade)
    // - Inscrito em GI + NO-GI -> máximo 2 chaveamentos (1 em GI e 1 em NO-GI)
    // - Inscrito com ABSOLUTO -> +1 chaveamento no Absoluto
    const allowedBuckets = getAthleteAllowedModalityBuckets(athleteReg.modality);
    const maxBrackets = allowedBuckets.size;
    const targetBucket = getDivisionModalityBucket(divisionKey);

    if (!allowedBuckets.has(targetBucket)) {
      throw new Error(
        `O atleta ${athleteReg.name} está inscrito apenas em "${athleteReg.modality || 'GI'}" e não pode ser escalado em uma chave de ${targetBucket}.`
      );
    }

    const otherBracketsRes = await fitflowPool.query(
      `SELECT division_key, division_label, bracket_json
       FROM fit_event_brackets
       WHERE event_id = $1 AND division_key <> $2`,
      [eventId, divisionKey]
    );

    const otherAssignedDivisions = [];
    for (const row of otherBracketsRes.rows) {
      const r0 = row.bracket_json?.rounds?.[0]?.matches || [];
      const isInBracket = r0.some(
        (m) => m.competitorA === registrationId || m.competitorB === registrationId
      );
      if (isInBracket) {
        otherAssignedDivisions.push({
          divisionKey: row.division_key,
          divisionLabel: row.division_label || row.division_key,
          bucket: getDivisionModalityBucket(row.division_key),
        });
      }
    }

    const sameBucketConflict = otherAssignedDivisions.find((d) => d.bucket === targetBucket);
    if (sameBucketConflict) {
      throw new Error(
        `O atleta ${athleteReg.name} já está chaveado em "${sameBucketConflict.divisionLabel}". Cada atleta só pode participar de 1 chaveamento por modalidade (${targetBucket}). Remova-o da outra chave antes de escalá-lo aqui.`
      );
    }

    if (otherAssignedDivisions.length >= maxBrackets) {
      const labels = otherAssignedDivisions.map((d) => d.divisionLabel).join(' / ');
      throw new Error(
        `O atleta ${athleteReg.name} está inscrito em "${athleteReg.modality || 'GI'}" (limite de ${maxBrackets} chaveamento${maxBrackets > 1 ? 's' : ''}) e já atingiu o limite em: ${labels}.`
      );
    }
  }

  const updated = setMatchCompetitor(existing.bracket, matchId, slot, registrationId || undefined);
  await fitflowPool.query(
    `UPDATE fit_event_brackets
     SET bracket_json = $1, updated_at = NOW()
     WHERE event_id = $2 AND division_key = $3`,
    [JSON.stringify(updated), eventId, divisionKey]
  );

  return getBracketForDivision(eventId, divisionKey);
}

export function mapRegistrationLookup(rows) {
  const map = new Map();
  for (const r of rows) {
    if (!isRegistrationEligible(r)) continue;
    const isPaid = Boolean(r.payment_status === 'paid' || r.status === 'paid' || (r.price_paid_cents != null && r.price_paid_cents > 0));
    let birthDate = '';
    if (r.birth_date instanceof Date) {
      birthDate = r.birth_date.toISOString().split('T')[0];
    } else if (r.birth_date && typeof r.birth_date === 'string') {
      birthDate = r.birth_date.split('T')[0];
    }
    map.set(r.reg_id, {
      registrationId: r.reg_id,
      name: r.name,
      status: r.status || 'pending',
      gender: normalizeGender(r.gender),
      belt: r.belt || '',
      academy: r.academy || '',
      weight: r.weight || '',
      modality: r.modality || '',
      birthDate,
      photoUrl: r.photo_url || null,
      paymentStatus: r.payment_status || (isPaid ? 'paid' : 'pending'),
      isPaid,
    });
  }
  return map;
}

export function sanitizeBracketJson(bracket, lookup) {
  let changed = false;
  const rounds = (bracket?.rounds || []).map((round) => ({
    ...round,
    matches: (round.matches || []).map((match) => {
      let compA = match.competitorA || null;
      let compB = match.competitorB || null;
      let winner = match.winner || null;

      if (compA && !lookup.has(compA)) {
        compA = null;
        changed = true;
      }
      if (compB && !lookup.has(compB)) {
        compB = null;
        changed = true;
      }
      if (winner && (!lookup.has(winner) || (winner !== compA && winner !== compB))) {
        winner = null;
        changed = true;
      }

      return {
        ...match,
        competitorA: compA,
        competitorB: compB,
        winner,
      };
    }),
  }));

  return {
    bracket: { ...bracket, rounds },
    changed,
  };
}

export function enrichBracket(bracket, lookup) {
  const rounds = (bracket?.rounds || []).map((round) => ({
    roundIndex: round.roundIndex,
    matches: round.matches.map((match) => {
      const hasA = Boolean(match.competitorA && lookup.has(match.competitorA));
      const hasB = Boolean(match.competitorB && lookup.has(match.competitorB));
      const compA = hasA
        ? { id: match.competitorA, ...lookup.get(match.competitorA) }
        : null;
      const compB = hasB
        ? { id: match.competitorB, ...lookup.get(match.competitorB) }
        : null;
      const validWinner =
        match.winner && lookup.has(match.winner) && (match.winner === match.competitorA || match.winner === match.competitorB)
          ? match.winner
          : null;
      return {
        matchId: match.matchId,
        competitorA: compA,
        competitorB: compB,
        winnerId: validWinner,
      };
    }),
  }));
  return { ...bracket, rounds };
}

export async function getPublicBracketsForEvent(eventId) {
  const rows = await fetchEventRegistrationsRaw(eventId);
  const lookup = mapRegistrationLookup(rows);

  const bracketRes = await fitflowPool.query(
    `SELECT id, division_key, division_label, bracket_json, generated_at, updated_at
     FROM fit_event_brackets
     WHERE event_id = $1
     ORDER BY division_label ASC`,
    [eventId]
  );

  const output = [];
  for (const row of bracketRes.rows) {
    const { bracket: cleanBracket, changed } = sanitizeBracketJson(row.bracket_json, lookup);
    if (changed) {
      await fitflowPool.query(
        'UPDATE fit_event_brackets SET bracket_json = $1, updated_at = NOW() WHERE id = $2',
        [JSON.stringify(cleanBracket), row.id]
      );
    }
    output.push({
      divisionKey: row.division_key,
      divisionLabel: row.division_label,
      generatedAt: row.generated_at ? new Date(row.generated_at).getTime() : null,
      updatedAt: row.updated_at ? new Date(row.updated_at).getTime() : null,
      bracket: enrichBracket(cleanBracket, lookup),
    });
  }

  return output;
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

export { generateEmptyBracket, setMatchWinner, setMatchCompetitor };
