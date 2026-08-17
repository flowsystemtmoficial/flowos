import type { Id } from "../_generated/dataModel";

type StorageCtx = {
  storage: { getUrl: (id: Id<"_storage">) => Promise<string | null> };
};

const HTTP_URL_RE = /^https?:\/\//i;

/** Extrai Id de storage a partir de referência (Id direto ou URL Convex). */
export function parseStorageRefId(ref: string | undefined | null): Id<"_storage"> | null {
  if (!ref) return null;
  const trimmed = ref.trim();
  if (!trimmed) return null;

  if (HTTP_URL_RE.test(trimmed)) {
    const fromPath = trimmed.match(/\/api\/storage\/([0-9a-f-]{36})/i)?.[1];
    return fromPath ? (fromPath as Id<"_storage">) : null;
  }

  return trimmed as Id<"_storage">;
}

/** Resolve referência de arquivo (Id, UUID ou URL Convex) para URL pública. */
export async function resolveStorageRefUrl(
  ctx: StorageCtx,
  ref: string | undefined | null,
): Promise<string | undefined> {
  if (!ref) return undefined;
  const trimmed = ref.trim();
  if (!trimmed) return undefined;

  if (HTTP_URL_RE.test(trimmed)) {
    return trimmed;
  }

  try {
    const siteUrl = process.env.CONVEX_SITE_URL;
    if (siteUrl) {
      return `${siteUrl}/api/file?storageId=${trimmed}`;
    }
    return (await ctx.storage.getUrl(trimmed as Id<"_storage">)) ?? undefined;
  } catch {
    const fromPath = trimmed.match(/\/api\/storage\/([0-9a-f-]{36})/i)?.[1];
    if (!fromPath) return undefined;
    try {
      const siteUrl = process.env.CONVEX_SITE_URL;
      if (siteUrl) {
        return `${siteUrl}/api/file?storageId=${fromPath}`;
      }
      return (await ctx.storage.getUrl(fromPath as Id<"_storage">)) ?? undefined;
    } catch {
      return undefined;
    }
  }
}
