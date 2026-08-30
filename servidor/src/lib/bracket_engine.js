function nextPowerOfTwo(n) {
  if (n <= 1) return 2;
  return 2 ** Math.ceil(Math.log2(n));
}

function shuffle(array) {
  const copy = [...array];
  for (let i = copy.length - 1; i > 0; i -= 1) {
    const j = Math.floor(Math.random() * (i + 1));
    [copy[i], copy[j]] = [copy[j], copy[i]];
  }
  return copy;
}

function autoAdvanceByes(rounds) {
  for (let roundIndex = 0; roundIndex < rounds.length; roundIndex += 1) {
    const round = rounds[roundIndex];
    for (let matchIndex = 0; matchIndex < round.matches.length; matchIndex += 1) {
      const match = round.matches[matchIndex];
      if (match.winner) continue;
      if (match.competitorA && !match.competitorB) {
        match.winner = match.competitorA;
      } else if (!match.competitorA && match.competitorB) {
        match.winner = match.competitorB;
      }
      if (match.winner) {
        propagateWinner(rounds, roundIndex, matchIndex, match.winner);
      }
    }
  }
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

  nextMatch.winner = undefined;

  if (nextMatch.competitorA && !nextMatch.competitorB) {
    nextMatch.winner = nextMatch.competitorA;
    propagateWinner(rounds, roundIndex + 1, nextMatchIndex, nextMatch.winner);
  } else if (!nextMatch.competitorA && nextMatch.competitorB) {
    nextMatch.winner = nextMatch.competitorB;
    propagateWinner(rounds, roundIndex + 1, nextMatchIndex, nextMatch.winner);
  }
}

export function generateSingleElimBracket(registrationIds) {
  if (!registrationIds || registrationIds.length < 2) {
    throw new Error('Mínimo de 2 atletas confirmados para gerar chaveamento.');
  }

  const shuffled = shuffle(registrationIds);
  const bracketSize = nextPowerOfTwo(shuffled.length);
  const slots = [...shuffled];
  while (slots.length < bracketSize) slots.push(null);

  const numRounds = Math.log2(bracketSize);
  const rounds = [];

  const firstMatches = [];
  for (let i = 0; i < bracketSize / 2; i += 1) {
    firstMatches.push({
      matchId: `r0-m${i}`,
      competitorA: slots[i * 2] || undefined,
      competitorB: slots[i * 2 + 1] || undefined,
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

  autoAdvanceByes(rounds);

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
  autoAdvanceByes(rounds);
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
