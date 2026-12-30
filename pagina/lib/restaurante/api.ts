"use client";

// Sessão do painel do restaurante (chefgrowth.fgaos.com.br/restaurante). Flavor `grillflow`: os mesmos dados do PDV e do app.
import { createFlowClient } from "@/lib/flowos-client";

export const api = createFlowClient({ storageKey: "chefgrowth_session", lockName: "chefgrowth-refresh", flavor: () => "grillflow" });
export const { query, mutate, action } = api;
