"use client";

import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { createContext, useContext, useEffect, useState, type ReactNode } from "react";
import { Toaster } from "sonner";
import type { Brand } from "@/lib/imob-app/brand";

const BrandContext = createContext<Brand | null>(null);
export const useBrand = () => useContext(BrandContext)!;

export const THEME_KEY = "imob_theme";
export function applyTheme(mode: string) {
  document.documentElement.dataset.imobTheme = mode;
}

export function Providers({ brand, children }: { brand: Brand; children: ReactNode }) {
  const [client] = useState(() => new QueryClient({ defaultOptions: { queries: { staleTime: 30_000, retry: 1 } } }));
  useEffect(() => {
    applyTheme(window.localStorage.getItem(THEME_KEY) || brand.themeMode);
    return () => {
      delete document.documentElement.dataset.imobTheme;
    };
  }, [brand.themeMode]);
  return (
    <BrandContext.Provider value={brand}>
      <QueryClientProvider client={client}>
        {children}
        <Toaster position="top-right" richColors />
      </QueryClientProvider>
    </BrandContext.Provider>
  );
}
