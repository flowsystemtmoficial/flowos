"use client";

// Funcionalidades do PDV, do App, do Painel web e do Site: o catálogo vem do código; o "funciona hoje" é marcado à mão e fica no mercado.
import { useQueryClient } from "@tanstack/react-query";
import { useMemo, useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import type { Market } from "@/lib/gestao/business";
import { obj, saveDetails } from "@/lib/gestao/mapping";
import { APP_CATALOG } from "@/lib/gestao/app-features";
import { PDV_CATALOG } from "@/lib/gestao/pdv-features";
import { WEB_CATALOG } from "@/lib/gestao/web-features";
import { SITE_CATALOG } from "@/lib/gestao/site-features";
import { P } from "@/lib/gestao/product";
import { Constellation } from "./features/Constellation";
import { Front } from "./features/Front";
import { Inventory, NO_FILTERS } from "./features/Inventory";
import { apply, boardOf, proofQueue, read, type Board, type Changes, type Get, type Item } from "./features/model";
import { ProofMode } from "./features/ProofMode";
import { Route } from "./features/Route";
import { Verdict } from "./features/Verdict";
import { MarketPage, useSave } from "./mapping-parts";

const CATALOGS = { PDV: PDV_CATALOG, App: APP_CATALOG, Painel: WEB_CATALOG, Site: SITE_CATALOG };

export function FeaturesScreen({ surface }: { surface: keyof typeof CATALOGS }) {
  const board = useMemo(() => boardOf(CATALOGS[surface]), [surface]);
  return (
    <MarketPage title={`Funcionalidades do ${surface}`} subtitle={`A sala de prova do ${P.name} ${surface}: o que funciona, o que trava e o que já dá para vender`}>
      {(market) => <Body market={market} board={board} />}
    </MarketPage>
  );
}

function Body({ market, board }: { market: Market; board: Board }) {
  // Chaves reservadas em `product_maps_json` (as outras são ids de produto); a API já aceita esse campo.
  const { storeKey, surface, parked } = board;
  const { busy, save } = useSave();
  const client = useQueryClient();
  const [filters, setFilters] = useState(NO_FILTERS);
  const [open, setOpen] = useState<string[]>([]);
  const [picked, setPicked] = useState("");
  const [queue, setQueue] = useState<Item[] | null>(null);
  const maps = obj(market.details?.product_maps_json);
  const marks = obj(maps[storeKey]);
  const get: Get = (id) => read(marks, id, parked);

  const patch = async (changes: Changes) => {
    const ok = await save(() => saveDetails(market, { product_maps_json: JSON.stringify({ ...maps, [storeKey]: apply(marks, changes, parked) }) }));
    // Se a revisão ficou velha, recarrega para a próxima tentativa passar.
    if (!ok) await client.invalidateQueries();
    return ok;
  };

  const task = async (item: Item) => {
    const { nota } = get(item.id);
    const created = await save(() => mutate("alinhamento:addRegistro", {
      tipo: "tarefa", titulo: `Corrigir no ${surface}: ${item.name}`, vital: item.critical, tipoTarefa: "operacional", statusTarefa: "a_fazer",
      primeiroPasso: nota || `Reproduzir em ${item.where}`, notaRapida: P.tag,
    }), `Tarefa criada nas Tarefas do ${P.name}.`);
    if (created) await patch({ [item.id]: { tarefa: true } });
  };

  const prove = (station = "") => setQueue(proofQueue(board, get, station));

  const pick = (id: string) => {
    const module = board.items.find((i) => i.id === id)!.module;
    setFilters(NO_FILTERS);
    setOpen((list) => (list.includes(module) ? list : [...list, module]));
    setPicked(id);
    // Espera o módulo abrir antes de rolar até o item.
    requestAnimationFrame(() => requestAnimationFrame(() => document.getElementById(`f-${id}`)?.scrollIntoView({ block: "center", behavior: "smooth" })));
  };

  return (
    <div className="space-y-4">
      <Verdict board={board} get={get} onStart={() => prove()} />
      <Constellation board={board} get={get} onPick={pick} />
      <Route board={board} get={get} active={filters.station} onSelect={(station) => setFilters({ ...filters, station })} onProve={prove} />
      <Front board={board} get={get} busy={busy} onTask={(item) => void task(item)} />
      <Inventory board={board} get={get} busy={busy} filters={filters} onFilters={setFilters} open={open} picked={picked}
        onToggle={(module) => setOpen((list) => (list.includes(module) ? list.filter((m) => m !== module) : [...list, module]))}
        onPatch={(id, change) => void patch({ [id]: change })} />
      {queue && <ProofMode board={board} queue={queue} get={get} busy={busy} onSave={patch} onClose={() => setQueue(null)} />}
    </div>
  );
}
