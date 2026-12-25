"use client";

// Desenhos da infraestrutura (infra_connections_views.dart): o ciclo entre camadas e as ligações entre as peças.
import Link from "next/link";
import { useEffect, useState } from "react";
import { ITEM_TYPES, LAYERS, buildGraph, isModuleNode, layerName, type Link as InfraLink } from "@/lib/imob-gestao/infra";

type Graph = ReturnType<typeof buildGraph>;

export const LAYER_COLORS: Record<string, string> = {
  dados: "#38BDF8", inteligencia: "#A78BFA", orquestracao: "#F59E0B", interface: "#34D399", governanca: "#F472B6",
};
const FLOW: Record<string, string> = { ok: "#34D399", parcial: "#FBBF24", rompido: "#F87171" };
const STATE: Record<string, [string, string]> = { viva: ["Viva", "#34D399"], planejada: ["Parada", "#FBBF24"], vazia: ["Vazia", "#F87171"] };

const W = 780, H = 520, NW = 232, NH = 134, SIDE = 40, TOP = 62;
const RECTS: Record<string, [number, number]> = {
  dados: [SIDE, TOP],
  inteligencia: [W - SIDE - NW, TOP],
  orquestracao: [W - SIDE - NW, H - TOP - NH],
  interface: [SIDE, H - TOP - NH],
};
/** Onde sai e onde chega cada seta do ciclo. */
const EDGES: Record<string, [number, number, number, number]> = {
  dados: [SIDE + NW, TOP + NH / 2, W - SIDE - NW, TOP + NH / 2],
  inteligencia: [W - SIDE - NW / 2, TOP + NH, W - SIDE - NW / 2, H - TOP - NH],
  orquestracao: [W - SIDE - NW, H - TOP - NH / 2, SIDE + NW, H - TOP - NH / 2],
  interface: [SIDE + NW / 2, H - TOP - NH, SIDE + NW / 2, TOP + NH],
};

