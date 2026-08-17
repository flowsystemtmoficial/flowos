import { useMemo, useState, lazy, Suspense } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { Trophy, Sparkles, RefreshCw, Crown, Swords } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { useToast } from "@/hooks/use-toast";
import { cn } from "@/lib/utils";
import type { Id } from "@convex/_generated/dataModel";
import { PageLoader } from "@/router/PageLoader";

const FightCardLandscapeModal = lazy(() =>
  import("@/components/FightCardLandscapeModal").then((m) => ({
    default: m.FightCardLandscapeModal,
  })),
);

interface EventTournamentBracketProps {
  eventId: Id<"events">;
}

type BracketMatch = {
  matchId: string;
  competitorA?: Id<"eventRegistrations">;
  competitorB?: Id<"eventRegistrations">;
  winner?: Id<"eventRegistrations">;
};

type BracketRound = {
  roundIndex: number;
  matches: BracketMatch[];
};

/**
 * Visualiza o chaveamento single-elimination de um torneio.
 *
 * Cada rodada vira uma coluna e o admin pode definir o vencedor de cada
 * partida clicando no nome.  BYEs (slots vazios) avançam automaticamente o
 * outro competidor.
 */
export function EventTournamentBracket({ eventId }: EventTournamentBracketProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const event = useQuery(api.events.getById, token ? { token, id: eventId } : "skip");
  const registrations = useQuery(api.events.listRegistrations, token ? { token, eventId } : "skip");
  const { myCT: unidade } = useCt();
  const generate = useMutation(api.events.generateTournamentBracket);
  const setResult = useMutation(api.events.setMatchResult);
  const [busy, setBusy] = useState(false);
  const [landscapeCardPair, setLandscapeCardPair] = useState<{ a: any; b: any } | null>(null);

  /**
   * Mapa de `eventRegistrations._id` -> registration completa (com photoUrl).
   * O bracket guarda só os IDs, então enriquecemos client-side para alimentar
   * tanto a UI de nomes quanto o modal do card de duelo.
   */
  const regMap = useMemo(() => {
    const m = new Map<string, any>();
    registrations?.forEach((r: any) => {
      m.set(r._id, r);
    });
    return m;
  }, [registrations]);

  const labelOf = (id: string | undefined) => {
    if (!id) return "—";
    const r = regMap.get(id);
    if (!r) return "Participante";
    return r.student?.name ?? r.guestName ?? r.student?.email ?? r.guestEmail ?? "Participante";
  };

  const handleGenerate = async () => {
    if (!token) return;
    setBusy(true);
    try {
      await generate({ token, eventId });
      toast({ title: "Chaveamento gerado." });
    } catch (e: any) {
      toast({
        variant: "destructive",
        title: "Não foi possível gerar",
        description: e?.message ?? "Tente novamente.",
      });
    } finally {
      setBusy(false);
    }
  };

  const handlePickWinner = async (
    matchId: string,
    winnerId: Id<"eventRegistrations"> | undefined,
  ) => {
    if (!token) return;
    try {
      await setResult({ token, eventId, matchId, winnerId });
    } catch (e: any) {
      toast({
        variant: "destructive",
        title: "Erro ao salvar resultado",
        description: e?.message ?? "Tente novamente.",
      });
    }
  };

  if (!event) return null;

  const bracket = event.bracket;

  if (!bracket) {
    return (
      <div className="rounded-xl border border-dashed border-card-border bg-card/50 p-8 text-center space-y-3">
        <Trophy className="w-10 h-10 text-amber-400 mx-auto opacity-70" />
        <div>
          <h3 className="font-display font-semibold">Sem chaveamento ainda</h3>
          <p className="text-sm text-muted-foreground mt-1">
            Gere o chaveamento single-elimination a partir das inscrições confirmadas (mínimo 2).
          </p>
        </div>
        <Button onClick={handleGenerate} disabled={busy}>
          <Sparkles className="w-4 h-4 mr-1.5" />
          Gerar chaveamento
        </Button>
      </div>
    );
  }

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between gap-2">
        <div className="text-xs text-muted-foreground">
          Gerado em {new Date(bracket.generatedAt).toLocaleString("pt-BR")}
        </div>
        <div className="flex items-center gap-2 flex-wrap">
          <Button size="sm" variant="outline" onClick={handleGenerate} disabled={busy}>
            <RefreshCw className="w-3.5 h-3.5 mr-1.5" /> Regerar
          </Button>
        </div>
      </div>

      {event && unidade && landscapeCardPair && (
        <Suspense fallback={<PageLoader />}>
          <FightCardLandscapeModal
            open={!!landscapeCardPair}
            onOpenChange={(v) => !v && setLandscapeCardPair(null)}
            registrationA={landscapeCardPair?.a ?? null}
            registrationB={landscapeCardPair?.b ?? null}
            event={{
              title: event.title,
              startsAt: event.startsAt,
              location: event.location ?? null,
              cardEdition: (event as { cardEdition?: string }).cardEdition ?? null,
            }}
            unidade={{
              name: unidade.name,
              logoUrl: (unidade as any).logoUrl || (unidade as any).logo || null,
            }}
            sponsors={(event as any).sponsors ?? []}
          />
        </Suspense>
      )}

      <div className="overflow-x-auto">
        <div className="flex gap-4 min-w-fit pb-2">
          {bracket.rounds.map((round: BracketRound) => (
            <div key={round.roundIndex} className="flex flex-col gap-3 min-w-[220px]">
              <div className="text-[10px] uppercase tracking-wider text-muted-foreground font-semibold px-1">
                {round.roundIndex === bracket.rounds.length - 1
                  ? "Final"
                  : `Rodada ${round.roundIndex + 1}`}
              </div>
              {round.matches.map((m: BracketMatch) => {
                const aName = labelOf(m.competitorA);
                const bName = labelOf(m.competitorB);
                const canCard = !!m.competitorA && !!m.competitorB && !!event && !!unidade;
                const isFinal = round.roundIndex === bracket.rounds.length - 1;
                return (
                  <div
                    key={m.matchId}
                    className="rounded-lg border border-card-border bg-card overflow-hidden"
                  >
                    <button
                      type="button"
                      disabled={!m.competitorA || !m.competitorB}
                      onClick={() => m.competitorA && handlePickWinner(m.matchId, m.competitorA)}
                      className={cn(
                        "w-full text-left px-3 py-2 text-sm border-b border-card-border transition-colors disabled:opacity-50 hover:bg-muted/40",
                        m.winner === m.competitorA && "bg-green-500/15 text-green-200",
                      )}
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="truncate">{aName}</span>
                        {m.winner === m.competitorA && (
                          <Crown
                            className={cn(
                              "w-3.5 h-3.5 flex-shrink-0",
                              isFinal ? "text-amber-400" : "text-green-400",
                            )}
                          />
                        )}
                      </div>
                    </button>
                    <button
                      type="button"
                      disabled={!m.competitorA || !m.competitorB}
                      onClick={() => m.competitorB && handlePickWinner(m.matchId, m.competitorB)}
                      className={cn(
                        "w-full text-left px-3 py-2 text-sm transition-colors disabled:opacity-50 hover:bg-muted/40",
                        m.winner === m.competitorB && "bg-green-500/15 text-green-200",
                      )}
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="truncate">{bName}</span>
                        {m.winner === m.competitorB && (
                          <Crown
                            className={cn(
                              "w-3.5 h-3.5 flex-shrink-0",
                              isFinal ? "text-amber-400" : "text-green-400",
                            )}
                          />
                        )}
                      </div>
                    </button>
                    {m.winner && (
                      <div className="px-3 py-1.5 bg-muted/30 border-t border-card-border flex items-center justify-between">
                        <Badge
                          variant="outline"
                          className="text-[9px] uppercase border-green-500/30 text-green-400"
                        >
                          Decidido
                        </Badge>
                        <button
                          className="text-[10px] text-muted-foreground hover:text-foreground"
                          onClick={() => handlePickWinner(m.matchId, undefined)}
                        >
                          limpar
                        </button>
                      </div>
                    )}
                    {canCard && (
                      <button
                        type="button"
                        onClick={() =>
                          setLandscapeCardPair({
                            a: regMap.get(m.competitorA as string),
                            b: regMap.get(m.competitorB as string),
                          })
                        }
                        className="w-full px-3 py-1.5 border-t border-card-border bg-orange-500/5 hover:bg-orange-500/10 text-[11px] font-semibold text-orange-300 inline-flex items-center justify-center gap-1.5 transition-colors"
                      >
                        <Swords className="w-3 h-3" />
                        Gerar card
                      </button>
                    )}
                  </div>
                );
              })}
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
