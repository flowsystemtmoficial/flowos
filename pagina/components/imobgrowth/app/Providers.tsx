"use client";

import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { createContext, useContext, useEffect, useState, type ReactNode } from "react";
import { Toaster } from "sonner";
import type { Brand } from "@/lib/imob-app/brand";
import { THEME_BACKGROUND } from "@/lib/imob-app/theme";

const BrandContext = createContext<Brand | null>(null);
export const useBrand = () => useContext(BrandContext)!;

const ThemeContext = createContext<{ mode: string; setMode: (mode: string) => void } | null>(null);
/** `dark`, `light` ou `system` (segue o aparelho). */
export const useTheme = () => useContext(ThemeContext)!;

const THEME_KEY = "imob_theme";

/** `themeKey`: onde a escolha fica salva. Sem escolha própria, vale a do app e depois a da marca. */
export function Providers({ brand, themeKey = THEME_KEY, children }: { brand: Brand; themeKey?: string; children: ReactNode }) {
  const [client] = useState(() => new QueryClient({ defaultOptions: { queries: { staleTime: 30_000, retry: 1 } } }));
  // No servidor não há escolha salva; quem lê o modo só aparece no navegador, depois da sessão.
  const [mode, setStored] = useState<string>(() =>
    typeof window === "undefined" ? brand.themeMode : window.localStorage.getItem(themeKey) || window.localStorage.getItem(THEME_KEY) || brand.themeMode,
  );
  const setMode = (value: string) => {
    window.localStorage.setItem(themeKey, value);
    setStored(value);
  };
  useEffect(() => {
    const dark = window.matchMedia("(prefers-color-scheme: dark)");
    const apply = () => {
      const theme = mode === "system" ? (dark.matches ? "dark" : "light") : mode;
      document.documentElement.dataset.imobTheme = theme;
      // Barra de título do app instalado acompanha o tema.
      document.querySelector('meta[name="theme-color"]')?.setAttribute("content", THEME_BACKGROUND[theme === "light" ? "light" : "dark"]);
    };
    apply();
    dark.addEventListener("change", apply);
    return () => {
      dark.removeEventListener("change", apply);
      delete document.documentElement.dataset.imobTheme;
    };
  }, [mode]);
  return (
    <BrandContext.Provider value={brand}>
      <ThemeContext.Provider value={{ mode, setMode }}>
        <QueryClientProvider client={client}>
          {children}
          <Toaster position="top-right" richColors />
        </QueryClientProvider>
      </ThemeContext.Provider>
    </BrandContext.Provider>
  );
}
