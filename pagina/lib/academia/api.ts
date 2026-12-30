"use client";

// Sessão do painel da academia (fightgrowth.fgaos.com.br/painel-academia). Flavor `fitflow`: os mesmos dados do app.
import { createFlowClient } from "@/lib/flowos-client";

export const api = createFlowClient({ storageKey: "fightgrowth_session", lockName: "fightgrowth-refresh", flavor: () => "fitflow" });
export const { query, mutate } = api;