export function SystemMap({ graph }: { graph: Graph }) {
  const count = (layer: string) => graph.nodes.filter((n) => n.layer === layer);
  const modules = graph.nodes.filter((n) => isModuleNode(n.id));
  const linked = new Set(graph.links.flatMap((l) => [l.from, l.to]));
  const loose = graph.nodes.filter((n) => n.active && !linked.has(n.id));
  const given = new Set(modules.flatMap((m) => m.provides.map((p) => p.trim().toLowerCase())));
  const unmet = modules.flatMap((m) => m.needs.filter((n) => !given.has(n.trim().toLowerCase())).map((need) => `${m.name} precisa de ${need}`));
  const covered = (layer: string) => {
    const used = new Set(count(layer).map((n) => n.type));
    return (ITEM_TYPES[layer] ?? []).filter((t) => used.has(t.id)).length;
  };
  const govAlive = graph.state("governanca") === "viva";

  const hub = (y: number, href: string, color: string, title: string, detail: string) => (
    <Link href={href}>
      <rect x={W / 2 - 140} y={y} width={280} height={40} rx={20} fill="var(--card)" stroke={color} strokeWidth={1.4} />
      <text x={W / 2} y={y + 17} textAnchor="middle" fontSize={12} fontWeight={700} fill="currentColor">{title}</text>
      <text x={W / 2} y={y + 31} textAnchor="middle" fontSize={11} fill="currentColor" opacity={0.65}>{detail}</text>
    </Link>
  );

  return (
    <>
      <div className="overflow-x-auto rounded-lg border border-border bg-card">
        <svg viewBox={`0 0 ${W} ${H}`} className="mx-auto w-full min-w-[640px] max-w-[780px]" role="img" aria-label="Ciclo entre as camadas">
          <rect x={3} y={20} width={W - 6} height={H - 40} rx={28} fill="none" stroke={LAYER_COLORS.governanca}
            strokeWidth={1.6} opacity={govAlive ? 0.8 : 0.4} strokeDasharray={govAlive ? undefined : "7 5"} />
          {graph.cycle.map((c) => {
            const [x1, y1, x2, y2] = EDGES[c.a];
            const color = FLOW[c.flow];
            const angle = (Math.atan2(y2 - y1, x2 - x1) * 180) / Math.PI;
            return (
              <g key={c.verb}>
                <line x1={x1} y1={y1} x2={x2} y2={y2} stroke={color} strokeWidth={2.5} strokeDasharray={c.flow === "rompido" ? "7 5" : undefined} />
                <path d="M0 0 L-9 -5 L-9 5 Z" fill={color} transform={`translate(${x2} ${y2}) rotate(${angle})`} />
                {c.flow === "ok" && (
                  <circle r={3.5} fill={color} className="motion-reduce:hidden">
                    <animateMotion dur="3s" repeatCount="indefinite" path={`M${x1} ${y1} L${x2} ${y2}`} />
                  </circle>
                )}
                <rect x={(x1 + x2) / 2 - 40} y={(y1 + y2) / 2 - 11} width={80} height={22} rx={11} fill="var(--card)" stroke={color} />
                <text x={(x1 + x2) / 2} y={(y1 + y2) / 2 + 4} textAnchor="middle" fontSize={11} fontWeight={700} fill="currentColor">{c.verb}</text>
              </g>
            );
          })}
          {Object.entries(RECTS).map(([id, [x, y]]) => {
            const layer = LAYERS.find((l) => l.id === id)!;
            const [label, stateColor] = STATE[graph.state(id)];
            const mine = count(id);
            return (
              <Link key={id} href={`/gestao/infraestrutura/${id}`}>
                <rect x={x} y={y} width={NW} height={NH} rx={16} fill="var(--card)" />
                <rect x={x} y={y} width={NW} height={NH} rx={16} fill={LAYER_COLORS[id]} fillOpacity={0.1}
                  stroke={LAYER_COLORS[id]} strokeWidth={1.4} strokeOpacity={mine.length ? 0.85 : 0.35} />
                <text x={x + 14} y={y + 26} fontSize={15} fontWeight={800} fill="currentColor">{layer.name}</text>
                <text x={x + NW - 14} y={y + 26} textAnchor="end" fontSize={11} fontWeight={700} fill={stateColor}>{label}</text>
                <text x={x + 14} y={y + 50} fontSize={11} fill="currentColor" opacity={0.65}>{layer.purpose}</text>
                <text x={x + 14} y={y + 78} fontSize={12} fill="currentColor">
                  {mine.filter((n) => n.active).length} ativo(s) de {mine.length} peça(s)
                </text>
                <text x={x + 14} y={y + 104} fontSize={11} fill="currentColor" opacity={0.65}>
                  Checklist {covered(id)}/{layer.checklist.length}
                </text>
                <rect x={x + 14} y={y + 114} width={NW - 28} height={4} rx={2} fill="currentColor" opacity={0.15} />
                <rect x={x + 14} y={y + 114} width={((NW - 28) * covered(id)) / layer.checklist.length} height={4} rx={2} fill={LAYER_COLORS[id]} />
              </Link>
            );
          })}
          {hub(2, "/gestao/infraestrutura/governanca", LAYER_COLORS.governanca, "Governança · mede e protege",
            `${count("governanca").filter((n) => n.active).length} ativo(s)`)}
          {hub(H - 42, "/gestao/modulos", "#60A5FA", "Banco de Módulos",
            `${modules.length} encaixado(s) · ${modules.filter((m) => m.active).length} ativo(s)`)}
        </svg>
      </div>
      <p className="flex flex-wrap justify-center gap-4 text-xs text-muted-foreground">
        {[["ok", "Fluindo: ativas e ligadas"], ["parcial", "Parcial: falta ativar ou ligar"], ["rompido", "Rompido: uma ponta vazia"]].map(([k, t]) => (
          <span key={k} className="flex items-center gap-1.5"><span className="h-0.5 w-4" style={{ background: FLOW[k] }} />{t}</span>
        ))}
      </p>
      <div className="rounded-lg border p-3 text-sm" style={{ borderColor: graph.bottleneck ? FLOW.parcial : FLOW.ok }}>
        {graph.bottleneck ? <><strong>Próximo gargalo:</strong> {graph.bottleneck}</> : "Todas as camadas estão vivas e ligadas. Próximo passo: medir na Governança."}
      </div>
      {!!loose.length && (
        <p className="text-sm"><strong>Peças soltas ({loose.length})</strong> · ativas sem ligação:{" "}
          <span className="text-muted-foreground">{loose.slice(0, 20).map((n) => n.name).join(", ")}{loose.length > 20 ? ` +${loose.length - 20}` : ""}</span>
        </p>
      )}
      {!!unmet.length && (
        <div className="text-sm">
          <strong>Módulos sem quem entregue ({unmet.length})</strong>
          <ul className="list-disc pl-5 text-muted-foreground">{unmet.slice(0, 10).map((u) => <li key={u}>{u}</li>)}</ul>
        </div>
      )}
    </>
  );
}

const COL = 210, GAP = 76, ROW = 48, SPACE = 12, HEAD = 44, PAD = 24;

/** Passos de uma jornada na ordem do trabalho: começa por quem não recebe nada dentro dela. */
function steps(links: InfraLink[]) {
  const targets = new Set(links.map((l) => l.to));
  const queue = links.filter((l) => !targets.has(l.from)).map((l) => l.from);
  const out: InfraLink[] = [];
  if (!queue.length && links.length) queue.push(links[0].from);
  for (let i = 0; i < queue.length; i++) {
    for (const l of links) {
      if (l.from !== queue[i] || out.includes(l)) continue;
      out.push(l);
      queue.push(l.to);
    }
  }
  return [...out, ...links.filter((l) => !out.includes(l))];
}

/** Tudo o que chega na peça e tudo o que sai dela. */
function pathOf(links: InfraLink[], id: string) {
  const out = new Set<InfraLink>();
  for (const forward of [true, false]) {
    const queue = [id];
    const seen = new Set(queue);
    for (let i = 0; i < queue.length; i++) {
      for (const l of links) {
        if ((forward ? l.from : l.to) !== queue[i]) continue;
        out.add(l);
        const next = forward ? l.to : l.from;
        if (!seen.has(next)) {
          seen.add(next);
          queue.push(next);
        }
      }
    }
  }
  return out;
}

