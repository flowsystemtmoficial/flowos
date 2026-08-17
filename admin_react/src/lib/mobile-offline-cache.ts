import { Preferences } from "@capacitor/preferences";
import { isNativeApp } from "@/lib/platform";

const OFFLINE_CACHE_PREFIX = "ff_offline_";

export type OfflineCacheKey =
  | "student_dashboard"
  | "instructor_dashboard"
  | "admin_dashboard"
  | "admin_shell";

export async function saveOfflineCache<T>(key: OfflineCacheKey, data: T): Promise<void> {
  if (!isNativeApp()) return;

  await Preferences.set({
    key: `${OFFLINE_CACHE_PREFIX}${key}`,
    value: JSON.stringify({ data, savedAt: Date.now() }),
  });
}

export async function loadOfflineCache<T>(
  key: OfflineCacheKey,
): Promise<{ data: T; savedAt: number } | null> {
  if (!isNativeApp()) return null;

  const stored = await Preferences.get({ key: `${OFFLINE_CACHE_PREFIX}${key}` });
  if (!stored.value) return null;

  try {
    return JSON.parse(stored.value) as { data: T; savedAt: number };
  } catch {
    return null;
  }
}

export async function clearOfflineCache(key?: OfflineCacheKey): Promise<void> {
  if (!isNativeApp()) return;

  if (key) {
    await Preferences.remove({ key: `${OFFLINE_CACHE_PREFIX}${key}` });
    return;
  }

  const keys: OfflineCacheKey[] = [
    "student_dashboard",
    "instructor_dashboard",
    "admin_dashboard",
    "admin_shell",
  ];
  for (const cacheKey of keys) {
    await Preferences.remove({ key: `${OFFLINE_CACHE_PREFIX}${cacheKey}` });
  }
}
