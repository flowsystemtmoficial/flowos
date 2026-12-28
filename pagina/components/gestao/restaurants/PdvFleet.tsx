"use client";

import { ChevronRight, Copy, Monitor } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { toast } from "sonner";
import { Card, Empty, Pill, copy } from "@/components/imobgrowth/app/ui";
import { Chips } from "../parts";
import type { Restaurant } from "./data";
import {
  AMBER, DEVICE_STATES, SEVERITY, deviceState, duration, incidentAnchor, isOutdated, latestVersion, when,
  type Device, type Incident,
} from "./pdv";

const OCCURRENCES = 5;

/** Um cartão por computador instalado. */
export function PdvFleet({ devices, restaurants }: { devices: Device[]; restaurants: Map<string, Restaurant> }) {
  const [filter, setFilter] = useState("all");
  const latest = latestVersion(devices);
  const list = devices.filter((d) => filter === "all" || deviceState(d) === filter);
  const options = {
    all: `Todos ${devices.length}`,
    ...Object.fromEntries(
      Object.entries(DEVICE_STATES).map(([key, s]) => [key, `${s.label} ${devices.filter((d) => deviceState(d) === key).length}`]),
    ),
  };
  return (
    <section id="caixas" className="scroll-mt-28 space-y-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h2 className="text-lg font-bold tracking-tight">Caixas</h2>
        <Chips options={options} value={filter} onChange={setFilter} />
      </div>
      {list.length === 0 && <Empty>Nenhum caixa neste estado.</Empty>}
      <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
        {list.map((d) => {
          const key = deviceState(d);
          const state = DEVICE_STATES[key];
          return (
            <Link key={`${d.orgSlug}-${d.deviceId}`} href={`/gestao/clientes/${d.orgSlug}`} className="block">
              <Card className="h-full transition hover:-translate-y-0.5 hover:shadow-lg motion-reduce:transform-none">
                <div className="flex items-start gap-3">
                  <span className="relative flex size-10 shrink-0 items-center justify-center rounded-xl" style={{ color: state.color, backgroundColor: `${state.color}22` }}>
                    <Monitor className="size-5" />
                    <span className="absolute -top-1 -right-1 flex size-3">
                      {key === "online" && <span className="absolute inset-0 animate-ping rounded-full opacity-75 motion-reduce:hidden" style={{ backgroundColor: state.color }} />}
                      <span className="relative size-3 rounded-full border-2 border-card" style={{ backgroundColor: state.color }} />
                    </span>
                  </span>
                  <span className="min-w-0 flex-1">
                    <span className="block truncate font-bold">{restaurants.get(d.orgSlug)?.nome ?? d.orgSlug}</span>
                    <span className="block truncate text-xs text-muted-foreground">{d.machineName ?? "Computador sem nome"}</span>
                  </span>
                  <Pill color={state.color}>{state.label}</Pill>
                </div>
                <p className="mt-3 text-sm font-semibold">Visto há {duration(d.lastSeen)}</p>
                <p className="truncate text-xs text-muted-foreground">{when(d.lastSeen)} · {d.os ?? "sistema desconhecido"}</p>
                <div className="mt-2 flex flex-wrap gap-1.5">
                  <Pill>v{d.appVersion ?? "?"}</Pill>
                  {isOutdated(d, latest) && <Pill color={AMBER}>desatualizado</Pill>}
                </div>
              </Card>
            </Link>
          );
        })}
      </div>
    </section>
  );
}

/** Problemas agrupados, com causa e próximo passo. */
export function PdvDiagnosis({ list, restaurants }: { list: Incident[]; restaurants: Map<string, Restaurant> }) {
  const total = list.reduce((s, i) => s + i.count, 0);
  return (
    <section className="space-y-3">
      <div className="flex flex-wrap items-baseline justify-between gap-2">
        <h2 className="text-lg font-bold tracking-tight">Diagnóstico</h2>
        <p className="text-xs text-muted-foreground">
          {list.length} {list.length === 1 ? "problema" : "problemas"} · {total} registros em 14 dias
        </p>
      </div>
      {list.length === 0 && <Empty>Nenhum erro registrado.</Empty>}
      {list.map((i) => (
        <IncidentCard key={i.key} incident={i} share={(i.count / total) * 100} restaurants={restaurants} />
      ))}
    </section>
  );
}

function IncidentCard({ incident: i, share, restaurants }: { incident: Incident; share: number; restaurants: Map<string, Restaurant> }) {
  const severity = SEVERITY[i.severity];
  const names = i.orgs.map((slug) => restaurants.get(slug)?.nome ?? slug).join(", ");
  return (
    <details id={incidentAnchor(i.key)} className="group scroll-mt-28 overflow-hidden rounded-2xl border border-border bg-card text-card-foreground">
      <summary className="cursor-pointer list-none p-4 hover:bg-muted/40 [&::-webkit-details-marker]:hidden">
        <div className="flex items-start gap-3">
          <Pill color={severity.color}>{severity.label}</Pill>
          <span className="min-w-0 flex-1">
            <span className="line-clamp-2 font-bold break-words">{i.title}</span>
            <span className="block text-xs text-muted-foreground">
              {names || `${i.orgCount} restaurante(s)`} · v{i.lastVersion ?? "?"} · última há {duration(i.lastSeen)}
            </span>
          </span>
          <b className="shrink-0 text-lg tabular-nums">{i.count}×</b>
          <ChevronRight className="mt-1 size-4 shrink-0 text-muted-foreground transition group-open:rotate-90" />
        </div>
        <div className="mt-3 h-1.5 overflow-hidden rounded-full bg-muted">
          <div className="h-full rounded-full" style={{ width: `${share}%`, backgroundColor: severity.color }} />
        </div>
        {i.action && (
          <p className="mt-3 text-sm"><b style={{ color: severity.color }}>O que fazer: </b>{i.action}</p>
        )}
      </summary>

      <div className="space-y-4 border-t border-border p-4 text-sm">
        {i.cause && <p className="text-muted-foreground">{i.cause}</p>}
        <ul className="space-y-1">
          {i.messages.map((m) => (
            <li key={m.signature} className="flex justify-between gap-3 text-xs">
              <span className="min-w-0 break-all">{m.message}</span>
              <span className="shrink-0 text-muted-foreground tabular-nums">{m.level} · {m.count}×</span>
            </li>
          ))}
        </ul>
        {i.occurrences.slice(0, OCCURRENCES).map((o) => {
          const text = [
            `${o.level} ${o.source ?? ""}: ${o.message ?? ""}`,
            `${o.orgSlug} · v${o.appVersion ?? "?"} · ${when(o.occurredAt)}`,
            o.stack ?? "",
          ].join("\n").trim();
          return (
            <div key={o.id} className="rounded-xl bg-muted/50 p-3">
              <div className="flex items-center justify-between gap-2 text-xs text-muted-foreground">
                <span>{restaurants.get(o.orgSlug)?.nome ?? o.orgSlug} · {o.source ?? "app"} · {when(o.occurredAt)}</span>
                <button type="button" title="Copiar" aria-label="Copiar ocorrência" onClick={() => void copy(text, (m) => toast.success(m))}
                  className="shrink-0 cursor-pointer rounded-md p-1 hover:bg-muted hover:text-foreground">
                  <Copy className="size-3.5" />
                </button>
              </div>
              {o.stack && <pre className="mt-2 max-h-48 overflow-auto text-[11px] leading-relaxed whitespace-pre-wrap break-all">{o.stack}</pre>}
            </div>
          );
        })}
      </div>
    </details>
  );
}
