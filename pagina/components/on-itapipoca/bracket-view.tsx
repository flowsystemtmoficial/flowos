"use client";

import { useState } from "react";
import type { BracketCompetitor, BracketMatch, BracketRound, PublicBracket } from "@/lib/opem-event";

const SLOT_H = 120;
const NODE_H = 98;
const COL_W = 280;
const CONNECTOR_W = 50;

function roundTitle(roundIndex: number, totalRounds: number) {
  if (roundIndex === totalRounds - 1) return "Final";
  if (roundIndex === totalRounds - 2 && totalRounds >= 2) return "Semifinais";
  if (roundIndex === totalRounds - 3 && totalRounds >= 3) return "Quartas de Final";
  return `Rodada ${roundIndex + 1}`;
}

function matchCenterY(roundIndex: number, matchIndex: number, leafCount: number) {
  const slotsPerMatch = 2 ** roundIndex;
  return (matchIndex * slotsPerMatch + slotsPerMatch / 2) * SLOT_H;
}

function getInitials(name: string) {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return "?";
  if (parts.length === 1) return parts[0].substring(0, 2).toUpperCase();
  return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase();
}

function getBeltColorBadge(belt?: string) {
  if (!belt) return null;
  const b = belt.toLowerCase();
  let bg = "bg-zinc-700 text-zinc-200 border-zinc-600";
  if (b.includes("branca")) bg = "bg-zinc-100 text-zinc-900 border-zinc-300";
  else if (b.includes("cinza")) bg = "bg-slate-400 text-slate-950 border-slate-300";
  else if (b.includes("amarela")) bg = "bg-amber-400 text-amber-950 border-amber-300";
  else if (b.includes("laranja")) bg = "bg-orange-500 text-white border-orange-400";
  else if (b.includes("verde")) bg = "bg-emerald-600 text-white border-emerald-500";
  else if (b.includes("azul")) bg = "bg-blue-600 text-white border-blue-500";
  else if (b.includes("roxa")) bg = "bg-purple-600 text-white border-purple-500";
  else if (b.includes("marrom")) bg = "bg-amber-900 text-amber-100 border-amber-800";
  else if (b.includes("preta")) bg = "bg-black text-amber-400 border-amber-500";

  return (
    <span className={`inline-flex items-center rounded px-1.5 py-0.5 text-[9px] font-bold border ${bg}`}>
      {belt}
    </span>
  );
}

