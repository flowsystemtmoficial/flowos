"use client";

import { useCallback, useEffect, useState } from "react";
import type { OpemPublicData } from "@/lib/opem-event";

export function useOpemEvent() {
  const [data, setData] = useState<OpemPublicData | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const refresh = useCallback(async () => {
    try {
      const res = await fetch("/api/event-info", { cache: "no-store" });
      const json = await res.json();
      if (!res.ok || !json.success) {
        throw new Error(json.error || "Erro ao carregar dados do evento.");
      }
      setData(json.data);
      setError(null);
    } catch (err: unknown) {
      setError(err instanceof Error ? err.message : "Erro ao carregar dados do evento.");
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    refresh();
  }, [refresh]);

  const currentLot = data?.lots.find((lot) => lot._id === data.currentLotId) ?? null;

  return { data, currentLot, loading, error, refresh };
}
