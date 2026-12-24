"use client";

// Prévia ao vivo do painel: o estúdio (/painel/site) abre o site num iframe com ?previa=1
// e envia as mudanças ainda não salvas. Só vale dentro de iframe e vindo da mesma origem.
import { useEffect, useState } from "react";
import type { ImobTenant } from "@/lib/imobgrowth";

export const PREVIEW_READY = "imob-preview-ready";
export const PREVIEW_DATA = "imob-preview";

const FIELDS = ["name", "logoUrl", "primaryColor", "about", "city", "whatsapp", "creci", "creciState", "bannerUrl", "bannerLink"] as const;

export function useImobPreview(saved: ImobTenant): ImobTenant {
  const [draft, setDraft] = useState<Partial<ImobTenant> | null>(null);
  useEffect(() => {
    if (window.parent === window || !new URLSearchParams(window.location.search).has("previa")) return;
    const onMessage = (e: MessageEvent) => {
      if (e.origin !== window.location.origin || e.data?.type !== PREVIEW_DATA) return;
      const data = (e.data.tenant ?? {}) as Record<string, unknown>;
      setDraft(Object.fromEntries(FIELDS.filter((k) => typeof data[k] === "string").map((k) => [k, data[k]])) as Partial<ImobTenant>);
    };
    window.addEventListener("message", onMessage);
    window.parent.postMessage({ type: PREVIEW_READY }, window.location.origin);
    return () => window.removeEventListener("message", onMessage);
  }, []);
  // Nome vazio no formulário não apaga o nome do site.
  return draft ? { ...saved, ...draft, name: draft.name || saved.name } : saved;
}