/** `key={journey}` no pai reinicia a animação. */
export function LinksMap({ graph, journey, selected, onSelect }: { graph: Graph; journey: string; selected: string; onSelect: (id: string) => void }) {
  const [step, setStep] = useState(0);
  const ordered = journey ? steps(graph.links.filter((l) => l.journey.split("|").includes(journey))) : [];
  const total = ordered.length;
  useEffect(() => {
    if (!total) return;
    const timer = setInterval(() => setStep((s) => (s < total - 1 ? s + 1 : s)), 1100);
    return () => clearInterval(timer);
  }, [total]);

  if (!graph.nodes.length) return <p className="text-sm text-muted-foreground">Nenhuma peça cadastrada nas camadas.</p>;

  const columns = LAYERS.map((l) => graph.nodes.filter((n) => n.layer === l.id));
  const rows = Math.max(1, ...columns.map((c) => c.length));
  const width = PAD * 2 + columns.length * COL + (columns.length - 1) * GAP;
  const height = PAD * 2 + HEAD + rows * (ROW + SPACE);
  const pos = new Map<string, { col: number; x: number; y: number }>();
  columns.forEach((nodes, col) => nodes.forEach((n, row) => pos.set(n.id, { col, x: PAD + col * (COL + GAP), y: PAD + HEAD + row * (ROW + SPACE) })));

  const lit = journey ? new Set(ordered.slice(0, step + 1)) : selected ? pathOf(graph.links, selected) : new Set<InfraLink>();
  const focused = !!journey || !!selected;
  const litNodes = new Set([selected, ...[...lit].flatMap((l) => [l.from, l.to])]);

  const curve = (l: InfraLink) => {
    const a = pos.get(l.from)!, b = pos.get(l.to)!;
    const y1 = a.y + ROW / 2, y2 = b.y + ROW / 2;
    if (a.col === b.col) {
      const x = a.x + COL;
      return { d: `M${x} ${y1} C${x + 48} ${y1} ${x + 48} ${y2} ${x} ${y2}`, angle: 180, x2: x, y2, mx: x + 36 };
    }
    const forward = b.col > a.col;
    const x1 = forward ? a.x + COL : a.x, x2 = forward ? b.x : b.x + COL;
    const bend = (x2 - x1) / 2;
    return { d: `M${x1} ${y1} C${x1 + bend} ${y1} ${x2 - bend} ${y2} ${x2} ${y2}`, angle: forward ? 0 : 180, x2, y2, mx: (x1 + x2) / 2 };
  };

  return (
    <div className="max-h-[70vh] overflow-auto rounded-lg border border-border bg-card">
      <svg width={width} height={height} viewBox={`0 0 ${width} ${height}`} role="img" aria-label="Ligações entre as peças">
        {LAYERS.map((layer, col) => (
          <text key={layer.id} x={PAD + col * (COL + GAP)} y={PAD + 18} fontSize={14} fontWeight={800} fill={LAYER_COLORS[layer.id]}>{layer.name}</text>
        ))}
        {graph.links.map((l) => {
          const c = curve(l);
          const on = lit.has(l);
          const color = LAYER_COLORS[graph.nodes.find((n) => n.id === l.from)!.layer];
          return (
            <g key={`${l.from}>${l.to}`} opacity={focused ? (on ? 1 : 0.08) : 0.55}>
              <path d={c.d} fill="none" stroke={color} strokeWidth={on ? 2.5 : 1.5} strokeDasharray={l.auto ? "6 4" : undefined} />
              <path d="M0 0 L-8 -4 L-8 4 Z" fill={color} transform={`translate(${c.x2} ${c.y2}) rotate(${c.angle})`} />
              {on && l.label && (
                <text x={c.mx} y={(pos.get(l.from)!.y + pos.get(l.to)!.y) / 2 + ROW / 2 - 4} textAnchor="middle" fontSize={11} fill="currentColor">{l.label}</text>
              )}
            </g>
          );
        })}
        {graph.nodes.map((n) => {
          const p = pos.get(n.id)!;
          return (
            <g key={n.id} role="button" tabIndex={0} aria-label={`${n.name}, ${layerName(n.layer)}`} className="cursor-pointer"
              opacity={focused && !litNodes.has(n.id) ? 0.25 : n.active ? 1 : 0.6}
              onClick={() => onSelect(n.id)} onKeyDown={(e) => { if (e.key === "Enter") onSelect(n.id); }}>
              <rect x={p.x} y={p.y} width={COL} height={ROW} rx={10} fill="var(--card)" stroke={LAYER_COLORS[n.layer]}
                strokeWidth={n.id === selected ? 2.5 : 1} strokeDasharray={n.active ? undefined : "5 3"} />
              <text x={p.x + 12} y={p.y + 29} fontSize={12} fill="currentColor">
                {isModuleNode(n.id) ? "▣ " : ""}{n.name.length > 28 ? `${n.name.slice(0, 27)}…` : n.name}
              </text>
              <title>{n.name}</title>
            </g>
          );
        })}
      </svg>
    </div>
  );
}
