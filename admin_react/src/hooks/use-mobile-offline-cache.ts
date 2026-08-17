import { useEffect, useState } from "react";
import { useAuth } from "@/hooks/use-auth";
import { isNativeApp } from "@/lib/platform";
import {
  loadOfflineCache,
  saveOfflineCache,
  type OfflineCacheKey,
} from "@/lib/mobile-offline-cache";

export function useMobileOfflineSnapshot<T>(
  cacheKey: OfflineCacheKey,
  liveData: T | undefined,
): T | undefined {
  const { user } = useAuth();

  useEffect(() => {
    if (!isNativeApp() || !user || liveData === undefined) return;
    void saveOfflineCache(cacheKey, liveData);
  }, [cacheKey, liveData, user]);

  if (liveData !== undefined) return liveData;
  return undefined;
}

export function useHydratedOfflineCache<T>(cacheKey: OfflineCacheKey): {
  data: T | null;
  savedAt: number | null;
  isHydrating: boolean;
} {
  const [cached, setCached] = useState<{
    data: T | null;
    savedAt: number | null;
    isHydrating: boolean;
  }>({ data: null, savedAt: null, isHydrating: isNativeApp() });

  useEffect(() => {
    if (!isNativeApp()) {
      setCached({ data: null, savedAt: null, isHydrating: false });
      return;
    }

    let cancelled = false;
    void loadOfflineCache<T>(cacheKey).then((result) => {
      if (cancelled) return;
      setCached({
        data: result?.data ?? null,
        savedAt: result?.savedAt ?? null,
        isHydrating: false,
      });
    });

    return () => {
      cancelled = true;
    };
  }, [cacheKey]);

  return cached;
}
