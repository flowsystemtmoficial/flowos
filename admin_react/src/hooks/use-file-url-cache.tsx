import { createContext, useCallback, useContext, useMemo, useState, type ReactNode } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { isBundledOrPublicImageSrc } from "@/lib/modalityPresets";

type FileUrlCacheContextValue = {
  registerStorageId: (id: string) => void;
  getUrl: (storageId: string | undefined) => string | null | undefined;
};

const FileUrlCacheContext = createContext<FileUrlCacheContextValue | null>(null);

export function FileUrlCacheProvider({ children }: { children: ReactNode }) {
  const { token } = useAuth();
  const [storageIds, setStorageIds] = useState<string[]>([]);

  const registerStorageId = useCallback((id: string) => {
    if (!id || isBundledOrPublicImageSrc(id)) return;
    setStorageIds((prev) => (prev.includes(id) ? prev : [...prev, id]));
  }, []);

  const urlMap = useQuery(
    api.auth.getFileUrls,
    storageIds.length > 0 ? { token: token ?? undefined, storageIds } : "skip",
  );

  const getUrl = useCallback(
    (storageId: string | undefined) => {
      if (!storageId) return undefined;
      if (isBundledOrPublicImageSrc(storageId)) return storageId;
      return urlMap?.[storageId];
    },
    [urlMap],
  );

  const value = useMemo(() => ({ registerStorageId, getUrl }), [registerStorageId, getUrl]);

  return <FileUrlCacheContext.Provider value={value}>{children}</FileUrlCacheContext.Provider>;
}

export function useFileUrlCacheOptional() {
  return useContext(FileUrlCacheContext);
}