function competitorRow(
  c: BracketCompetitor | null,
  isWinner: boolean,
  isMe: boolean,
  isFinal?: boolean,
) {
  if (!c) {
    return (
      <div className="flex items-center gap-2 py-1">
        <div className="flex size-7 shrink-0 items-center justify-center rounded-md border border-dashed border-border/60 bg-white/5 text-[9px] text-muted-foreground font-semibold">
          BYE
        </div>
        <span className="italic text-xs text-muted-foreground">Avança direto</span>
      </div>
    );
  }

  return (
    <div className={`flex items-center gap-2.5 ${isMe ? "rounded p-1 ring-2 ring-blood" : ""}`}>
      {c.photoUrl ? (
        <img
          src={c.photoUrl}
          alt={c.name}
          className="size-8 rounded-lg object-cover border border-border/80 shrink-0 bg-zinc-900"
          onError={(e) => {
            (e.currentTarget as HTMLElement).style.display = "none";
          }}
        />
      ) : (
        <div className="flex size-8 shrink-0 items-center justify-center rounded-lg bg-zinc-800 text-[11px] font-bold text-zinc-300 border border-zinc-700">
          {getInitials(c.name)}
        </div>
      )}
      <div className="min-w-0 flex-1">
        <div className="flex items-center gap-1.5">
          <span className={`truncate text-xs font-semibold ${isWinner ? "text-gold font-bold" : "text-foreground"}`}>
            {c.name}
          </span>
          {isWinner && <span className="text-xs">🏆</span>}
        </div>
        <div className="mt-0.5 flex flex-wrap items-center gap-1.5 text-[10px] text-muted-foreground">
          {c.academy && <span className="truncate">{c.academy}</span>}
          {c.belt && getBeltColorBadge(c.belt)}
        </div>
      </div>
    </div>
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
      className={`w-full overflow-hidden rounded-xl border bg-card/90 shadow-md backdrop-blur-md transition-all ${match.winnerId ? "border-gold/50 shadow-gold/5" : "border-border/80"
        } ${large ? "max-w-md" : ""}`}
    >
      <div className={`p-2.5 transition-colors ${winnerA ? "bg-gold/15" : ""}`}>
        {competitorRow(match.competitorA, winnerA, highlightId === match.competitorA?.id, isFinal)}
      </div>
      <div className="flex items-center justify-between border-y border-border/40 bg-black/40 px-3 py-0.5">
        <span className="text-[9px] font-bold tracking-[0.2em] text-muted-foreground uppercase">
          {isFinal ? "Disputa de Título" : "Luta"}
        </span>
        <span className="text-[9px] font-extrabold tracking-widest text-blood">VS</span>
      </div>
      <div className={`p-2.5 transition-colors ${winnerB ? "bg-gold/15" : ""}`}>
        {competitorRow(match.competitorB, winnerB, highlightId === match.competitorB?.id, isFinal)}
      </div>
      {match.winnerId && (
        <div className="border-t border-gold/30 bg-gold/10 px-3 py-1 text-center text-[10px] font-bold uppercase tracking-wider text-gold flex items-center justify-center gap-1">
          <span>🏆 Vencedor Definido</span>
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
      <div className="inline-flex items-center gap-2 rounded-full bg-gold/15 border border-gold/40 px-3 py-1">
        <span className="text-xs font-bold uppercase tracking-widest text-gold">
          🏆 Disputa de Título — Final Direta
        </span>
      </div>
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

function FightsListDiagram({
  rounds,
  highlightRegistrationId,
}: {
  rounds: BracketRound[];
  highlightRegistrationId?: string;
}) {
  return (
    <div className="space-y-6 py-2">
      {rounds.map((round, roundIndex) => {
        const isFinal = roundIndex === rounds.length - 1;
        return (
          <div key={round.roundIndex} className="space-y-3">
            <div className="flex items-center gap-2">
              <span
                className={`inline-block rounded px-2.5 py-0.5 text-[11px] font-bold uppercase tracking-[0.2em] ${isFinal
                  ? "bg-gold text-black shadow-sm font-extrabold"
                  : "bg-zinc-800 text-zinc-300 border border-zinc-700"
                  }`}
              >
                {roundTitle(roundIndex, rounds.length)}
              </span>
              <div className="h-px flex-1 bg-border/40" />
              <span className="text-[10px] text-muted-foreground uppercase tracking-wider">
                {round.matches.length} {round.matches.length === 1 ? "luta" : "lutas"}
              </span>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3.5">
              {round.matches.map((match) => (
                <MatchNode
                  key={match.matchId}
                  match={match}
                  highlightId={highlightRegistrationId}
                  isFinal={isFinal}
                />
              ))}
            </div>
          </div>
        );
      })}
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
    <div className="space-y-2">
      <div className="flex items-center justify-between gap-2 text-[11px] text-gold/90 sm:hidden bg-gold/10 px-3 py-1.5 rounded-lg border border-gold/25">
        <span className="flex items-center gap-1.5 font-medium">
          <span>👉</span> Arraste para o lado para ver todas as fases
        </span>
        <span className="text-[10px] uppercase font-bold text-gold/70">Scroll lateral</span>
      </div>

      <div className="overflow-x-auto pb-4 pt-2 -mx-2 px-2 sm:mx-0 sm:px-0 no-scrollbar">
        <div className="inline-flex items-start gap-0 min-w-full">
          {rounds.map((round, roundIndex) => {
            const isFinal = roundIndex === rounds.length - 1;
            return (
              <div key={round.roundIndex} className="flex shrink-0 items-start">
                {roundIndex > 0 && (
                  <RoundConnectors roundIndex={roundIndex - 1} leafCount={leafCount} />
                )}
                <div style={{ width: COL_W }} className="shrink-0">
                  <div className="mb-4 px-1">
                    <span
                      className={`inline-block rounded px-2 py-0.5 text-[10px] font-bold uppercase tracking-[0.2em] ${isFinal
                        ? "bg-gold text-black font-extrabold"
                        : "bg-zinc-800 text-zinc-300 border border-zinc-700"
                        }`}
                    >
                      {roundTitle(roundIndex, rounds.length)}
                    </span>
                  </div>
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
  const [viewMode, setViewMode] = useState<"tree" | "list">("tree");
  const rounds = bracket.rounds || [];
  if (rounds.length === 0) {
    return <p className="text-sm text-muted-foreground">Chave ainda não disponível.</p>;
  }

  return (
    <div className="space-y-4">
      {rounds.length > 1 && (
        <div className="flex flex-wrap items-center justify-between gap-2 pb-1 border-b border-border/40">
          <span className="text-[11px] text-muted-foreground font-medium">Modo de visualização:</span>
          <div className="inline-flex rounded-lg bg-black/40 p-0.5 border border-border/60">
            <button
              type="button"
              onClick={() => setViewMode("tree")}
              className={`rounded-md px-3 py-1 text-xs font-bold uppercase tracking-wider transition-all ${viewMode === "tree"
                ? "bg-gold text-black shadow-sm"
                : "text-muted-foreground hover:text-foreground"
                }`}
            >
              📊 Árvore
            </button>
            <button
              type="button"
              onClick={() => setViewMode("list")}
              className={`rounded-md px-3 py-1 text-xs font-bold uppercase tracking-wider transition-all ${viewMode === "list"
                ? "bg-gold text-black shadow-sm"
                : "text-muted-foreground hover:text-foreground"
                }`}
            >
              📋 Lutas
            </button>
          </div>
        </div>
      )}

      {viewMode === "list" ? (
        <FightsListDiagram
          rounds={rounds}
          highlightRegistrationId={highlightRegistrationId}
        />
      ) : rounds.length === 1 ? (
        <SingleRoundDiagram
          round={rounds[0]}
          highlightRegistrationId={highlightRegistrationId}
        />
      ) : (
        <MultiRoundDiagram
          rounds={rounds}
          leafCount={rounds[0]?.matches.length ?? 1}
          highlightRegistrationId={highlightRegistrationId}
        />
      )}
    </div>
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
          className={`rounded-lg border px-3 py-1.5 text-xs tracking-wide uppercase transition-all ${selectedKey === item.divisionKey
            ? "border-blood bg-blood/20 text-foreground font-bold shadow-sm"
            : "border-border/70 bg-card/40 text-muted-foreground hover:border-gold/60 hover:text-foreground"
            }`}
        >
          {item.divisionLabel}
        </button>
      ))}
    </div>
  );
}
