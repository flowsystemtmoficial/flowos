"use client";

// Varrer território: busca no Google Maps pela região do Triforce e pelo nicho em foco, e importa o que falta.
import { useQueryClient } from "@tanstack/react-query";
import { toast } from "sonner";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { useWorkspace } from "@/lib/gestao/business";
import { allNiches, str } from "@/lib/gestao/mapping";
import { useAln } from "@/lib/gestao/queries";
import { leadKey, type Place } from "../maps/lead";
import { P, type ProductId } from "@/lib/gestao/product";

// Palavra no nome do nicho em foco → segmento da busca.
const REAL_ESTATE_HINTS: [RegExp, string][] = [
  [/imobili/i, "Imobiliária"], [/corretor/i, "Corretor de imóveis"], [/construtor/i, "Construtora"], [/incorpora/i, "Incorporadora"],
  [/lotea/i, "Loteadora"], [/administra|aluguel|loca[cç]/i, "Administradora de imóveis"],
];
const RESTAURANT_HINTS: [RegExp, string][] = [
  [/pizz/i, "Pizzaria"], [/churrasc/i, "Churrascaria"], [/lanch|hamb|burger/i, "Lanchonete"], [/\bbar\b|bares/i, "Bar"],
  [/restaurante/i, "Restaurante"],
];
const MARTIAL_HINTS: [RegExp, string][] = [
  [/jiu/i, "Academia de jiu-jitsu"], [/muay/i, "Academia de muay thai"], [/box[e]?\b/i, "Academia de boxe"],
  [/karat/i, "Academia de karatê"], [/jud[oô]/i, "Academia de judô"], [/luta|marcia/i, "Academia de artes marciais"],
];
const SEARCH: Record<ProductId, { hints: [RegExp, string][]; fallback: string }> = {
  imobgrowth: { hints: REAL_ESTATE_HINTS, fallback: "Imobiliária" },
  chefgrowth: { hints: RESTAURANT_HINTS, fallback: "Restaurante" },
  fightgrowth: { hints: MARTIAL_HINTS, fallback: "Academia de artes marciais" },
};
const { hints: NICHE_HINTS, fallback: FALLBACK } = SEARCH[P.id];

export function useSweep() {
  const region = useAln<{ cidade?: string; estado?: string }>("getRegiao");
  const workspace = useWorkspace();
  const client = useQueryClient();
  const { busy, run } = useAction();

  const city = region.data?.cidade ? [region.data.cidade, region.data.estado].filter(Boolean).join(" - ") : "";
  const niche = str(allNiches(workspace.data?.market ?? null).find((n) => n.status === "foco")?.name).trim();
  const matched = NICHE_HINTS.filter(([hint]) => hint.test(niche)).map(([, segment]) => segment);
  // Nicho fora da lista é buscado pelo próprio nome.
  const segments = matched.length ? matched : [niche || FALLBACK];
  // Sem a região e o nicho carregados a busca sairia com o padrão errado.
  const ready = region.isSuccess && workspace.isSuccess;

  const sweepCity = (city: string) => {
    void run(async () => {
      const lists = await Promise.all(segments.map((segment) => query<Place[]>("gt_leads:searchPlaces", {
        niche: segment, city, query: `${segment} em ${city}`, productId: P.leadsProduct, requireWhatsapp: false,
      })));
      // Une os segmentos sem repetir a mesma empresa.
      const found = [...new Map(lists.flatMap((l) => l ?? []).map((p) => [leadKey(p), p])).values()];
      const missing = found.filter((p) => !p.alreadyImported);
      const result = missing.length
        ? await mutate<{ imported?: number; skipped?: number }>("gt_leads:importBatch", { leads: missing })
        : null;
      const imported = result?.imported ?? 0;
      await Promise.all([["gt_leads"], ["gt_leads:metrics"]].map((queryKey) => client.invalidateQueries({ queryKey })));
      toast.success(`${imported} leads novos, ${found.length - imported} já estavam no CRM.`);
    });
  };

  const sweep = () => {
    if (!city) return void toast.error("Preencha a cidade no Triforce, em Empresa › Região.");
    sweepCity(city);
  };

  return { sweep, sweepCity, segments, sweeping: busy, ready, target: [city || "sem cidade no Triforce", ...segments].join(" · ") };
}

export type Sweep = ReturnType<typeof useSweep>;
