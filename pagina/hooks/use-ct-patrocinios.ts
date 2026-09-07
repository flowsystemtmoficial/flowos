"use client";

import { useCallback, useEffect, useState } from "react";
import type { CtPatrociniosPayload } from "@/lib/ct-patrocinios";

const REFRESH_MS = 120_000;

export function useCtPatrocinios(slug?: string) {
  const [data, setData] = useState<CtPatrociniosPayload | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const refresh = useCallback(async () => {
    try {
      const query = slug ? `?slug=${encodeURIComponent(slug)}` : "";
      const res = await fetch(`/api/ct-patrocinios${query}`);
      const json = await res.json();
      if (!res.ok || !json.success) {
        throw new Error(json.error || "Erro ao carregar patrocinadores.");
      }
      setData((prev) => {
        const next = json.data as CtPatrociniosPayload;
        // Evita re-render do carrossel se a lista não mudou.
        if (
          prev &&
          prev.ct._id === next.ct._id &&
          prev.sponsors.length === next.sponsors.length &&
          prev.sponsors.every((s, i) => s._id === next.sponsors[i]?._id)
        ) {
          return prev;
        }
        return next;
      });
      setError(null);
    } catch (err: unknown) {
      setError(err instanceof Error ? err.message : "Erro ao carregar patrocinadores.");
    } finally {
      setLoading(false);
    }
  }, [slug]);

  useEffect(() => {
    refresh();
    const id = setInterval(refresh, REFRESH_MS);
    return () => clearInterval(id);
  }, [refresh]);

  return { data, loading, error, refresh };
}
