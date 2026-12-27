"use client";

import { useQuery } from "@tanstack/react-query";
import { query } from "@/lib/imob-app/api";
import { P } from "@/lib/gestao/product";

/** A infra que este painel gerencia (`system_key` no servidor). */
export const INFRA_KEY = P.key;

/** Consulta `alinhamento:<nome>`; como `useImob`, para os handlers do Triforce. */
export function useAln<T>(name: string, args: object = {}) {
  return useQuery({ queryKey: ["alinhamento", name, args], queryFn: () => query<T>(`alinhamento:${name}`, args) });
}
