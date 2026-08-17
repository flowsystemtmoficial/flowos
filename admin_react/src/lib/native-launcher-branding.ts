import { registerPlugin } from "@capacitor/core";
import { Preferences } from "@capacitor/preferences";
import { BRANDED_LAUNCHER_MANIFEST } from "@/lib/branded-launcher-manifest";
import { isNativeApp } from "@/lib/platform";
import type { LauncherIconPlugin } from "@/types/capacitor-launcher-icon";

const LauncherIcon = registerPlugin<LauncherIconPlugin>("LauncherIcon");
const LAUNCHER_ALIAS_PREF_KEY = "fightflow_launcher_alias";

export type ScheduleBrandedLauncherResult = {
  scheduled: boolean;
  isFirstTime: boolean;
};

export type PreviewBrandedLauncherChange = {
  willChange: boolean;
  isFirstTime: boolean;
};

export function isBrandedLauncherSubdomain(subdomain: string): boolean {
  return subdomain.trim().toLowerCase() in BRANDED_LAUNCHER_MANIFEST.unidades;
}

export function resolveLauncherAlias(subdomain: string): string | null {
  const normalized = subdomain.trim().toLowerCase();
  return BRANDED_LAUNCHER_MANIFEST.unidades[normalized]?.alias ?? null;
}

function shouldUseBrandedLauncher(subdomain: string, brandedLauncher: boolean): boolean {
  return brandedLauncher || isBrandedLauncherSubdomain(subdomain);
}

async function persistLauncherAlias(alias: string | null): Promise<void> {
  if (!isNativeApp()) return;
  if (alias) {
    await Preferences.set({ key: LAUNCHER_ALIAS_PREF_KEY, value: alias });
    return;
  }
  await Preferences.remove({ key: LAUNCHER_ALIAS_PREF_KEY });
}

async function getPersistedLauncherAlias(): Promise<string | null> {
  if (!isNativeApp()) return null;

  const cached = await Preferences.get({ key: LAUNCHER_ALIAS_PREF_KEY });
  const alias = cached.value?.trim();
  if (!alias || alias === BRANDED_LAUNCHER_MANIFEST.defaultAlias) {
    return null;
  }
  return alias;
}

async function getNativeLauncherAlias(): Promise<string | null> {
  try {
    const result = await LauncherIcon.getCurrentAlias();
    const alias = result.alias?.trim();
    return alias && alias.length > 0 ? alias : null;
  } catch {
    return null;
  }
}

async function applyLauncherAliasNow(alias: string): Promise<void> {
  const defaultAlias = BRANDED_LAUNCHER_MANIFEST.defaultAlias;
  if (!alias || alias === defaultAlias) {
    await LauncherIcon.reset();
    return;
  }
  await LauncherIcon.setAlias({ alias });
}

/** Applies persisted launcher branding on cold start (fallback if login-time apply was skipped). */
export async function applyCachedBrandedLauncher(): Promise<void> {
  if (!isNativeApp()) return;

  const desiredAlias = await getPersistedLauncherAlias();
  const currentAlias = await getNativeLauncherAlias();
  const targetAlias = desiredAlias ?? BRANDED_LAUNCHER_MANIFEST.defaultAlias;
  const effectiveCurrent = currentAlias ?? BRANDED_LAUNCHER_MANIFEST.defaultAlias;

  if (targetAlias === effectiveCurrent) {
    return;
  }

  try {
    await applyLauncherAliasNow(targetAlias);
  } catch (error) {
    console.warn("[native-launcher-branding] Falha ao aplicar launcher no boot:", error);
    if (desiredAlias) {
      await persistLauncherAlias(null);
    }
  }
}

