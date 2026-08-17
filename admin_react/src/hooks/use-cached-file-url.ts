import { useEffect } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { isBundledOrPublicImageSrc } from "@/lib/modalityPresets";
import { useFileUrlCacheOptional } from "@/hooks/use-file-url-cache";

export function useCachedFileUrl(storageId: string | undefined) {
  const cache = useFileUrlCacheOptional();
  const { token } = useAuth();

  const isStorageId = Boolean(storageId && !isBundledOrPublicImageSrc(storageId));

  useEffect(() => {
    if (cache && isStorageId && storageId) {
      cache.registerStorageId(storageId);
    }
  }, [cache, isStorageId, storageId]);

  const fallbackUrl = useQuery(
    api.auth.getFileUrl,
    isStorageId && token && !cache ? { token, storageId: storageId! } : "skip",
  );

  if (!storageId) return undefined;
  if (!isStorageId) return storageId;
  if (cache) return cache.getUrl(storageId);
  return fallbackUrl;
}
