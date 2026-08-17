import { Capacitor } from "@capacitor/core";

/** True when built with VITE_NATIVE_BUILD (Capacitor APK/IPA artifact). */
export function isNativeBuild(): boolean {
  return import.meta.env.VITE_NATIVE_BUILD === "true";
}

export function isNativeApp(): boolean {
  return Capacitor.isNativePlatform();
}

export function isMobileStoreBuild(): boolean {
  return isNativeApp();
}

export function getNativePlatform(): "ios" | "android" | "web" {
  return Capacitor.getPlatform() as "ios" | "android" | "web";
}

export function isPwaInstalled(): boolean {
  if (typeof window === "undefined") return false;
  const nav = window.navigator as Navigator & { standalone?: boolean };
  return (
    window.matchMedia("(display-mode: standalone)").matches ||
    nav.standalone === true ||
    window.location.search.includes("pwa=true")
  );
}

export function isInstalledApp(): boolean {
  return isNativeApp() || isPwaInstalled();
}
