import { Preferences } from "@capacitor/preferences";
import { isNativeApp } from "@/lib/platform";

const SUBDOMAIN_KEY = "fightflow_mobile_ct_subdomain";
const IS_CUSTOM_KEY = "fightflow_mobile_ct_is_custom";

export type SavedMobileCt = {
  subdomain: string;
  isCustom: boolean;
};

const memoryFallback: SavedMobileCt | null = null;
let cachedCt: SavedMobileCt | null = memoryFallback;

export async function loadSavedMobileCt(): Promise<SavedMobileCt | null> {
  if (!isNativeApp()) return null;

  const [subdomainResult, isCustomResult] = await Promise.all([
    Preferences.get({ key: SUBDOMAIN_KEY }),
    Preferences.get({ key: IS_CUSTOM_KEY }),
  ]);

  const subdomain = subdomainResult.value?.trim() ?? "";
  if (!subdomain) {
    cachedCt = null;
    return null;
  }

  cachedCt = {
    subdomain,
    isCustom: isCustomResult.value === "true",
  };
  return cachedCt;
}

export function getCachedMobileCt(): SavedMobileCt | null {
  return cachedCt;
}

export async function saveMobileCt(unidade: SavedMobileCt): Promise<void> {
  if (!isNativeApp()) return;

  const normalized: SavedMobileCt = {
    subdomain: unidade.subdomain.trim(),
    isCustom: unidade.isCustom,
  };

  await Promise.all([
    Preferences.set({ key: SUBDOMAIN_KEY, value: normalized.subdomain }),
    Preferences.set({
      key: IS_CUSTOM_KEY,
      value: normalized.isCustom ? "true" : "false",
    }),
  ]);

  cachedCt = normalized;
}

export async function clearMobileCt(): Promise<void> {
  if (!isNativeApp()) return;

  await Promise.all([
    Preferences.remove({ key: SUBDOMAIN_KEY }),
    Preferences.remove({ key: IS_CUSTOM_KEY }),
  ]);

  cachedCt = null;
}

export function parseDeepLinkCt(url: string): SavedMobileCt | null {
  try {
    const parsed = new URL(url);
    if (parsed.protocol === "fitflow:") {
      if (parsed.hostname === "unidade") {
        const subdomain = parsed.pathname.replace(/^\//, "").split("/")[0]?.trim();
        if (subdomain) {
          return { subdomain: subdomain.toLowerCase(), isCustom: false };
        }
      }
      const legacyHost = parsed.hostname || parsed.pathname.replace(/^\//, "").split("/")[0];
      if (legacyHost && legacyHost !== "unidade") {
        return { subdomain: legacyHost.toLowerCase(), isCustom: false };
      }
    }

    const ctParam = parsed.searchParams.get("unidade");
    if (ctParam?.trim()) {
      const value = ctParam.trim().toLowerCase();
      if (value.includes(".")) {
        return { subdomain: value, isCustom: true };
      }
      return { subdomain: value, isCustom: false };
    }
  } catch {
    return null;
  }
  return null;
}
