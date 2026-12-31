"use client";

import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { useEffect, useState, type ReactNode } from "react";
import { Toaster } from "sonner";
import { api } from "@/lib/restaurante/api";

export function Providers({ children }: { children: ReactNode }) {
  const [client] = useState(() => new QueryClient({ defaultOptions: { queries: { staleTime: 30_000, retry: 1 } } }));

  // As consultas não levam o usuário na chave: ao sair ou trocar de conta, o cache é descartado.
  useEffect(() => {
    let user = api.getSession()?.email ?? null;
    return api.subscribeSession(() => {
      const next = api.getSession()?.email ?? null;
      if (next === user) return; // renovação de token
      user = next;
      if (next === null) client.clear();
      else void client.resetQueries(); // troca vinda de outra aba: recarrega o que está na tela
    });
  }, [client]);

  return (
    <QueryClientProvider client={client}>
      {children}
      <Toaster position="top-right" richColors />
    </QueryClientProvider>
  );
}
