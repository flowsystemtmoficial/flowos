import { createElement, lazy, type ComponentType } from "react";
import { Redirect } from "wouter";

function NativeRedirectToLogin() {
  return createElement(Redirect, { to: "/login" });
}

function nativeStub(): Promise<{ default: ComponentType }> {
  return Promise.resolve({ default: NativeRedirectToLogin });
}

/** Lazy loaders that omit heavy web-only pages from native Capacitor builds. */
export const MainLandingPage = lazy(() =>
  import.meta.env.VITE_NATIVE_BUILD === "true" ? nativeStub() : import("@/pages/MainLanding"),
);

export const PatrocinadoresTelaoPage = lazy(() =>
  import.meta.env.VITE_NATIVE_BUILD === "true"
    ? nativeStub()
    : import("@/pages/PatrocinadoresTelao"),
);
