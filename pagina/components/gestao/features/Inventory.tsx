"use client";

import { ChevronDown } from "lucide-react";
import { Card, Empty, inputClass } from "@/components/imobgrowth/app/ui";
import { P } from "@/lib/gestao/product";
import { cn } from "@/lib/utils";
import { ExportButton } from "../AiTools";
import { exportOf, STATUS, visible, type Board, type Get, type Mark, type Status } from "./model";

export type Filters = { search: string; status: Status | ""; critical: boolean; station: string };
export const NO_FILTERS: Filters = { search: "", status: "", critical: false, station: "" };

export function Inventory({ board, get, busy, filters, onFilters, open, onToggle, picked, onPatch }: {
  board: Board; get: Get; busy: boolean; filters: Filters; onFilters: (next: Filters) => void;
  open: string[]; onToggle: (module: string) => void; picked: string; onPatch: (id: string, change: Partial<Mark>) => void;
}) {
  const { search, status: wanted, critical, station } = filters;
  const term = search.trim().toLowerCase();
  const shown = board.items.filter((i) =>
    (!station || i.station === station) && (!critical || i.critical) && (!wanted || (!i.hidden && get(i.id).status === wanted))
    && `${i.module} ${i.name} ${i.where}`.toLowerCase().includes(term));
  const modules = [...new Set(shown.map((i) => i.module))];
  const filtering = !!(term || wanted || critical || station);
  // A exportação leva só o que está filtrado, para dar para tirar apenas "o que funciona".
  const { body, csv } = exportOf(shown, get);

  return (
    <section aria-label="Inventário" className="space-y-3">
      <h2 className="text-lg font-bold tracking-tight">Inventário{station && <span className="text-primary"> · {station}</span>}</h2>
      <div className="flex flex-wrap items-center gap-2">
        <input value={search} onChange={(e) => onFilters({ ...filters, search: e.target.value })} placeholder="Buscar funcionalidade ou tela"
          aria-label="Buscar funcionalidade ou tela" className={cn(inputClass, "max-w-xs")} />
        <select value={wanted} onChange={(e) => onFilters({ ...filters, status: e.target.value as Status | "" })} aria-label="Filtrar por situação" className={cn(inputClass, "w-auto")}>
          <option value="">Todas as situações</option>
          {Object.entries(STATUS).map(([key, s]) => <option key={key} value={key}>{s.label}</option>)}
        </select>
        <label className="flex cursor-pointer items-center gap-2 text-sm">
          <input type="checkbox" checked={critical} onChange={(e) => onFilters({ ...filters, critical: e.target.checked })} />Só essenciais
        </label>
        {filtering && <button type="button" onClick={() => onFilters(NO_FILTERS)} className="cursor-pointer text-xs font-semibold text-primary">Limpar filtros</button>}
        <div className="ml-auto"><ExportButton title={`Funcionalidades do ${P.name} ${board.surface}`} name={`funcionalidades_${board.surface.toLowerCase()}`} body={body} csv={csv} /></div>
      </div>

      {modules.length === 0 && <Empty>Nenhuma funcionalidade com esse filtro.</Empty>}

      {modules.map((module) => {
        const all = visible(board.items.filter((i) => i.module === module));
        const expanded = filtering || open.includes(module);
        return (
          <Card key={module} className="p-0">
            <button type="button" aria-expanded={expanded} disabled={filtering} onClick={() => onToggle(module)}
              className="flex w-full cursor-pointer items-center gap-3 px-4 py-3 text-left disabled:cursor-default">
              <h3 className="flex-1 font-bold">{module}</h3>
              <span aria-hidden className="hidden h-2 w-40 overflow-hidden rounded-full bg-muted sm:flex">
                {(["funciona", "problema"] as const).map((key) => (
                  <span key={key} style={{ width: `${(all.filter((i) => get(i.id).status === key).length / all.length) * 100}%`, backgroundColor: STATUS[key].color }} />
                ))}
              </span>
              <span className="text-xs tabular-nums text-muted-foreground">{all.length ? `${all.filter((i) => get(i.id).status === "funciona").length}/${all.length}` : "Oculto"}</span>
              <ChevronDown className={cn("size-4 text-muted-foreground transition-transform motion-reduce:transition-none", expanded && "rotate-180")} />
            </button>

            {expanded && (
              <ul className="divide-y divide-border border-t border-border">
                {shown.filter((i) => i.module === module).map((i) => {
                  const { status, nota } = get(i.id);
                  if (i.hidden) return (
                    <li key={i.id} id={`f-${i.id}`} className="flex flex-wrap items-center gap-2 px-4 py-2.5 opacity-60">
                      <span className="min-w-40 flex-1">
                        <span className="block text-sm font-semibold">{i.name}</span>
                        <span className="text-xs text-muted-foreground">{i.where}</span>
                      </span>
                      <span className="rounded-full border border-border px-2 py-0.5 text-xs font-bold text-muted-foreground">Oculto</span>
                    </li>
                  );
                  return (
                    <li key={i.id} id={`f-${i.id}`} className={cn("space-y-1.5 px-4 py-2.5", picked === i.id && "bg-primary/10")}>
                      <div className="flex flex-wrap items-center gap-2">
                        <span aria-hidden className="size-2.5 shrink-0 rounded-sm" style={{ backgroundColor: STATUS[status].color }} />
                        <span className="min-w-40 flex-1">
                          <span className="block text-sm font-semibold">{i.name}</span>
                          <span className="text-xs text-muted-foreground">{i.where}{i.critical && <span className="ml-2 font-bold text-amber-500">essencial</span>}</span>
                        </span>
                        <span role="group" aria-label={`Situação de ${i.name}`} className="flex shrink-0 gap-1">
                          {(Object.keys(STATUS) as Status[]).map((key) => {
                            const { label, color, icon: Icon } = STATUS[key];
                            const on = status === key;
                            return (
                              <button key={key} type="button" disabled={busy} aria-pressed={on} aria-label={label} title={label}
                                onClick={() => { if (!on) onPatch(i.id, { status: key, em: key === "nao_testado" ? "" : new Date().toLocaleDateString("sv-SE") }); }}
                                className="cursor-pointer rounded-md border border-border p-1.5 text-muted-foreground hover:bg-muted disabled:cursor-wait disabled:opacity-60"
                                style={on ? { color, borderColor: color, backgroundColor: `${color}22` } : undefined}>
                                <Icon className="size-4" />
                              </button>
                            );
                          })}
                        </span>
                      </div>
                      {/* Salva ao sair do campo; `key` atualiza o texto quando o valor salvo muda. */}
                      {(status !== "nao_testado" || nota) && (
                        <input key={nota} defaultValue={nota} maxLength={200} disabled={busy} placeholder="Observação (opcional)"
                          aria-label={`Observação de ${i.name}`} className={cn(inputClass, "py-1 text-xs")}
                          onBlur={(e) => { if (e.target.value.trim() !== nota) onPatch(i.id, { nota: e.target.value.trim() }); }}
                          onKeyDown={(e) => { if (e.key === "Enter") e.currentTarget.blur(); }} />
                      )}
                    </li>
                  );
                })}
              </ul>
            )}
          </Card>
        );
      })}
    </section>
  );
}
