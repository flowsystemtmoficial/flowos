"use client";

import { useEffect, useMemo, useState } from "react";
import Link from "next/link";
import { motion } from "motion/react";
import { ArrowLeft, Loader2, Trophy } from "lucide-react";
import { BracketDiagram, BracketFilters } from "@/components/on-itapipoca/bracket-view";
import { evento } from "@/app/on-itapipoca/data/event";
import type { OpemPublicBracketsData } from "@/lib/opem-event";

export default function ChavesPage() {
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [data, setData] = useState<OpemPublicBracketsData | null>(null);
  const [selectedKey, setSelectedKey] = useState("");

  useEffect(() => {
    fetch("/api/brackets")
      .then((res) => res.json())
      .then((json) => {
        if (!json.success) throw new Error(json.error || "Erro ao carregar chaves");
        setData(json.data as OpemPublicBracketsData);
        const first = json.data?.brackets?.[0]?.divisionKey as string | undefined;
        if (first) setSelectedKey(first);
      })
      .catch((err: unknown) => {
        setError(err instanceof Error ? err.message : "Erro ao carregar chaves");
      })
      .finally(() => setLoading(false));
  }, []);

  const selectedBracket = useMemo(
    () => data?.brackets.find((b) => b.divisionKey === selectedKey) ?? null,
    [data, selectedKey]
  );

  return (
    <div className="theme-on-itapipoca min-h-screen bg-background text-foreground antialiased selection:bg-blood selection:text-primary-foreground">
      <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_50%_20%,transparent,var(--background)_80%)] z-0" />
      <div className="grain-overlay pointer-events-none absolute inset-0 opacity-[0.05] mix-blend-overlay z-0" />

      <div className="relative z-10 mx-auto max-w-6xl px-6 py-10 sm:py-14">
        <Link
          href="/on-itapipoca"
          className="mb-8 inline-flex items-center gap-2 text-xs tracking-widest text-muted-foreground uppercase transition-colors hover:text-foreground"
        >
          <ArrowLeft className="size-4" /> Voltar ao site do evento
        </Link>

        <motion.div initial={{ opacity: 0, y: 16 }} animate={{ opacity: 1, y: 0 }}>
          <p className="mb-3 text-xs tracking-[0.35em] text-blood uppercase">Torneio</p>
          <h1 className="font-display text-4xl leading-[0.95] uppercase tracking-wide sm:text-5xl">
            Chaves de Luta
          </h1>
          <p className="mt-4 max-w-2xl text-sm leading-relaxed text-muted-foreground">
            Acompanhe os chaveamentos oficiais do {evento.nome} {evento.edicao}. As chaves são publicadas
            após a organização confirmar as divisões.
          </p>
        </motion.div>

        <div className="mt-10 border border-border bg-card/30 p-6 sm:p-8">
          {loading ? (
            <div className="flex flex-col items-center py-16 text-center">
              <Loader2 className="mb-3 size-8 animate-spin text-blood" />
              <p className="text-sm text-muted-foreground">Carregando chaveamentos...</p>
            </div>
          ) : error ? (
            <p className="text-sm text-blood">{error}</p>
          ) : !data?.brackets?.length ? (
            <div className="flex flex-col items-center py-16 text-center">
              <Trophy className="mb-4 size-10 text-gold/60" />
              <h2 className="font-display text-xl uppercase tracking-wide">Chaves em breve</h2>
              <p className="mt-2 max-w-md text-sm text-muted-foreground">
                Ainda não há chaveamentos publicados. Volte após o fechamento das inscrições.
              </p>
            </div>
          ) : (
            <div className="space-y-6">
              <BracketFilters brackets={data.brackets} selectedKey={selectedKey} onSelect={setSelectedKey} />
              {selectedBracket && (
                <div className="rounded-xl border border-border/60 bg-background/40 p-4 sm:p-6">
                  <h2 className="font-display mb-6 text-xl uppercase tracking-wide text-foreground">
                    {selectedBracket.divisionLabel}
                  </h2>
                  <BracketDiagram bracket={selectedBracket.bracket} />
                </div>
              )}
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
