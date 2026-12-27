"use client";

// Abordagem no WhatsApp: mensagem do funil presencial, contagem do dia e data do retorno.
import { useEffect, useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { parseFunnel } from "@/lib/imob-gestao/funnel";
import { INFRA_KEY, useAln } from "@/lib/imob-gestao/queries";
import { whatsappUrl } from "@/lib/imob-gestao/tenants";
import { DEFAULT_MESSAGE, fillMessage, loadApproached, saveApproached } from "../maps/lead";
import { FOLLOW_UP_MESSAGE, contactPatch, type Lead } from "./rules";

export function useOutreach() {
  const [approached, setApproached] = useState<string[]>([]);
  const [draft, setDraft] = useState<string | null>(null);
  const [product, setProduct] = useState("lotes");
  const { run } = useAction();

  useEffect(() => setApproached(loadApproached()), []);

  const funnels = (useAln<Record<string, unknown>[]>("listFunis").data ?? []).map(parseFunnel)
    .filter((f) => f.kind !== "modelo" && f.infra === INFRA_KEY && f.estrategia === "presencial");
  const funnel = funnels.find((f) => f.status === "rodando") ?? funnels[0];
  const template = draft ?? (funnel?.etapas.find((e) => e.nome.trim().toLowerCase() === "abordagem")?.notas || DEFAULT_MESSAGE);

  const message = (l: Lead) => fillMessage(l.status === "novo" ? template : FOLLOW_UP_MESSAGE, l, product);

  /** Link direto (e não window.open) para o navegador não bloquear como popup. */
  const link = (l: Lead) => {
    const url = whatsappUrl(l.whatsapp);
    return url ? `${url}?text=${encodeURIComponent(message(l))}` : null;
  };

  const contact = (l: Lead) => {
    const patch = contactPatch(l);
    if (!patch) return;
    if (!approached.includes(l.placeKey)) {
      const keys = [...loadApproached(), l.placeKey];
      setApproached(keys);
      saveApproached(keys);
    }
    void run(() => mutate("gt_leads:update", { id: l.id, ...patch }));
  };

  return { approachedToday: approached.length, template, setTemplate: setDraft, product, setProduct, message, link, contact };
}

export type Outreach = ReturnType<typeof useOutreach>;
