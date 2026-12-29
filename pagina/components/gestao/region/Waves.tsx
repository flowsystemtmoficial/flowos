"use client";

// Ato 2: as ondas de conquista, uma coluna por onda e um card por cidade.
import { Radar, Trash2 } from "lucide-react";
import { motion } from "motion/react";
import { Btn, Card, Pill } from "@/components/imobgrowth/app/ui";
import { cn } from "@/lib/utils";
import { Act, AddButton, Kicker } from "../market/parts";
import { STATUS, WAVES, cityKey, hoursText, type City } from "./model";

type Props = {
  cities: City[]; sweeping: string; ready: boolean;
  onSweep: (city: City) => void; onRemove: (city: City) => void; onAddCity: () => void;
};

export function Waves({ cities, onAddCity, ...actions }: Props) {
  const outside = cities.filter((c) => c.wave === 4);
  return (
    <Act id="ondas" step={2} title="As ondas de conquista" question="Em que ordem vamos tomar o território?"
      action={<AddButton label="Cidade" onClick={onAddCity} />}>
      <div className="grid items-start gap-3 lg:grid-cols-3">
        {WAVES.map((w) => {
          const list = cities.filter((c) => c.wave === w.wave);
          const conquered = list.filter((c) => c.status === "conquistada").length;
          return (
            <div key={w.wave} className="space-y-3 rounded-2xl border border-border bg-muted/30 p-3">
              <div>
                <div className="flex items-baseline justify-between gap-2">
                  <Kicker className="text-primary">Onda {w.wave} · {w.name}</Kicker>
                  <span className="text-xs font-black tabular-nums">{conquered}/{list.length}</span>
                </div>
                <p className="text-xs text-muted-foreground">{w.goal}</p>
                <div className="mt-2 h-1.5 overflow-hidden rounded-full bg-muted">
                  <motion.div className="h-full rounded-full bg-primary" initial={{ width: 0 }}
                    animate={{ width: `${list.length ? (conquered / list.length) * 100 : 0}%` }} />
                </div>
              </div>
              {list.map((c) => <CityCard key={cityKey(c.nome)} city={c} {...actions} />)}
              {!list.length && <p className="rounded-xl border border-dashed border-border p-4 text-center text-xs text-muted-foreground">Nenhuma cidade nesta onda.</p>}
            </div>
          );
        })}
      </div>
      {outside.length > 0 && (
        <div className="space-y-2">
          <Kicker>Fora do alcance</Kicker>
          <div className="grid gap-3 opacity-60 sm:grid-cols-2 lg:grid-cols-3">
            {outside.map((c) => <CityCard key={cityKey(c.nome)} city={c} {...actions} />)}
          </div>
        </div>
      )}
    </Act>
  );
}

function CityCard({ city, sweeping, ready, onSweep, onRemove }: { city: City } & Pick<Props, "sweeping" | "ready" | "onSweep" | "onRemove">) {
  const status = STATUS[city.status];
  const steps = [["Leads", city.leads], ["Abordados", city.contacted], ["Clientes", city.clients]] as const;
  return (
    <motion.div layout initial={{ opacity: 0, y: 10 }} animate={{ opacity: 1, y: 0 }}>
      <Card className={cn("space-y-3 border-t-4", city.base && "bg-linear-to-br from-primary/10 to-card")}>
        <div className="flex items-start justify-between gap-2">
          <div className="min-w-0">
            <p className="truncate font-black tracking-tight">{city.nome}</p>
            <p className="text-xs text-muted-foreground">{city.base ? "Sua base" : `${hoursText(city.horas)} de viagem`}</p>
          </div>
          <Pill color={status.color}>{status.label}</Pill>
        </div>

        <ul className="space-y-1">
          {steps.map(([label, n]) => (
            <li key={label} className="flex items-center gap-2 text-xs">
              <span className="w-16 text-muted-foreground">{label}</span>
              <span className="h-1.5 flex-1 overflow-hidden rounded-full bg-muted">
                <motion.span className="block h-full rounded-full" style={{ backgroundColor: status.color }}
                  initial={{ width: 0 }} animate={{ width: `${city.leads ? (n / city.leads) * 100 : 0}%` }} />
              </span>
              <span className="w-8 text-right font-black tabular-nums">{n}</span>
            </li>
          ))}
        </ul>

        <div className="flex items-center justify-between gap-2">
          <Btn variant="ghost" loading={sweeping === city.nome} disabled={!ready || !!sweeping} onClick={() => onSweep(city)}>
            <Radar className="size-4" /> {city.leads ? "Varrer de novo" : "Varrer"}
          </Btn>
          {!city.base && (
            <button type="button" onClick={() => onRemove(city)} aria-label={`Remover ${city.nome}`} title="Remover"
              className="cursor-pointer rounded-md p-1.5 text-muted-foreground hover:bg-muted hover:text-foreground">
              <Trash2 className="size-3.5" />
            </button>
          )}
        </div>
      </Card>
    </motion.div>
  );
}
