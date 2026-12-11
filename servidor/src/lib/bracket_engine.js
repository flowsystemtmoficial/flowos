function nextPowerOfTwo(n) {
  if (n <= 1) return 2;
  return 2 ** Math.ceil(Math.log2(n));
}

export function propagateWinner(rounds, roundIndex, matchIndex, winnerId) {
  if (roundIndex >= rounds.length - 1) return;
  const nextRound = rounds[roundIndex + 1];
  const nextMatchIndex = Math.floor(matchIndex / 2);
  const nextMatch = nextRound.matches[nextMatchIndex];
  if (!nextMatch) return;

  if (matchIndex % 2 === 0) {
    nextMatch.competitorA = winnerId || undefined;
  } else {
    nextMatch.competitorB = winnerId || undefined;
  }

  // Se o vencedor anterior não for mais um dos competidores, desfaz a vitória adiante
  if (nextMatch.winner && nextMatch.winner !== nextMatch.competitorA && nextMatch.winner !== nextMatch.competitorB) {
    nextMatch.winner = undefined;
    clearDownstream(rounds, roundIndex + 1, nextMatchIndex);
  }
}

/// Builds an empty single-elimination bracket sized for `count` athletes —
/// all slots start unfilled so the organizer places each athlete by hand
/// (matching how a printed bracket sheet is filled in), instead of an
/// automatic random draw.
export function generateEmptyBracket(count) {
  if (!count || count < 1) {
    throw new Error('Nenhum atleta confirmado para gerar chaveamento.');
  }

  const bracketSize = nextPowerOfTwo(count);
  const numRounds = Math.log2(bracketSize);
  const rounds = [];

  const firstMatches = [];
  for (let i = 0; i < bracketSize / 2; i += 1) {
    firstMatches.push({
      matchId: `r0-m${i}`,
      competitorA: undefined,
      competitorB: undefined,
      winner: undefined,
    });
  }
  rounds.push({ roundIndex: 0, matches: firstMatches });

  for (let r = 1; r < numRounds; r += 1) {
    const matchCount = bracketSize / (2 ** (r + 1));
    const matches = [];
    for (let i = 0; i < matchCount; i += 1) {
      matches.push({
        matchId: `r${r}-m${i}`,
        competitorA: undefined,
        competitorB: undefined,
        winner: undefined,
      });
    }
    rounds.push({ roundIndex: r, matches });
  }

  return {
    rounds,
    generatedAt: Date.now(),
  };
}

export function setMatchWinner(bracketJson, matchId, winnerId) {
  const bracket = typeof bracketJson === 'string' ? JSON.parse(bracketJson) : { ...bracketJson };
  const rounds = bracket.rounds || [];
  let found = false;

  for (let roundIndex = 0; roundIndex < rounds.length; roundIndex += 1) {
    const round = rounds[roundIndex];
    for (let matchIndex = 0; matchIndex < round.matches.length; matchIndex += 1) {
      const match = round.matches[matchIndex];
      if (match.matchId !== matchId) continue;
      found = true;

      if (winnerId) {
        if (winnerId !== match.competitorA && winnerId !== match.competitorB) {
          throw new Error('Vencedor deve ser um dos competidores da luta.');
        }
        match.winner = winnerId;
        propagateWinner(rounds, roundIndex, matchIndex, winnerId);
      } else {
        match.winner = undefined;
        clearDownstream(rounds, roundIndex, matchIndex);
      }
      break;
    }
    if (found) break;
  }

  if (!found) throw new Error('Luta não encontrada no chaveamento.');
  return { ...bracket, rounds };
}

export function setMatchCompetitor(bracketJson, matchId, slot, registrationId) {
  const bracket = typeof bracketJson === 'string' ? JSON.parse(bracketJson) : { ...bracketJson };
  const rounds = bracket.rounds || [];
  if (rounds.length === 0) throw new Error('Chaveamento vazio.');

  const round0 = rounds[0];
  const matchIndex = round0.matches.findIndex((m) => m.matchId === matchId);
  if (matchIndex === -1) throw new Error('Luta não encontrada na primeira rodada.');
  const match = round0.matches[matchIndex];

  if (registrationId) {
    const oppositeId = slot === 'A' ? match.competitorB : match.competitorA;
    if (oppositeId === registrationId) {
      throw new Error('O mesmo atleta não pode ser selecionado nos dois lados do confronto.');
    }
    for (let i = 0; i < round0.matches.length; i += 1) {
      if (i === matchIndex) continue;
      const other = round0.matches[i];
      if (other.competitorA === registrationId || other.competitorB === registrationId) {
        throw new Error('Este atleta já está selecionado em outro confronto desta chave.');
      }
    }
  }

  if (slot === 'A') {
    match.competitorA = registrationId || undefined;
  } else {
    match.competitorB = registrationId || undefined;
  }
  match.winner = undefined;
  clearDownstream(rounds, 0, matchIndex);

  return { ...bracket, rounds };
}

function clearDownstream(rounds, roundIndex, matchIndex) {
  if (roundIndex >= rounds.length - 1) return;
  const nextRound = rounds[roundIndex + 1];
  const nextMatchIndex = Math.floor(matchIndex / 2);
  const nextMatch = nextRound.matches[nextMatchIndex];
  if (!nextMatch) return;

  if (matchIndex % 2 === 0) {
    nextMatch.competitorA = undefined;
  } else {
    nextMatch.competitorB = undefined;
  }
  nextMatch.winner = undefined;
  clearDownstream(rounds, roundIndex + 1, nextMatchIndex);
}

export function findRegistrationMatch(bracketJson, registrationId) {
  const rounds = bracketJson?.rounds || [];
  for (const round of rounds) {
    for (const match of round.matches) {
      if (match.competitorA === registrationId || match.competitorB === registrationId) {
        return { round, match };
      }
    }
  }
  return null;
}
