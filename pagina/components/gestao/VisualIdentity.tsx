"use client";

// Identidade visual do app do ImobGrowth (`ecosystem_configs`): nome, cor, logo e vídeo do login.
import { useQuery } from "@tanstack/react-query";
import { mutate, query } from "@/lib/imob-app/api";
import type { Obj } from "@/lib/gestao/mapping";
import { P } from "@/lib/gestao/product";

const ECOSYSTEM = P.ecosystem;
const KEY = ["visualIdentity", ECOSYSTEM];
const load = () => query<Obj | null>("system:getConfigByEcosystem", { ecosystem: ECOSYSTEM });

/** A mutation regrava a linha inteira: o que não muda volta como está. */
export async function saveVisualIdentity(patch: Obj) {
  const current = await load();
  if (!current) throw new Error("Não deu para ler a identidade visual atual.");
  const { logoUrl, videoUrl, primaryColor, monthlyPrice, setupFee, marginPercent, agendaOsFeatures } = current;
  await mutate("system:updateEcosystemVisuals", {
    ecosystem: ECOSYSTEM, logoUrl, videoUrl, primaryColor, monthlyPrice, setupFee, marginPercent, agendaOsFeatures, ...patch,
  });
}

export const useVisualIdentity = () => useQuery({ queryKey: KEY, queryFn: load });
