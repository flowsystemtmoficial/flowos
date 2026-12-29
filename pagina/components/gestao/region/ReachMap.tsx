"use client";

// Ato 1: radar de alcance. O anel é o tempo de viagem; o ângulo é só para separar os pontos.
import { motion } from "motion/react";
import { useState } from "react";
import { Card } from "@/components/imobgrowth/app/ui";
import { cn } from "@/lib/utils";
import { Act, Kicker } from "../market/parts";
import { STATUS, cityKey, hoursText, kmText, type City, type Status } from "./model";

const R = 88;
const RINGS = [0.5, 1, 2, 4, 6];

export function ReachMap({ cities, reach, savedReach, onDrag, onCommit }: {
  cities: City[]; reach: number; savedReach: number; onDrag: (hours: number) => void; onCommit: () => void;
}) {
  const [focus, setFocus] = useState("");
  const max = Math.max(6, savedReach);
  // Raiz quadrada: abre espaço entre as cidades próximas.
  const radius = (hours: number) => R * Math.sqrt(Math.min(hours, max) / max);
  const others = cities.filter((c) => !c.base);
  const selected = cities.find((c) => cityKey(c.nome) === focus) ?? cities[0];
  const home = cities.find((c) => c.base);

  return (
    <Act id="alcance" step={1} title="O alcance" question="Até onde você consegue ir para fechar uma venda?">
      <Card className="grid items-center gap-6 p-5 lg:grid-cols-[minmax(0,28rem)_1fr] md:p-7">
        <figure className="space-y-2">
          <svg viewBox="-100 -100 200 200" className="mx-auto aspect-square w-full max-w-md text-primary" role="group" aria-label="Radar das cidades do território">
            <defs>
              <radialGradient id="reach-glow">
                <stop offset="0%" stopColor="currentColor" stopOpacity="0.3" />
                <stop offset="100%" stopColor="currentColor" stopOpacity="0.06" />
              </radialGradient>
              <linearGradient id="reach-sweep" x1="0" y1="0" x2="1" y2="1">
                <stop offset="0%" stopColor="currentColor" stopOpacity="0" />
                <stop offset="100%" stopColor="currentColor" stopOpacity="0.4" />
              </linearGradient>
            </defs>
            {RINGS.filter((h) => h <= max).map((h) => (
              <g key={h}>
                <circle r={radius(h)} fill="none" stroke="currentColor" strokeOpacity="0.18" strokeWidth="0.5" />
                <text x="2" y={-radius(h) + 6} fontSize="5" className="fill-muted-foreground">{hoursText(h)}</text>
              </g>
            ))}
            <path d={`M${-R} 0H${R}M0 ${-R}V${R}`} stroke="currentColor" strokeOpacity="0.12" strokeWidth="0.5" />
            <circle r={radius(reach)} fill="url(#reach-glow)" stroke="currentColor" strokeWidth="1.2" strokeDasharray="3 2" />
            <g className="animate-spin motion-reduce:animate-none" style={{ transformOrigin: "0px 0px", animationDuration: "6s" }}>
              <path d={`M0 0L${R} 0A${R} ${R} 0 0 1 ${R / 2} ${R * 0.866}Z`} fill="url(#reach-sweep)" />
            </g>
            <motion.circle fill="none" stroke="currentColor" initial={{ r: 3, opacity: 0.8 }} animate={{ r: [3, 16], opacity: [0.8, 0] }} transition={{ duration: 2.4, repeat: Infinity }} />
            <circle r="3.5" fill="currentColor" />
            {others.map((c, i) => {
              const angle = ((i * 137.5 - 60) * Math.PI) / 180;
              const x = Math.cos(angle) * radius(c.horas);
              const y = Math.sin(angle) * radius(c.horas);
              const key = cityKey(c.nome);
              const on = focus === key;
              return (
                <g key={key} role="button" tabIndex={0} aria-label={`${c.nome}, ${hoursText(c.horas)}, ${STATUS[c.status].label}`}
                  className="cursor-pointer outline-none" opacity={c.wave === 4 ? 0.4 : 1}
                  onClick={() => setFocus(key)} onKeyDown={(e) => (e.key === "Enter" || e.key === " ") && (e.preventDefault(), setFocus(key))}>
                  <circle cx={x} cy={y} r={on ? 9 : 6} fill={STATUS[c.status].color} fillOpacity="0.22" />
                  <circle cx={x} cy={y} r={on ? 4.5 : 3.2} fill={STATUS[c.status].color} className="stroke-background" strokeWidth="0.8" />
                  <text x={x} y={y - 7} fontSize="5.5" textAnchor="middle" className="fill-foreground font-bold">{c.nome}</text>
                </g>
              );
            })}
            {home && <text y="11" fontSize="6.5" textAnchor="middle" className="fill-foreground font-black">{home.nome}</text>}
          </svg>
          <figcaption className="flex flex-wrap justify-center gap-3 text-xs text-muted-foreground">
            {(Object.keys(STATUS) as Status[]).map((s) => (
              <span key={s} className="flex items-center gap-1.5">
                <span className="size-2 rounded-full" style={{ backgroundColor: STATUS[s].color }} />
                {STATUS[s].label} {cities.filter((c) => c.status === s).length}
              </span>
            ))}
          </figcaption>
        </figure>

        <div className="space-y-6">
          <div className="space-y-2">
            <Kicker>Alcance presencial</Kicker>
            <p className="text-4xl font-black tracking-tight tabular-nums md:text-5xl">
              {reach ? hoursText(reach) : "—"}
              {reach > 0 && <span className="ml-3 text-base font-semibold text-muted-foreground">{kmText(reach)} (estimativa)</span>}
            </p>
            <input type="range" min={0} max={max} step={0.5} value={reach} aria-label="Alcance em horas" className="w-full cursor-pointer accent-primary"
              onChange={(e) => onDrag(Number(e.target.value))} onPointerUp={onCommit} onKeyUp={onCommit} onBlur={onCommit} />
            <p className="text-xs text-muted-foreground">Arraste para redesenhar o território. As ondas abaixo mudam junto.</p>
          </div>

          {selected && (
            <div className="rounded-xl border-l-4 bg-muted/50 p-4" style={{ borderColor: STATUS[selected.status].color }}>
              <Kicker>{selected.base ? "Base" : hoursText(selected.horas)} · {STATUS[selected.status].label}</Kicker>
              <p className="text-xl font-black tracking-tight">{selected.nome}</p>
              <div className="mt-2 grid grid-cols-3 gap-2 text-center">
                {([["Leads", selected.leads], ["Abordados", selected.contacted], ["Clientes", selected.clients]] as const).map(([label, n]) => (
                  <div key={label}>
                    <span className={cn("block text-2xl font-black tabular-nums", !n && "text-muted-foreground")}>{n}</span>
                    <span className="text-[11px] text-muted-foreground">{label}</span>
                  </div>
                ))}
              </div>
            </div>
          )}
          <p className="text-xs text-muted-foreground">Mapa esquemático: a distância do centro é o tempo de viagem, a direção não é geográfica.</p>
        </div>
      </Card>
    </Act>
  );
}
