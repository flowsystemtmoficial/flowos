"use client";

// Feeds de atualização e builds do PDV Windows (`/api/grillflow/desktop`, só admin da plataforma).
// Mesmas regras do Triforce (frontend/lib/features/grillflow/data/grill_desktop_versions.dart).
import { useQuery } from "@tanstack/react-query";
import { useEffect } from "react";
import { query, rest } from "@/lib/imob-app/api";
import { compareVersions, type Overview } from "../restaurants/pdv";

export type Feed = {
  slug: string; version?: string | null; publishedAt?: string | null; bytes?: number;
  /** O manifesto aponta para um pacote que não está no servidor (upload interrompido). */
  broken?: boolean;
  history?: { version: string; publishedAt?: string | null }[];
  installer?: { name: string; version: string; bytes?: number; publishedAt?: string | null; url: string } | null;
};

export type BuildState = "na_fila" | "rodando" | "sucesso" | "falhou" | "cancelado";
export type PdvBuild = {
  id: number; slug: string; version: string; publish: boolean; state: BuildState; url?: string | null; createdAt?: string | null;
};
type Builds = { configured: boolean; runs: PdvBuild[] };

export const BUILD_STATES: Record<BuildState, { label: string; color: string }> = {
  na_fila: { label: "Na fila", color: "#94A3B8" },
  rodando: { label: "Compilando", color: "#F59E0B" },
  sucesso: { label: "Concluído", color: "#10B981" },
  falhou: { label: "Falhou", color: "#EF4444" },
  cancelado: { label: "Cancelado", color: "#94A3B8" },
};

export const isBuilding = (b: PdvBuild) => b.state === "na_fila" || b.state === "rodando";

export const isVersion = (v: string) => /^\d+\.\d+\.\d+$/.test(v);

/** Patch seguinte à maior versão conhecida (publicada ou de build recente); sem nenhuma, 1.0.0. */
export function nextVersion(known: (string | null | undefined)[]) {
  const best = known.filter((v): v is string => !!v && isVersion(v)).sort(compareVersions).at(-1);
  if (!best) return "1.0.0";
  const [major, minor, patch] = best.split(".").map(Number);
  return `${major}.${minor}.${patch + 1}`;
}

export const startBuild = (slug: string, version: string, publish: boolean) =>
  rest("POST", `/api/grillflow/desktop/${encodeURIComponent(slug)}/build`, { version, publish });

export function usePdvReleases() {
  const feeds = useQuery({
    queryKey: ["pdv:feeds"],
    queryFn: async () => (await rest<{ feeds?: Feed[] }>("GET", "/api/grillflow/desktop")).feeds ?? [],
    refetchInterval: 60_000,
  });
  const builds = useQuery({
    queryKey: ["pdv:builds"],
    queryFn: () => rest<Builds>("GET", "/api/grillflow/desktop/builds"),
    refetchInterval: (q) => (q.state.data?.runs.some(isBuilding) ? 15_000 : 60_000),
  });
  // Mesma chave e parâmetros da Sala de Controle, para as duas telas dividirem o cache.
  const overview = useQuery({
    queryKey: ["grill:pdvOverview"],
    queryFn: () => query<Overview>("grill:adminPdvOverview", { limit: 300 }),
    refetchInterval: 60_000,
  });

  // Build que publicou e terminou: a versão nova já está no servidor.
  const published = builds.data?.runs.filter((b) => b.publish && b.state === "sucesso").map((b) => b.id).join() ?? "";
  const { refetch } = feeds;
  useEffect(() => {
    if (published) void refetch();
  }, [published, refetch]);

  return { feeds, builds, overview };
}
