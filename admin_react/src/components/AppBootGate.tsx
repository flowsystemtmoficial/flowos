import { useEffect, type ReactNode } from "react";
import { useLocation } from "wouter";
import { SplashScreen } from "@capacitor/splash-screen";
import { SystemBars, SystemBarsStyle } from "@capacitor/core";
import { useAuth } from "@/hooks/use-auth";
import { useCtDomain } from "@/hooks/use-ct-domain";
import { isNativeApp } from "@/lib/platform";

const PUBLIC_BOOT_PATHS = new Set([
  "/bem-vindo",
  "/selecionar-academia",
  "/login",
  "/forgot-password",
  "/primeiro-acesso",
  "/termos",
  "/privacidade",
  "/autoatendimento",
]);

async function finishNativeBootShell() {
  if (!isNativeApp()) return;

  try {
    await SplashScreen.hide();
  } catch {
    // ignore
  }

  try {
    await SystemBars.setStyle({ style: SystemBarsStyle.Dark });
  } catch {
    // ignore
  }
}

export function AppBootGate({ children }: { children: ReactNode }) {
  const { isLoading: authLoading } = useAuth();
  const { isLoading: ctDomainLoading } = useCtDomain();
  const [location] = useLocation();

  const path = location.split("?")[0] ?? location;
  const skipCtDomainWait = PUBLIC_BOOT_PATHS.has(path);
  const bootReady = !authLoading && (skipCtDomainWait || !ctDomainLoading);

  useEffect(() => {
    if (!bootReady) return;

    const timer = window.setTimeout(() => {
      void finishNativeBootShell();
    }, 300);

    return () => {
      window.clearTimeout(timer);
    };
  }, [bootReady]);

  return <>{children}</>;
}
