import { Preferences } from "@capacitor/preferences";
import { isNativeApp } from "@/lib/platform";

const WELCOME_DONE_KEY = "ff_native_welcome_done";

export async function isNativeWelcomeDone(): Promise<boolean> {
  if (!isNativeApp()) return true;

  const result = await Preferences.get({ key: WELCOME_DONE_KEY });
  return result.value === "true";
}

export async function markNativeWelcomeDone(): Promise<void> {
  if (!isNativeApp()) return;

  await Preferences.set({ key: WELCOME_DONE_KEY, value: "true" });
}
