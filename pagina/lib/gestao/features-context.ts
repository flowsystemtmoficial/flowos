// As Funcionalidades (PDV, App, Painel web e Site) com a situação marcada, para o Mentor IA e o chat da IA.
import { boardOf, exportOf, read, stats, verdict, visible, STATUS, type Get, type Item } from "@/components/gestao/features/model";
import { APP_CATALOG } from "./app-features";
import type { Market } from "./business";
import { obj } from "./mapping";
import { PDV_CATALOG } from "./pdv-features";
import { SITE_CATALOG } from "./site-features";
import { WEB_CATALOG } from "./web-features";

export function featureSheets(market: Market) {
  const maps = obj(market.details?.product_maps_json);
  return [PDV_CATALOG, APP_CATALOG, WEB_CATALOG, SITE_CATALOG].map((catalog) => {
    const board = boardOf(catalog);
    const marks = obj(maps[catalog.storeKey]);
    const get: Get = (id) => read(marks, id, board.parked);
    const s = stats(board.items, get);
    return {
      surface: board.surface,
      summary: `Dá para vender hoje? ${verdict(board, get).title}. Essenciais provadas: ${s.criticalWorks} de ${s.critical}. No total: ${s.works} funcionam, ${s.broken} com problema e ${s.untested} sem teste.`,
      body: exportOf(board.items, get).body,
      brief: briefOf(visible(board.items, get), get),
    };
  });
}

/** Resumo para o Mentor IA: essenciais e itens com teste ou observação em linha própria, o resto só pelo nome. */
function briefOf(items: Item[], get: Get) {
  return [...new Set(items.map((i) => i.module))].map((module) => {
    const detailed: string[] = [];
    const rest: string[] = [];
    for (const i of items.filter((item) => item.module === module)) {
      const { status, nota } = get(i.id);
      if (i.critical || status !== "nao_testado" || nota) {
        detailed.push(`- [${STATUS[status].label}] ${i.name}${i.critical ? " (essencial)" : ""}${nota ? ` — ${nota}` : ""}`);
      } else rest.push(i.name);
    }
    return [`## ${module}`, ...detailed, rest.length ? `Outras, sem teste: ${rest.join("; ")}.` : ""].filter(Boolean).join("\n");
  }).join("\n\n");
}
