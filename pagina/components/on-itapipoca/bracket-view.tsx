"use client";

import type { BracketCompetitor, BracketMatch, BracketRound, PublicBracket } from "@/lib/opem-event";

const SLOT_H = 96;
const NODE_H = 76;
const COL_W = 260;
const CONNECTOR_W = 48;

function roundTitle(roundIndex: number, totalRounds: number) {
  if (roundIndex === totalRounds - 1) return "Final";
  if (roundIndex === totalRounds - 2 && totalRounds >= 2) return "Semi";
  if (roundIndex === totalRounds - 3 && totalRounds >= 3) return "Quartas";
  return `Rodada ${roundIndex + 1}`;
}

function matchCenterY(roundIndex: number, matchIndex: number, leafCount: number) {
  const slotsPerMatch = 2 ** roundIndex;
  return (matchIndex * slotsPerMatch + slotsPerMatch / 2) * SLOT_H;
}

function competitorLabel(
  c: BracketCompetitor | null,
  isWinner: boolean,
  isMe: boolean,
  isFinal?: boolean,
) {
  if (!c) return <span className="italic text-muted-foreground">BYE</span>;
  return (
    <span
      className={`block truncate text-sm ${isWinner ? "font-semibold text-gold" : "text-foreground"} ${isMe ? "underline decoration-blood decoration-2 underline-offset-2" : ""}`}
    >
      {c.name}
      {c.academy ? (
        <span className="mt-0.5 block truncate text-[10px] text-muted-foreground">{c.academy}</span>
      ) : null}
      {isWinner && isFinal ? <span className="ml-1">🏆</span> : null}
    </span>
  );
}

function MatchNode({
  match,
  highlightId,
  isFinal,
  large,
}: {
  match: BracketMatch;
  highlightId?: string;
  isFinal?: boolean;
  large?: boolean;
}) {
  const winnerA = match.winnerId === match.competitorA?.id;
  const winnerB = match.winnerId === match.competitorB?.id;

  return (
    <div
      className={`w-full overflow-hidden rounded-xl border bg-card/80 shadow-sm backdrop-blur-sm ${
        match.winnerId ? "border-gold/40" : "border-border"
      } ${large ? "max-w-md" : ""}`}
    >
      <div className={`border-b border-border/50 px-4 py-3 ${winnerA ? "bg-gold/10" : ""}`}>
        {competitorLabel(match.competitorA, winnerA, highlightId === match.competitorA?.id, isFinal)}
      </div>
      <div className="flex items-center justify-center bg-blood/5 px-2 py-1">
        <span className="text-[10px] font-bold tracking-[0.25em] text-blood/80">VS</span>
      </div>
      <div className={`px-4 py-3 ${winnerB ? "bg-gold/10" : ""}`}>
        {competitorLabel(match.competitorB, winnerB, highlightId === match.competitorB?.id, isFinal)}
      </div>
      {match.winnerId && (
        <div className="border-t border-gold/20 bg-gold/5 px-4 py-1.5 text-center text-[10px] uppercase tracking-wider text-gold">
          Decidido
        </div>
      )}
    </div>
  );
}

function RoundConnectors({
  roundIndex,
  leafCount,
}: {
  roundIndex: number;
  leafCount: number;
}) {
  const totalH = leafCount * SLOT_H;
  const matchCount = 2 ** (Math.log2(leafCount));
  const prevRoundMatches = matchCount / 2;
  const x1 = CONNECTOR_W;

  const paths: string[] = [];
  for (let i = 0; i < prevRoundMatches; i += 1) {
    const childA = matchCenterY(roundIndex, i * 2, leafCount);
    const childB = matchCenterY(roundIndex, i * 2 + 1, leafCount);
    const midY = (childA + childB) / 2;

    paths.push(`M 0 ${childA} H ${x1 / 2} V ${midY} H ${x1}`);
    paths.push(`M 0 ${childB} H ${x1 / 2} V ${midY}`);
  }

  return (
    <svg
      width={CONNECTOR_W}
      height={totalH}
      className="shrink-0 self-start text-gold/40"
      aria-hidden
    >
      {paths.map((d, idx) => (
        <path
          key={idx}
          d={d}
          fill="none"
          stroke="currentColor"
          strokeWidth={2}
          strokeLinecap="round"
          strokeLinejoin="round"
        />
      ))}
    </svg>
  );
}

