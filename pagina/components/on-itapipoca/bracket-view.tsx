"use client";

import type { BracketMatch, BracketRound, PublicBracket } from "@/lib/opem-event";

function roundTitle(roundIndex: number, totalRounds: number) {
  if (roundIndex === totalRounds - 1) return "Final";
  if (roundIndex === totalRounds - 2) return "Semi";
  if (roundIndex === totalRounds - 3) return "Quartas";
  return `Rodada ${roundIndex + 1}`;
}

function MatchCard({
  match,
  highlightId,
  isFinal,
}: {
  match: BracketMatch;
  highlightId?: string;
  isFinal?: boolean;
}) {
  const renderCompetitor = (competitor: BracketMatch["competitorA"]) => {
    if (!competitor) {
      return <span className="text-muted-foreground italic">BYE</span>;
    }
    const isWinner = match.winnerId === competitor.id;
    const isMe = highlightId === competitor.id;
    return (
      <span
        className={`truncate ${isWinner ? "text-gold font-semibold" : "text-foreground"} ${isMe ? "underline decoration-blood decoration-2 underline-offset-2" : ""}`}
      >
        {competitor.name}
        {isWinner && isFinal ? " 🏆" : ""}
      </span>
    );
  };

  return (
    <div className="overflow-hidden rounded-lg border border-border bg-card/50">
      <div className="border-b border-border/60 px-3 py-2.5 text-sm">{renderCompetitor(match.competitorA)}</div>
      <div className="px-3 py-2.5 text-sm">{renderCompetitor(match.competitorB)}</div>
      {match.winnerId && (
        <div className="border-t border-border/40 bg-gold/5 px-3 py-1.5 text-[10px] uppercase tracking-wider text-gold">
          Decidido
        </div>
      )}
    </div>
  );
}

export function BracketBoard({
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

  return (
    <div className="overflow-x-auto pb-2">
      <div className="flex min-w-fit gap-4">
        {rounds.map((round: BracketRound) => (
          <div key={round.roundIndex} className="flex w-[220px] flex-col gap-3">
            <p className="px-1 text-[10px] font-semibold uppercase tracking-wider text-muted-foreground">
              {roundTitle(round.roundIndex, rounds.length)}
            </p>
            {round.matches.map((match) => (
              <MatchCard
                key={match.matchId}
                match={match}
                highlightId={highlightRegistrationId}
                isFinal={round.roundIndex === rounds.length - 1}
              />
            ))}
          </div>
        ))}
      </div>
    </div>
  );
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
