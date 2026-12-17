"use client";

import { useEffect, useMemo, useState } from "react";
import Link from "next/link";
import { motion } from "motion/react";
import {
  ArrowLeft,
  Loader2,
  Trophy,
  Search,
  Users,
  Share2,
  Check,
  Medal,
  Sparkles,
  ChevronLeft,
  ChevronRight,
  ListFilter,
  Layers,
} from "lucide-react";
import { BracketDiagram } from "@/components/on-itapipoca/bracket-view";
import { evento } from "@/app/(sites)/on-itapipoca/data/event";
import type { OpemPublicBracketsData, PublicBracket, BracketCompetitor } from "@/lib/opem-event";

const MODALIDADES = ["Todas", "GI", "NO-GI", "Kids", "Absoluto"] as const;
const FAIXAS = [
  "Todas",
  "Branca",
  "Cinza",
  "Amarela",
  "Laranja",
  "Verde",
  "Azul",
  "Roxa",
  "Marrom",
  "Preta",
] as const;

function parseDivisionMeta(key: string, label: string) {
  const parts = key.split("|");
  const modRaw = parts[0]?.trim().toUpperCase() || "";
  const genRaw = parts[1]?.trim().toUpperCase() || "";
  const beltRaw = parts[2]?.trim().toUpperCase() || "";
  const weightRaw = parts[3]?.trim().toUpperCase() || "";
  const ageRaw = parts[4]?.trim().toUpperCase() || "";

  let category = "GI";
  if (modRaw.includes("NO-GI") || modRaw.includes("NOGI") || key.includes("NO-GI")) {
    category = "NO-GI";
  } else if (modRaw.includes("ABSOLUTO") || key.includes("ABSOLUTO")) {
    category = "Absoluto";
  } else if (
    modRaw.includes("KIDS") ||
    key.includes("KIDS") ||
    ageRaw.includes("ANOS") ||
    ageRaw.includes("INFANTIL") ||
    ageRaw.includes("JUVENIL") ||
    ["CINZA", "AMARELA", "LARANJA", "VERDE"].includes(beltRaw)
  ) {
    category = "Kids";
  }

  let gender = "Masculino";
  if (genRaw.includes("FEM") || key.includes("FEMININO")) {
    gender = "Feminino";
  }

  return {
    category,
    gender,
    belt: beltRaw,
    weight: weightRaw,
    age: ageRaw,
  };
}

function getBeltColor(belt: string) {
  const b = belt.toLowerCase();
  if (b.includes("branca")) return "#F8FAFC";
  if (b.includes("cinza")) return "#94A3B8";
  if (b.includes("amarela")) return "#EAB308";
  if (b.includes("laranja")) return "#F97316";
  if (b.includes("verde")) return "#16A34A";
  if (b.includes("azul")) return "#2563EB";
  if (b.includes("roxa")) return "#9333EA";
  if (b.includes("marrom")) return "#78350F";
  if (b.includes("preta")) return "#0F172A";
  return "#64748B";
}

function extractCompetitors(bracket: PublicBracket["bracket"]): BracketCompetitor[] {
  const map = new Map<string, BracketCompetitor>();
  for (const round of bracket.rounds || []) {
    for (const match of round.matches || []) {
      if (match.competitorA?.id) map.set(match.competitorA.id, match.competitorA);
      if (match.competitorB?.id) map.set(match.competitorB.id, match.competitorB);
    }
  }
  return Array.from(map.values());
}