function SingleRoundDiagram({
  round,
  highlightRegistrationId,
}: {
  round: BracketRound;
  highlightRegistrationId?: string;
}) {
  return (
    <div className="flex flex-col items-start gap-4 py-2">
      <p className="text-[10px] font-semibold uppercase tracking-[0.2em] text-muted-foreground">
        {roundTitle(0, 1)}
      </p>
      <div className="w-full max-w-md">
        {round.matches.map((match) => (
          <MatchNode
            key={match.matchId}
            match={match}
            highlightId={highlightRegistrationId}
            isFinal
            large
          />
        ))}
      </div>
    </div>
  );
}

function MultiRoundDiagram({
  rounds,
  leafCount,
  highlightRegistrationId,
}: {
  rounds: BracketRound[];
  leafCount: number;
  highlightRegistrationId?: string;
}) {
  const totalHeight = leafCount * SLOT_H;

  return (
    <div className="overflow-x-auto pb-2 pt-2">
      <div className="inline-flex items-start gap-0">
        {rounds.map((round, roundIndex) => {
          const isFinal = roundIndex === rounds.length - 1;
          return (
            <div key={round.roundIndex} className="flex shrink-0 items-start">
              {roundIndex > 0 && (
                <RoundConnectors roundIndex={roundIndex - 1} leafCount={leafCount} />
              )}
              <div style={{ width: COL_W }} className="shrink-0">
                <p className="mb-4 px-1 text-[10px] font-semibold uppercase tracking-[0.2em] text-muted-foreground">
                  {roundTitle(roundIndex, rounds.length)}
                </p>
                <div className="relative" style={{ height: totalHeight, width: COL_W }}>
                  {round.matches.map((match, matchIndex) => {
                    const centerY = matchCenterY(roundIndex, matchIndex, leafCount);
                    const top = centerY - NODE_H / 2;
                    return (
                      <div
                        key={match.matchId}
                        className="absolute left-0 right-0"
                        style={{ top: `${Math.max(0, top)}px` }}
                      >
                        <MatchNode
                          match={match}
                          highlightId={highlightRegistrationId}
                          isFinal={isFinal}
                        />
                      </div>
                    );
                  })}
                </div>
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
}

export function BracketDiagram({
  bracket,
  highlightRegistrationId,
}: {
  bracket: PublicBracket["bracket"];
  highlightRegistrationId?: string;
}) {
  const rounds = bracket.rounds || [];
  if (rounds.length === 0) {
    return <p className="text-sm text-muted-foreground">Chave ainda não disponível.</p>;
  }

  if (rounds.length === 1) {
    return (
      <SingleRoundDiagram
        round={rounds[0]}
        highlightRegistrationId={highlightRegistrationId}
      />
    );
  }

  const leafCount = rounds[0]?.matches.length ?? 1;
  return (
    <MultiRoundDiagram
      rounds={rounds}
      leafCount={leafCount}
      highlightRegistrationId={highlightRegistrationId}
    />
  );
}

/** @deprecated use BracketDiagram */
export function BracketBoard({
  bracket,
  highlightRegistrationId,
}: {
  bracket: PublicBracket["bracket"];
  highlightRegistrationId?: string;
}) {
  return <BracketDiagram bracket={bracket} highlightRegistrationId={highlightRegistrationId} />;
}

export function BracketFilters({
  brackets,
  selectedKey,
  onSelect,
}: {
  brackets: PublicBracket[];
  selectedKey: string;
  onSelect: (key: string) => void;
}) {
  if (brackets.length === 0) return null;

  return (
    <div className="flex flex-wrap gap-2">
      {brackets.map((item) => (
        <button
          key={item.divisionKey}
          type="button"
          onClick={() => onSelect(item.divisionKey)}
          className={`rounded-full border px-3 py-1.5 text-xs tracking-wide uppercase transition-colors ${
            selectedKey === item.divisionKey
              ? "border-blood bg-blood/15 text-foreground"
              : "border-border text-muted-foreground hover:border-gold hover:text-foreground"
          }`}
        >
          {item.divisionLabel}
        </button>
      ))}
    </div>
  );
}
