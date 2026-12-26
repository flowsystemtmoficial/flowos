"use client";

import { useQuery, useQueryClient } from "@tanstack/react-query";
import { createContext, useContext, useState } from "react";
import { toast } from "sonner";
import { getSession, mutate, query, rest } from "./api";
import { DEFAULT_STAGES, type Lead, type Property, type Stage, type Task, type Team, type Tenant, type Ticket } from "./types";

/** Admin agindo em nome de um cliente (painel de gestão): `slug` vai como `tenantSlug`; `base` é a rota dos imóveis. */
export const Acting = createContext<{ slug?: string; base: string }>({ base: "/painel/imoveis" });

const scoped = (slug: string | undefined, args: object) => (slug ? { ...args, tenantSlug: slug } : args);

/** Consulta `imob:<nome>`; a chave é o próprio nome + argumentos. */
export function useImob<T>(name: string, args: object = {}, options: { enabled?: boolean; refetchInterval?: number } = {}) {
  const all = scoped(useContext(Acting).slug, args);
  return useQuery({ queryKey: [name, all], queryFn: () => query<T>(`imob:${name}`, all), ...options });
}

export const useTenant = () => useImob<Tenant>("getMyTenant");
export const useProperties = () => useImob<Property[]>("listProperties");
export const useLeads = () => useImob<Lead[]>("listLeads", {}, { refetchInterval: 60_000 });
export const useTasks = () => useImob<Task[]>("listTasks", {}, { refetchInterval: 60_000 });
export const useTickets = () => useImob<Ticket[]>("listMyTickets");
export const useTeam = (enabled: boolean) => useImob<Team>("getTeam", {}, { enabled });

/** Telas desligadas para quem está logado. Se a consulta falhar, mostra tudo (como no app). */
export function useMyScreens() {
  const q = useQuery({
    queryKey: ["my-screens", getSession()?.email],
    queryFn: () => rest<{ hidden: string[] }>("GET", "/api/screens/me"),
    retry: false,
  });
  const hidden = new Set(q.data?.hidden);
  return { isLoading: q.isLoading, allowed: (screen?: string) => !screen || !hidden.has(screen) };
}

/** Funil do cliente. `label` e `color` também resolvem etapas já excluídas (histórico). */
export function useStages() {
  const all = useImob<{ stages: Stage[] }>("getStages").data?.stages ?? DEFAULT_STAGES;
  const active = all.filter((s) => !s.removed);
  const find = (key: string) => all.find((s) => s.key === key);
  const closed = new Set(active.filter((s) => s.kind !== "open").map((s) => s.key));
  return {
    active,
    entry: active.find((s) => s.kind === "open")?.key ?? "novo",
    names: Object.fromEntries(active.map((s) => [s.key, s.name])),
    label: (key: string) => find(key)?.name ?? key,
    color: (key: string) => find(key)?.color,
    isOpen: (lead: Lead) => !closed.has(lead.status),
  };
}

/** Executa uma ação, avisa o resultado e recarrega o que estiver na tela. */
export function useAction() {
  const client = useQueryClient();
  const { slug } = useContext(Acting);
  const [busy, setBusy] = useState(false);
  async function run<T>(fn: () => Promise<T>, ok?: string): Promise<T | undefined> {
    setBusy(true);
    try {
      const out = await fn();
      if (ok) toast.success(ok);
      await client.invalidateQueries();
      return out;
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Algo deu errado.");
      return undefined;
    } finally {
      setBusy(false);
    }
  }
  const save = <T = unknown>(name: string, args: object = {}, ok?: string) => run(() => mutate<T>(`imob:${name}`, scoped(slug, args)), ok);
  return { busy, run, save };
}
