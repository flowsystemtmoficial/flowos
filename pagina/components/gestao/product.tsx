"use client";

// Peças comuns às centrais de Produto (ImobGrowth App, Web e Sites).
import { useQuery } from "@tanstack/react-query";
import Link from "next/link";
import { useState, type ReactNode } from "react";
import { query } from "@/lib/imob-app/api";
import { cn } from "@/lib/utils";
import { Card, Page } from "@/components/imobgrowth/app/ui";
import { P, type ProductId } from "@/lib/gestao/product";

const SOURCES_BY_PRODUCT: Record<ProductId, Record<string, string>> = {
  imobgrowth: { imobgrowth: `${P.name} App`, imobgrowth_web: `${P.name} Web`, imobgrowth_site: `${P.name} Sites` },
  chefgrowth: { grillflow: "GrillFlow" },
  fightgrowth: { fitflow: "FitFlow" },
};
export const SOURCES: Record<string, string> = SOURCES_BY_PRODUCT[P.id];

export type ErrorLog = {
  _id: string; message?: string; stack?: string; breadcrumbs?: unknown; errorType?: string; status?: string;
  occurrenceCount?: number; lastSeenAt?: number | string; sourceApp?: string; appName?: string; appVersion?: string;
  currentRoute?: string; userEmail?: string; userRole?: string; organizationName?: string; organizationSlug?: string;
  platform?: string; osVersion?: string; deviceModel?: string; screenSize?: string;
};

export const when = (v?: number | string) =>
  v ? new Date(v).toLocaleString("pt-BR", { day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" }) : "—";

export const useOpenErrors = (sourceApps: string[]) =>
  useQuery({
    queryKey: ["app_errors:open", sourceApps],
    queryFn: () => query<ErrorLog[]>("app_errors:list", { status: "open", search: "", sourceApp: "all", sourceApps, sort: "recent" }),
    refetchInterval: 60_000,
  });

export const errorsLast24h = (errors: ErrorLog[]) => errors.filter((e) => e.lastSeenAt && Date.now() - new Date(e.lastSeenAt).getTime() < 86_400_000).length;

export function ErrorList({ errors, empty }: { errors: ErrorLog[]; empty: string }) {
  return (
    <Card className="space-y-2">
      <div className="flex items-center justify-between gap-2">
        <h3 className="font-bold">Logs de Erros · {errors.length} abertos</h3>
        <Link href="/gestao/suporte/erros" className="text-sm text-primary">Ver todos</Link>
      </div>
      {errors.length === 0 && <p className="text-sm text-muted-foreground">{empty}</p>}
      {errors.slice(0, 6).map((e) => (
        <div key={e._id} className="border-t border-border pt-2 text-sm">
          <div className="line-clamp-2 break-all">{e.message}</div>
          <div className="text-xs text-muted-foreground">
            {SOURCES[e.sourceApp ?? ""] ?? e.sourceApp} · {e.occurrenceCount ?? 1}× · {when(e.lastSeenAt)}{e.appVersion ? ` · v${e.appVersion}` : ""}
          </div>
        </div>
      ))}
    </Card>
  );
}

export function Hero({ title, subtitle, health, children }: { title: string; subtitle: string; health: { label: string; color: string }; children: ReactNode }) {
  return (
    <Page title={title} subtitle={subtitle} actions={<span className="text-sm font-bold" style={{ color: health.color }}>● {health.label}</span>}>
      {children}
    </Page>
  );
}

export function Section({ n, title, subtitle, children }: { n: string; title: string; subtitle?: string; children: ReactNode }) {
  return (
    <section className="space-y-3 pt-3">
      <div>
        <h2 className="text-lg font-bold"><span className="text-primary">{n}</span> {title}</h2>
        {subtitle && <p className="text-sm text-muted-foreground">{subtitle}</p>}
      </div>
      {children}
    </section>
  );
}

export type CheckGroup = [string, [id: string, title: string, detail: string][]];

const STATES = ["Pendente", "Andamento", "Feito"];

/**
 * Mesmo armazenamento do app Flutter (shared_preferences web: `flutter.<chave>` com o valor em JSON),
 * então o progresso marcado em /app aparece aqui no mesmo navegador.
 */
export function useChecklist(key: string, groups: CheckGroup[]) {
  const storage = `flutter.${key}`;
  const [checks, setChecks] = useState<Record<string, number>>(() => {
    try {
      return JSON.parse(JSON.parse(window.localStorage.getItem(storage) ?? '"{}"') as string) as Record<string, number>;
    } catch {
      return {};
    }
  });
  const ids = groups.flatMap(([, items]) => items.map(([id]) => id));
  const set = (id: string, value: number) => {
    const next = { ...checks, [id]: value };
    window.localStorage.setItem(storage, JSON.stringify(JSON.stringify(next)));
    setChecks(next);
  };
  return { checks, set, groups, done: ids.filter((id) => checks[id] === 2).length, total: ids.length };
}

export function Checklist({ list }: { list: ReturnType<typeof useChecklist> }) {
  return (
    <div className="grid gap-3 lg:grid-cols-3">
      {list.groups.map(([group, items]) => (
        <Card key={group} className="space-y-3">
          <h3 className="font-bold">{group}</h3>
          {items.map(([id, title, detail]) => (
            <div key={id}>
              <div className="text-sm font-semibold">{title}</div>
              <div className="text-xs text-muted-foreground">{detail}</div>
              <div className="mt-1 flex gap-1">
                {STATES.map((label, i) => (
                  <button key={label} type="button" aria-pressed={(list.checks[id] ?? 0) === i} onClick={() => list.set(id, i)}
                    className={cn("cursor-pointer rounded-full border px-2 py-0.5 text-xs", (list.checks[id] ?? 0) === i ? "border-primary bg-primary/15 font-semibold" : "border-border text-muted-foreground")}>
                    {label}
                  </button>
                ))}
              </div>
            </div>
          ))}
        </Card>
      ))}
    </div>
  );
}