/** Predicts whether applyBrandedLauncher would change the launcher (no side effects). */
export async function previewBrandedLauncherChange(options: {
  subdomain: string;
  brandedLauncher: boolean;
}): Promise<PreviewBrandedLauncherChange> {
  if (!isNativeApp()) {
    return { willChange: false, isFirstTime: false };
  }

  const previousAlias = await getPersistedLauncherAlias();
  const alias = shouldUseBrandedLauncher(options.subdomain, options.brandedLauncher)
    ? resolveLauncherAlias(options.subdomain)
    : null;

  try {
    if (alias) {
      const isFirstTime = previousAlias === null;
      const changed = previousAlias !== alias;
      const currentAlias = await getNativeLauncherAlias();
      const effectiveCurrent = currentAlias ?? BRANDED_LAUNCHER_MANIFEST.defaultAlias;
      const nativeNeedsApply = effectiveCurrent !== alias;

      if (changed || isFirstTime) {
        return { willChange: true, isFirstTime };
      }

      if (nativeNeedsApply) {
        return { willChange: true, isFirstTime: false };
      }

      return { willChange: false, isFirstTime: false };
    }

    if (previousAlias !== null) {
      return { willChange: true, isFirstTime: false };
    }

    const currentAlias = await getNativeLauncherAlias();
    const effectiveCurrent = currentAlias ?? BRANDED_LAUNCHER_MANIFEST.defaultAlias;
    if (effectiveCurrent !== BRANDED_LAUNCHER_MANIFEST.defaultAlias) {
      return { willChange: true, isFirstTime: false };
    }

    return { willChange: false, isFirstTime: false };
  } catch {
    return { willChange: false, isFirstTime: false };
  }
}

/** Persists and immediately applies the desired launcher alias for the Unidade. */
export async function applyBrandedLauncher(options: {
  subdomain: string;
  brandedLauncher: boolean;
}): Promise<ScheduleBrandedLauncherResult> {
  if (!isNativeApp()) {
    return { scheduled: false, isFirstTime: false };
  }

  const previousAlias = await getPersistedLauncherAlias();
  const alias = shouldUseBrandedLauncher(options.subdomain, options.brandedLauncher)
    ? resolveLauncherAlias(options.subdomain)
    : null;

  try {
    if (alias) {
      const isFirstTime = previousAlias === null;
      const changed = previousAlias !== alias;
      const currentAlias = await getNativeLauncherAlias();
      const effectiveCurrent = currentAlias ?? BRANDED_LAUNCHER_MANIFEST.defaultAlias;
      const nativeNeedsApply = effectiveCurrent !== alias;

      if (changed || isFirstTime) {
        await persistLauncherAlias(alias);
        await applyLauncherAliasNow(alias);
        return { scheduled: true, isFirstTime };
      }

      if (nativeNeedsApply) {
        await applyLauncherAliasNow(alias);
        return { scheduled: true, isFirstTime: false };
      }

      return { scheduled: false, isFirstTime: false };
    }

    if (previousAlias !== null) {
      await persistLauncherAlias(null);
      await applyLauncherAliasNow(BRANDED_LAUNCHER_MANIFEST.defaultAlias);
      return { scheduled: true, isFirstTime: false };
    }

    const currentAlias = await getNativeLauncherAlias();
    const effectiveCurrent = currentAlias ?? BRANDED_LAUNCHER_MANIFEST.defaultAlias;
    if (effectiveCurrent !== BRANDED_LAUNCHER_MANIFEST.defaultAlias) {
      await applyLauncherAliasNow(BRANDED_LAUNCHER_MANIFEST.defaultAlias);
      return { scheduled: true, isFirstTime: false };
    }

    return { scheduled: false, isFirstTime: false };
  } catch (error) {
    console.warn("[native-launcher-branding] Falha ao aplicar launcher:", error);
    return { scheduled: false, isFirstTime: false };
  }
}

/** Clears persisted launcher alias and resets the native launcher immediately. */
export async function resetBrandedLauncher(): Promise<void> {
  if (!isNativeApp()) return;

  try {
    await persistLauncherAlias(null);
    await applyLauncherAliasNow(BRANDED_LAUNCHER_MANIFEST.defaultAlias);
  } catch (error) {
    console.warn("[native-launcher-branding] Falha ao resetar launcher:", error);
  }
}
