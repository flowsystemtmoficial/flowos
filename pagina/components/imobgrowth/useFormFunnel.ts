"use client";

import { useCallback, useRef } from "react";
import { trackImobEvent } from "@/lib/imobgrowth";

/** Funil do formulário nas Estatísticas: `ref` marca que ele apareceu na tela e `onFocus`, que começaram a preencher. */
export function useFormFunnel(slug: string) {
  const observer = useRef<IntersectionObserver | null>(null);
  const started = useRef(false);
  const ref = useCallback(
    (node: HTMLFormElement | null) => {
      observer.current?.disconnect();
      if (!node || typeof IntersectionObserver === "undefined") return;
      observer.current = new IntersectionObserver(
        (entries) => {
          if (!entries.some((e) => e.isIntersecting)) return;
          observer.current?.disconnect();
          trackImobEvent(slug, { type: "form_view" });
        },
        { threshold: 0.3 },
      );
      observer.current.observe(node);
    },
    [slug],
  );
  const onFocus = useCallback(() => {
    if (started.current) return;
    started.current = true;
    trackImobEvent(slug, { type: "form_start" });
  }, [slug]);
  return { ref, onFocus };
}