export default function ChavesPage() {
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [data, setData] = useState<OpemPublicBracketsData | null>(null);
  const [selectedKey, setSelectedKey] = useState("");
  const [searchQuery, setSearchQuery] = useState("");
  const [categoryFilter, setCategoryFilter] = useState<string>("Todas");
  const [beltFilter, setBeltFilter] = useState<string>("Todas");
  const [genderFilter, setGenderFilter] = useState<string>("Todos");
  const [copiedLink, setCopiedLink] = useState(false);
  const [mobileTab, setMobileTab] = useState<"chave" | "divisoes">("chave");

  useEffect(() => {
    fetch("/api/brackets")
      .then((res) => res.json())
      .then((json) => {
        if (!json.success) throw new Error(json.error || "Erro ao carregar chaves");
        setData(json.data as OpemPublicBracketsData);

        // Se houver hash na URL, tenta selecionar a chave
        if (typeof window !== "undefined" && window.location.hash) {
          const hashKey = decodeURIComponent(window.location.hash.replace("#", ""));
          const found = (json.data?.brackets as PublicBracket[] | undefined)?.find(
            (b) => b.divisionKey === hashKey
          );
          if (found) {
            setSelectedKey(found.divisionKey);
            return;
          }
        }

        const first = json.data?.brackets?.[0]?.divisionKey as string | undefined;
        if (first) setSelectedKey(first);
      })
      .catch((err: unknown) => {
        setError(err instanceof Error ? err.message : "Erro ao carregar chaves");
      })
      .finally(() => setLoading(false));
  }, []);

  const brackets = useMemo(() => data?.brackets || [], [data]);

  // Filtragem avançada das chaves
  const filteredBrackets = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();

    return brackets.filter((b) => {
      const meta = parseDivisionMeta(b.divisionKey, b.divisionLabel);

      // Filtro de modalidade
      if (categoryFilter !== "Todas" && meta.category !== categoryFilter) {
        return false;
      }

      // Filtro de gênero
      if (genderFilter !== "Todos" && meta.gender !== genderFilter) {
        return false;
      }

      // Filtro de faixa
      if (beltFilter !== "Todas") {
        const bUpper = beltFilter.toUpperCase();
        if (!meta.belt.includes(bUpper) && !b.divisionLabel.toUpperCase().includes(bUpper)) {
          return false;
        }
      }

      // Filtro de texto por atleta, academia ou nome da divisão
      if (q.length > 0) {
        const labelMatches = b.divisionLabel.toLowerCase().includes(q);
        const competitors = extractCompetitors(b.bracket);
        const athleteMatches = competitors.some(
          (c) =>
            c.name.toLowerCase().includes(q) ||
            (c.academy && c.academy.toLowerCase().includes(q))
        );
        if (!labelMatches && !athleteMatches) {
          return false;
        }
      }

      return true;
    });
  }, [brackets, searchQuery, categoryFilter, genderFilter, beltFilter]);

  // Mantém a chave selecionada alinhada aos filtros
  useEffect(() => {
    if (filteredBrackets.length > 0) {
      const stillExists = filteredBrackets.some((b) => b.divisionKey === selectedKey);
      if (!stillExists) {
        setSelectedKey(filteredBrackets[0].divisionKey);
      }
    }
  }, [filteredBrackets, selectedKey]);

  const selectedBracket = useMemo(
    () => brackets.find((b) => b.divisionKey === selectedKey) ?? null,
    [brackets, selectedKey]
  );

  const selectedCompetitors = useMemo(
    () => (selectedBracket ? extractCompetitors(selectedBracket.bracket) : []),
    [selectedBracket]
  );

  // Calcula campeão e finalistas
  const podium = useMemo(() => {
    if (!selectedBracket) return null;
    const rounds = selectedBracket.bracket.rounds || [];
    if (rounds.length === 0) return null;

    const finalRound = rounds[rounds.length - 1];
    const finalMatch = finalRound?.matches?.[0];
    if (!finalMatch || !finalMatch.winnerId) return null;

    const winnerId = finalMatch.winnerId;
    const compA = finalMatch.competitorA;
    const compB = finalMatch.competitorB;

    const champion = compA?.id === winnerId ? compA : compB?.id === winnerId ? compB : null;
    const vice = compA?.id === winnerId ? compB : compB?.id === winnerId ? compA : null;

    return { champion, vice };
  }, [selectedBracket]);

  const currentIndex = useMemo(
    () => filteredBrackets.findIndex((b) => b.divisionKey === selectedKey),
    [filteredBrackets, selectedKey]
  );
  const hasPrev = currentIndex > 0;
  const hasNext = currentIndex >= 0 && currentIndex < filteredBrackets.length - 1;

  const handleSelectBracket = (divisionKey: string) => {
    setSelectedKey(divisionKey);
    setMobileTab("chave");
    if (typeof window !== "undefined") {
      window.location.hash = encodeURIComponent(divisionKey);
      setTimeout(() => {
        document.getElementById("detalhe-chave")?.scrollIntoView({ behavior: "smooth", block: "start" });
      }, 50);
    }
  };

  const handlePrevBracket = () => {
    if (!hasPrev) return;
    handleSelectBracket(filteredBrackets[currentIndex - 1].divisionKey);
  };

  const handleNextBracket = () => {
    if (!hasNext) return;
    handleSelectBracket(filteredBrackets[currentIndex + 1].divisionKey);
  };

  const handleCopyLink = () => {
    if (typeof window === "undefined" || !selectedKey) return;
    const url = `${window.location.origin}/on-itapipoca/chaves#${encodeURIComponent(selectedKey)}`;
    navigator.clipboard.writeText(url);
    setCopiedLink(true);
    setTimeout(() => setCopiedLink(false), 2500);
  };

  return (
    <div className="theme-on-itapipoca min-h-screen bg-background text-foreground antialiased selection:bg-blood selection:text-primary-foreground">
      <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_50%_15%,transparent,var(--background)_80%)] z-0 pointer-events-none" />
      <div className="grain-overlay pointer-events-none absolute inset-0 opacity-[0.05] mix-blend-overlay z-0" />

      {/* Topo do Header */}
      <header className="relative z-10 border-b border-border/60 bg-black/40 backdrop-blur-md">
        <div className="mx-auto flex max-w-7xl items-center justify-between px-6 py-4">
          <Link
            href="/on-itapipoca"
            className="inline-flex items-center gap-2 text-xs tracking-widest text-muted-foreground uppercase transition-colors hover:text-foreground"
          >
            <ArrowLeft className="size-4" /> Voltar ao site
          </Link>
          <div className="flex items-center gap-3">
            <Link
              href="/on-itapipoca/placar"
              className="inline-flex items-center gap-1.5 rounded-full border border-gold/60 bg-gold/20 px-3.5 py-1 text-[11px] font-black text-gold uppercase tracking-wider transition hover:bg-gold/30"
            >
              <Trophy className="size-3.5" /> Placar TV
            </Link>
            <span className="hidden sm:inline-flex items-center gap-1.5 rounded-full border border-gold/40 bg-gold/10 px-3 py-1 text-[11px] font-bold text-gold uppercase tracking-wider">
              <Sparkles className="size-3" /> Chaveamento Oficial
            </span>
            <Link
              href="/on-itapipoca/cadastro"
              className="hidden font-display bg-blood px-4 py-1.5 text-sm tracking-widest text-primary-foreground uppercase transition-colors hover:bg-blood-glow sm:inline-block"
            >
              Inscrição
            </Link>
          </div>
        </div>
      </header>

      <main className="relative z-10 mx-auto max-w-7xl px-4 py-8 sm:px-6 sm:py-12">
        {/* Título e Apresentação */}
        <motion.div initial={{ opacity: 0, y: 14 }} animate={{ opacity: 1, y: 0 }} className="mb-8">
          <div className="flex flex-wrap items-center justify-between gap-4">
            <div>
              <p className="text-xs tracking-[0.35em] text-blood uppercase font-bold">
                {evento.nome} {evento.edicao}
              </p>
              <h1 className="font-display mt-1 text-3xl sm:text-5xl uppercase tracking-wide text-foreground">
                Chaves de Luta
              </h1>
              <p className="mt-2 text-sm text-muted-foreground max-w-xl">
                Consulte as divisões, confronte os horários e acompanhe os chaveamentos oficiais com fotos
                dos atletas e resultados em tempo real.
              </p>
            </div>
            {brackets.length > 0 && (
              <div className="flex items-center gap-3">
                <div className="rounded-xl border border-border/80 bg-card/60 px-4 py-2.5 backdrop-blur-sm">
                  <div className="text-xs text-muted-foreground uppercase tracking-wider">Divisões</div>
                  <div className="font-display text-2xl text-gold">{brackets.length}</div>
                </div>
              </div>
            )}
          </div>
        </motion.div>

        {/* Barra de Pesquisa e Filtros */}
        <div className="mb-8 space-y-4 rounded-2xl border border-border/80 bg-card/40 p-4 sm:p-6 backdrop-blur-md">
          {/* Input de Busca */}
          <div className="relative">
            <Search className="absolute left-4 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
            <input
              type="text"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder="Buscar por nome do atleta, academia ou divisão (Ex: Alfonso, DGT, Azul, Leve)..."
              className="w-full rounded-xl border border-border/70 bg-background/80 py-3 pl-11 pr-4 text-sm text-foreground placeholder:text-muted-foreground focus:border-gold focus:outline-none focus:ring-1 focus:ring-gold"
            />
            {searchQuery && (
              <button
                type="button"
                onClick={() => setSearchQuery("")}
                className="absolute right-4 top-1/2 -translate-y-1/2 text-xs text-muted-foreground hover:text-foreground"
              >
                Limpar
              </button>
            )}
          </div>

          {/* Linha de Filtros Rápidos */}
          <div className="flex flex-wrap items-center gap-2 pt-1 border-t border-border/40">
            {/* Modalidades */}
            <div className="flex items-center gap-1.5 overflow-x-auto pb-1 max-w-full no-scrollbar">
              {MODALIDADES.map((cat) => (
                <button
                  key={cat}
                  type="button"
                  onClick={() => setCategoryFilter(cat)}
                  className={`rounded-lg px-3 py-1.5 text-xs font-semibold uppercase tracking-wider transition-all shrink-0 ${categoryFilter === cat
                    ? "bg-blood text-white shadow-sm"
                    : "bg-white/5 text-muted-foreground hover:bg-white/10 hover:text-foreground border border-border/50"
                    }`}
                >
                  {cat}
                </button>
              ))}
            </div>

            <div className="h-5 w-px bg-border/60 mx-1 hidden sm:block" />

            {/* Gênero */}
            <div className="flex items-center gap-1.5">
              {["Todos", "Masculino", "Feminino"].map((g) => (
                <button
                  key={g}
                  type="button"
                  onClick={() => setGenderFilter(g)}
                  className={`rounded-lg px-2.5 py-1.5 text-xs font-medium transition-all ${genderFilter === g
                    ? "bg-gold/20 text-gold border border-gold/40 font-bold"
                    : "bg-white/5 text-muted-foreground hover:text-foreground border border-border/40"
                    }`}
                >
                  {g === "Masculino" ? "♂ Masc" : g === "Feminino" ? "♀ Fem" : "Todos os Sexos"}
                </button>
              ))}
            </div>

            <div className="h-5 w-px bg-border/60 mx-1 hidden sm:block" />

            {/* Faixas */}
            <div className="flex items-center gap-1 overflow-x-auto pb-1 max-w-full no-scrollbar">
              {FAIXAS.map((faixa) => {
                const isSelected = beltFilter === faixa;
                const dotColor = faixa !== "Todas" ? getBeltColor(faixa) : null;
                return (
                  <button
                    key={faixa}
                    type="button"
                    onClick={() => setBeltFilter(faixa)}
                    className={`inline-flex items-center gap-1.5 rounded-lg px-2.5 py-1 text-[11px] font-medium transition-all shrink-0 ${isSelected
                      ? "bg-zinc-800 text-white border border-gold/60 font-bold"
                      : "bg-white/5 text-muted-foreground hover:text-foreground border border-border/30"
                      }`}
                  >
                    {dotColor && (
                      <span
                        className="size-2 rounded-full border border-black/40"
                        style={{ backgroundColor: dotColor }}
                      />
                    )}
                    {faixa}
                  </button>
                );
              })}
            </div>
          </div>
        </div>

        {/* Conteúdo Principal */}
        {loading ? (
          <div className="flex flex-col items-center justify-center py-24 text-center rounded-2xl border border-border/60 bg-card/20">
            <Loader2 className="mb-4 size-10 animate-spin text-blood" />
            <h3 className="font-display text-xl uppercase tracking-wider text-foreground">
              Carregando Chaveamentos
            </h3>
            <p className="text-sm text-muted-foreground mt-1">
              Buscando chaves e atletas confirmados...
            </p>
          </div>
        ) : error ? (
          <div className="rounded-2xl border border-blood/40 bg-blood/10 p-8 text-center">
            <p className="text-sm font-semibold text-blood">{error}</p>
            <button
              onClick={() => window.location.reload()}
              className="mt-4 rounded-lg bg-blood px-4 py-2 text-xs font-bold text-white uppercase tracking-wider"
            >
              Tentar novamente
            </button>
          </div>
        ) : brackets.length === 0 ? (
          <div className="flex flex-col items-center justify-center py-24 text-center rounded-2xl border border-border/60 bg-card/20">
            <Trophy className="mb-4 size-12 text-gold/60" />
            <h2 className="font-display text-2xl uppercase tracking-wide">Chaves em Breve</h2>
            <p className="mt-2 max-w-md text-sm text-muted-foreground">
              A organização está finalizando o sorteio dos confrontos. Assim que forem homologados,
              eles aparecerão aqui automaticamente.
            </p>
          </div>
        ) : filteredBrackets.length === 0 ? (
          <div className="rounded-2xl border border-border/60 bg-card/20 p-12 text-center">
            <Search className="mx-auto mb-3 size-8 text-muted-foreground" />
            <h3 className="text-base font-bold text-foreground">Nenhuma chave encontrada</h3>
            <p className="mt-1 text-xs text-muted-foreground">
              Tente ajustar os termos de busca ou remover os filtros aplicados.
            </p>
            <button
              type="button"
              onClick={() => {
                setSearchQuery("");
                setCategoryFilter("Todas");
                setBeltFilter("Todas");
                setGenderFilter("Todos");
              }}
              className="mt-4 rounded-lg border border-gold/40 bg-gold/10 px-4 py-2 text-xs font-bold text-gold uppercase tracking-wider"
            >
              Limpar todos os filtros
            </button>
          </div>
        ) : (
          <div>
            {/* Alternador Mobile entre Ver Chave e Lista de Categorias */}
            <div className="lg:hidden mb-6 flex items-center gap-2 rounded-xl bg-card/60 p-1.5 border border-border/80 backdrop-blur-md">
              <button
                type="button"
                onClick={() => {
                  setMobileTab("chave");
                  document.getElementById("detalhe-chave")?.scrollIntoView({ behavior: "smooth", block: "start" });
                }}
                className={`flex-1 py-2.5 rounded-lg text-xs font-bold uppercase tracking-wider flex items-center justify-center gap-2 transition-all ${mobileTab === "chave"
                  ? "bg-gold text-black shadow-md font-extrabold"
                  : "text-muted-foreground hover:text-foreground"
                  }`}
              >
                <Trophy className="size-4" /> Chave Selecionada
              </button>
              <button
                type="button"
                onClick={() => setMobileTab("divisoes")}
                className={`flex-1 py-2.5 rounded-lg text-xs font-bold uppercase tracking-wider flex items-center justify-center gap-2 transition-all ${mobileTab === "divisoes"
                  ? "bg-blood text-white shadow-md font-extrabold"
                  : "text-muted-foreground hover:text-foreground"
                  }`}
              >
                <Users className="size-4" /> Todas as Divisões ({filteredBrackets.length})
              </button>
            </div>

            <div className="grid grid-cols-1 lg:grid-cols-12 gap-8 items-start">
              {/* Coluna Esquerda: Lista de Divisões */}
              <div className={`${mobileTab === "divisoes" ? "block" : "hidden"} lg:block lg:col-span-4 space-y-2`}>
                <div className="flex items-center justify-between pb-2">
                  <span className="text-xs font-bold text-muted-foreground uppercase tracking-wider">
                    Divisões Disponíveis ({filteredBrackets.length})
                  </span>
                  <span className="text-[11px] text-muted-foreground lg:hidden">Toque p/ ver a chave</span>
                </div>
                <div className="space-y-2 max-h-[680px] overflow-y-auto pr-1 no-scrollbar">
                  {filteredBrackets.map((item) => {
                    const isSelected = item.divisionKey === selectedKey;
                    const meta = parseDivisionMeta(item.divisionKey, item.divisionLabel);
                    const competitors = extractCompetitors(item.bracket);
                    const beltColor = getBeltColor(meta.belt);

                    return (
                      <button
                        key={item.divisionKey}
                        type="button"
                        onClick={() => handleSelectBracket(item.divisionKey)}
                        className={`w-full text-left rounded-xl p-3.5 transition-all border ${isSelected
                          ? "border-gold bg-gradient-to-r from-gold/20 via-gold/10 to-transparent shadow-lg shadow-gold/5"
                          : "border-border/60 bg-card/40 hover:bg-card hover:border-border"
                          }`}
                      >
                        <div className="flex items-center justify-between gap-2">
                          <span className="text-[10px] font-bold uppercase tracking-widest text-blood">
                            {meta.category}
                          </span>
                          <span className="inline-flex items-center gap-1 text-[11px] text-muted-foreground">
                            <Users className="size-3" /> {competitors.length} atletas
                          </span>
                        </div>
                        <h4
                          className={`font-display mt-1 text-sm uppercase tracking-wide leading-tight ${isSelected ? "text-gold font-bold" : "text-foreground"
                            }`}
                        >
                          {item.divisionLabel}
                        </h4>
                        <div className="mt-2.5 flex items-center gap-2">
                          <span
                            className="inline-flex items-center gap-1 rounded px-2 py-0.5 text-[10px] font-bold border border-black/40 text-white"
                            style={{ backgroundColor: beltColor }}
                          >
                            Faixa {meta.belt || "Geral"}
                          </span>
                          <span className="text-[10px] text-muted-foreground">
                            {meta.gender === "Feminino" ? "♀ Feminino" : "♂ Masculino"}
                          </span>
                        </div>
                      </button>
                    );
                  })}
                </div>
              </div>

              {/* Coluna Direita: Detalhe do Chaveamento Selecionado */}
              <div id="detalhe-chave" className={`${mobileTab === "chave" ? "block" : "hidden"} lg:block lg:col-span-8 space-y-6`}>
                {selectedBracket && (
                  <div className="rounded-2xl border border-border/80 bg-card/50 p-6 sm:p-8 backdrop-blur-md shadow-xl">
                    {/* Seletor Rápido de Categoria no Mobile */}
                    <div className="lg:hidden mb-5 pb-4 border-b border-border/60 space-y-2.5">
                      <div className="flex items-center justify-between gap-2">
                        <span className="text-[11px] font-bold uppercase tracking-wider text-muted-foreground">
                          Trocar Categoria:
                        </span>
                        <div className="flex items-center gap-1.5">
                          <button
                            type="button"
                            onClick={handlePrevBracket}
                            disabled={!hasPrev}
                            className="inline-flex items-center gap-1 rounded-lg border border-border/70 bg-white/5 px-2.5 py-1 text-xs font-semibold text-foreground disabled:opacity-30 disabled:pointer-events-none"
                          >
                            <ChevronLeft className="size-3.5" /> Anterior
                          </button>
                          <button
                            type="button"
                            onClick={handleNextBracket}
                            disabled={!hasNext}
                            className="inline-flex items-center gap-1 rounded-lg border border-border/70 bg-white/5 px-2.5 py-1 text-xs font-semibold text-foreground disabled:opacity-30 disabled:pointer-events-none"
                          >
                            Próxima <ChevronRight className="size-3.5" />
                          </button>
                        </div>
                      </div>

                      <select
                        value={selectedKey}
                        onChange={(e) => handleSelectBracket(e.target.value)}
                        className="w-full rounded-xl border border-gold/50 bg-black/80 px-3 py-2.5 text-xs font-bold text-gold uppercase tracking-wider focus:outline-none focus:ring-1 focus:ring-gold"
                      >
                        {filteredBrackets.map((b) => (
                          <option key={b.divisionKey} value={b.divisionKey} className="bg-zinc-950 text-white">
                            {b.divisionLabel}
                          </option>
                        ))}
                      </select>
                    </div>

                    {/* Cabeçalho da Chave */}
                    <div className="flex flex-wrap items-start justify-between gap-4 pb-6 border-b border-border/60">
                      <div>
                        <div className="inline-flex items-center gap-2 mb-2">
                          <span className="rounded bg-blood/15 text-blood border border-blood/30 px-2 py-0.5 text-[10px] font-extrabold uppercase tracking-wider">
                            {parseDivisionMeta(selectedBracket.divisionKey, selectedBracket.divisionLabel).category}
                          </span>
                          <span className="rounded bg-gold/15 text-gold border border-gold/30 px-2 py-0.5 text-[10px] font-extrabold uppercase tracking-wider">
                            Faixa {parseDivisionMeta(selectedBracket.divisionKey, selectedBracket.divisionLabel).belt}
                          </span>
                        </div>
                        <h2 className="font-display text-2xl sm:text-3xl uppercase tracking-wide text-foreground">
                          {selectedBracket.divisionLabel}
                        </h2>
                        <p className="text-xs text-muted-foreground mt-1">
                          {selectedCompetitors.length} atletas inscritos nesta chave oficial
                        </p>
                      </div>

                      {/* Botão de Compartilhar Link da Chave */}
                      <button
                        type="button"
                        onClick={handleCopyLink}
                        className="inline-flex items-center gap-2 rounded-xl border border-border/80 bg-white/5 px-4 py-2 text-xs font-bold text-foreground transition-all hover:bg-white/10 hover:border-gold/60"
                      >
                        {copiedLink ? (
                          <>
                            <Check className="size-4 text-emerald-400" /> Link Copiado!
                          </>
                        ) : (
                          <>
                            <Share2 className="size-4 text-gold" /> Compartilhar Chave
                          </>
                        )}
                      </button>
                    </div>

                    {/* Banner de Pódio Oficial (se houver campeão) */}
                    {podium && podium.champion && (
                      <div className="my-6 rounded-xl border border-gold/40 bg-gradient-to-r from-gold/15 via-gold/5 to-transparent p-4 sm:p-5">
                        <div className="flex items-center gap-2 text-gold font-bold text-xs uppercase tracking-widest mb-3">
                          <Trophy className="size-4" /> Pódio Oficial da Categoria
                        </div>
                        <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                          <div className="flex items-center gap-3 bg-black/40 p-3 rounded-lg border border-gold/30">
                            <span className="text-2xl">🥇</span>
                            <div className="min-w-0 flex-1">
                              <span className="text-[10px] uppercase tracking-wider text-gold font-bold block">
                                1º Lugar — Campeão
                              </span>
                              <span className="text-sm font-bold text-foreground block truncate">
                                {podium.champion.name}
                              </span>
                              {podium.champion.academy && (
                                <span className="text-[11px] text-muted-foreground block truncate">
                                  {podium.champion.academy}
                                </span>
                              )}
                            </div>
                          </div>

                          {podium.vice && (
                            <div className="flex items-center gap-3 bg-black/40 p-3 rounded-lg border border-border/40">
                              <span className="text-2xl">🥈</span>
                              <div className="min-w-0 flex-1">
                                <span className="text-[10px] uppercase tracking-wider text-muted-foreground font-bold block">
                                  2º Lugar — Vice-Campeão
                                </span>
                                <span className="text-sm font-bold text-foreground block truncate">
                                  {podium.vice.name}
                                </span>
                                {podium.vice.academy && (
                                  <span className="text-[11px] text-muted-foreground block truncate">
                                    {podium.vice.academy}
                                  </span>
                                )}
                              </div>
                            </div>
                          )}
                        </div>
                      </div>
                    )}

                    {/* Diagrama Interativo do Chaveamento */}
                    <div className="pt-4">
                      <BracketDiagram bracket={selectedBracket.bracket} />
                    </div>
                  </div>
                )}
              </div>
            </div>
          </div>
        )}
      </main>
    </div>
  );
}
