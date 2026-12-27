"use client";

// Radar em SVG: cada empresa na sua posição relativa ao centro (mediana) da busca.
import { TIER_COLOR, type Target } from "./lead";

const R = 92;
const median = (v: number[]) => [...v].sort((a, b) => a - b)[Math.floor(v.length / 2)] ?? 0;

/** Posições em km em torno da mediana; `range` cobre 90% dos pontos, o resto fica na borda. */
function project(targets: Target[]) {
  const located = targets.filter((t) => t.latitude != null && t.longitude != null);
  const lat0 = median(located.map((t) => Number(t.latitude)));
  const lng0 = median(located.map((t) => Number(t.longitude)));
  const km = located.map((t) => {
    const x = (Number(t.longitude) - lng0) * 111.32 * Math.cos((lat0 * Math.PI) / 180);
    const y = (lat0 - Number(t.latitude)) * 110.57;
    return { t, x, y, d: Math.hypot(x, y) };
  });
  const sorted = km.map((p) => p.d).sort((a, b) => a - b);
  const range = Math.max(0.5, sorted[Math.floor((sorted.length - 1) * 0.9)] ?? 0);
  const points = km.map(({ t, x, y, d }) => {
    const k = (d > range ? R / d : R / range);
    return { t, x: x * k, y: y * k };
  });
  return { points, range };
}

const distance = (km: number) => (km < 1 ? `${Math.round(km * 1000)} m` : `${km.toFixed(km < 10 ? 1 : 0)} km`);

export function Radar({ targets, searching, searched, focus, onFocus }: {
  targets: Target[]; searching: boolean; searched: boolean; focus: string; onFocus: (key: string) => void;
}) {
  const { points, range } = project(targets);
  const sweeping = searching || !searched;
  return (
    <figure className="space-y-2">
      <svg viewBox="-100 -100 200 200" className="mx-auto aspect-square w-full max-w-md text-primary" role="group" aria-label="Radar das empresas encontradas">
        <defs>
          <radialGradient id="radar-glow">
            <stop offset="0%" stopColor="currentColor" stopOpacity="0.18" />
            <stop offset="100%" stopColor="currentColor" stopOpacity="0.02" />
          </radialGradient>
          <linearGradient id="radar-sweep" x1="0" y1="0" x2="1" y2="1">
            <stop offset="0%" stopColor="currentColor" stopOpacity="0" />
            <stop offset="100%" stopColor="currentColor" stopOpacity="0.45" />
          </linearGradient>
        </defs>
        <circle r={R} fill="url(#radar-glow)" />
        {[1, 2, 3].map((i) => <circle key={i} r={(R * i) / 3} fill="none" stroke="currentColor" strokeOpacity="0.25" strokeWidth="0.5" />)}
        <path d={`M${-R} 0H${R}M0 ${-R}V${R}`} stroke="currentColor" strokeOpacity="0.15" strokeWidth="0.5" />
        {sweeping && (
          <g className="animate-spin motion-reduce:animate-none" style={{ transformOrigin: "0px 0px", animationDuration: searching ? "1.6s" : "7s" }}>
            <path d={`M0 0L${R} 0A${R} ${R} 0 0 1 ${R / 2} ${R * 0.866}Z`} fill="url(#radar-sweep)" />
          </g>
        )}
        <circle r="2" fill="currentColor" />
        {points.length > 0 && [1, 2, 3].map((i) => (
          <text key={i} x="2" y={-(R * i) / 3 + 7} fontSize="6" className="fill-muted-foreground">{distance((range * i) / 3)}</text>
        ))}
        {points.map(({ t, x, y }) => {
          const on = focus === t.key;
          return (
            <g key={t.key} role="button" tabIndex={0} aria-label={`${t.name}, prioridade ${t.score}`} className="cursor-pointer outline-none"
              onClick={() => onFocus(t.key)} onKeyDown={(e) => (e.key === "Enter" || e.key === " ") && (e.preventDefault(), onFocus(t.key))}>
              <title>{`${t.name} · ${t.score}`}</title>
              {(on || t.tier === "quente") && <circle cx={x} cy={y} r={on ? 8 : 5.5} fill={TIER_COLOR[t.tier]} fillOpacity="0.25" />}
              <circle cx={x} cy={y} r={on ? 4 : 2.8} fill={TIER_COLOR[t.tier]} className="stroke-background" strokeWidth="0.8" />
            </g>
          );
        })}
      </svg>
      <figcaption className="flex flex-wrap justify-center gap-3 text-xs text-muted-foreground">
        {searching ? "Varrendo o território…" : !searched ? "Escolha a cidade e varra o território." : (
          <>
            {(Object.keys(TIER_COLOR) as (keyof typeof TIER_COLOR)[]).map((tier) => (
              <span key={tier} className="flex items-center gap-1.5 capitalize">
                <span className="size-2 rounded-full" style={{ backgroundColor: TIER_COLOR[tier] }} />
                {tier} {targets.filter((t) => t.tier === tier).length}
              </span>
            ))}
          </>
        )}
      </figcaption>
    </figure>
  );
}
