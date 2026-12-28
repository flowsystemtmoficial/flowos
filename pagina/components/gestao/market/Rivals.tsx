"use client";

// Campo de batalha: quem já atende e onde cada um deixa brecha.
import { ChevronDown } from "lucide-react";
import { AnimatePresence, motion } from "motion/react";
import { useState } from "react";
import { Card, Pill } from "@/components/imobgrowth/app/ui";
import { list, str, type Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { PLAYER, editItem, type OnEdit } from "./model";
import { Act, AddButton, EditButton, Kicker } from "./parts";

export function Rivals({ map, onEdit }: { map: Obj; onEdit: OnEdit }) {
  const players = list(map.players);
  const types = [...new Set(players.map((p) => str(p.tipo)).filter(Boolean))];
  const [filter, setFilter] = useState("");
  const [open, setOpen] = useState<number | null>(null);
  const active = types.includes(filter) ? filter : "";
  // O índice original segue junto para a edição acertar o item mesmo com filtro.
  const shown = players.map((p, i) => ({ p, i })).filter(({ p }) => !active || str(p.tipo) === active);
  return (
    <Act id="batalha" step={4} title="Campo de batalha" question="Quem já está no jogo e onde deixa a porta aberta?"
      action={<AddButton label="Concorrente" onClick={() => onEdit(editItem(map, "players", "Quem já atende", PLAYER))} />}>
      {!players.length && <p className="text-sm text-muted-foreground">Nenhum concorrente mapeado.</p>}
      {types.length > 1 && (
        <div className="flex flex-wrap gap-1">
          {["", ...types].map((t) => (
            <button key={t} type="button" onClick={() => { setFilter(t); setOpen(null); }} aria-pressed={active === t}
              className={cn("cursor-pointer rounded-full px-3 py-1.5 text-xs font-bold", active === t ? "bg-primary text-primary-foreground" : "text-muted-foreground hover:bg-muted")}>
              {t || `Todos (${players.length})`}
            </button>
          ))}
        </div>
      )}
      <div className="grid items-start gap-3 md:grid-cols-2 xl:grid-cols-3">
        {shown.map(({ p, i }) => (
          <Card key={i} className={cn("space-y-3 transition", open === i && "border-primary/50")}>
            <div className="flex items-start gap-2">
              <span aria-hidden className="flex size-10 shrink-0 items-center justify-center rounded-xl bg-muted text-lg font-black">
                {(str(p.nome)[0] ?? "?").toUpperCase()}
              </span>
              <div className="min-w-0 flex-1">
                <p className="font-bold break-words">{str(p.nome) || "Sem nome"}</p>
                {str(p.tipo) && <Pill>{str(p.tipo)}</Pill>}
              </div>
              <EditButton label={`Editar ${str(p.nome)}`} onClick={() => onEdit(editItem(map, "players", "Quem já atende", PLAYER, i))} />
            </div>
            {str(p.preco) && <p className="text-xs text-muted-foreground">{str(p.preco)}</p>}
            <div className="rounded-xl border border-primary/30 bg-primary/10 p-3">
              <Kicker className="text-primary">Brecha</Kicker>
              <p className="mt-1 text-sm font-semibold">{str(p.brecha) || "Ainda sem brecha identificada."}</p>
            </div>
            {(str(p.forca) || str(p.fraqueza)) && (
              <>
                <button type="button" onClick={() => setOpen(open === i ? null : i)} aria-expanded={open === i}
                  className="flex cursor-pointer items-center gap-1 text-xs font-semibold text-muted-foreground hover:text-foreground">
                  Força e fraqueza <ChevronDown className={cn("size-3.5 transition-transform", open === i && "rotate-180")} />
                </button>
                <AnimatePresence initial={false}>
                  {open === i && (
                    <motion.div initial={{ height: 0, opacity: 0 }} animate={{ height: "auto", opacity: 1 }} exit={{ height: 0, opacity: 0 }} className="overflow-hidden">
                      <div className="space-y-2 text-sm">
                        <div className="border-l-2 border-emerald-500 pl-3">
                          <Kicker className="text-emerald-500">Força</Kicker>
                          <p>{str(p.forca) || "—"}</p>
                        </div>
                        <div className="border-l-2 border-red-500 pl-3">
                          <Kicker className="text-red-500">Fraqueza</Kicker>
                          <p>{str(p.fraqueza) || "—"}</p>
                        </div>
                      </div>
                    </motion.div>
                  )}
                </AnimatePresence>
              </>
            )}
          </Card>
        ))}
      </div>
    </Act>
  );
}
