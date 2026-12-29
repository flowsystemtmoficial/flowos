"use client";

// Visão geral das personas: um cartão por nicho, com o foco primeiro, e as que ainda não têm nicho.
import { ArrowRight } from "lucide-react";
import Link from "next/link";
import { useWorkspace } from "@/lib/gestao/business";
import { useAln } from "@/lib/gestao/queries";
import { allNiches, nichePersonas, str, type NicheObj, type Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { Card, Page, Pill, QueryState } from "@/components/imobgrowth/app/ui";
import { useSave } from "../mapping-parts";
import { identity } from "./model";
import { NicheSelect, savePersona } from "./shared";

const isFocus = (n: NicheObj) => (n.status === "foco" ? 1 : 0);

export function PersonasScreen() {
  const ws = useWorkspace();
  const q = useAln<{ personas?: Obj[] }>("listBusiness");
  const { busy, save } = useSave();
  const infraId = ws.data?.infra?.id;
  const niches = allNiches(ws.data?.market ?? null);
  const live = niches.filter((n) => n.status !== "arquivado").sort((a, b) => isFocus(b) - isFocus(a));
  const all = nichePersonas(q.data?.personas, infraId, undefined);
  // Sem vínculo, ou presas a um nicho que foi excluído.
  const unlinked = all.filter((p) => !niches.some((n) => n.id === str(p.niche_id)));
  const ready = !!ws.data && !!q.data;

  return (
    <Page title="Personas" subtitle="De cada nicho mapeado">
      <QueryState q={ws} />
      <QueryState q={q} />
      {ready && !live.length && (
        <p className="text-sm text-muted-foreground">Nenhum nicho mapeado. <Link href="/gestao/nichos" className="underline">Criar o primeiro</Link></p>
      )}
      {ready && live.length > 0 && unlinked.length > 0 && (
        <Card className="space-y-3 border-dashed border-primary/40 p-4">
          <p className="text-sm font-bold">Sem nicho</p>
          {unlinked.map((p) => (
            <div key={str(p.id)} className="flex flex-wrap items-center justify-between gap-2">
              <span className="text-sm">{identity(p).name}</span>
              <NicheSelect persona={p} niches={niches} disabled={busy}
                onLink={(nicheId) => void save(() => savePersona(p, infraId, nicheId), `Persona vinculada a ${str(niches.find((n) => n.id === nicheId)?.name)}.`)} />
            </div>
          ))}
        </Card>
      )}
      {ready && (
        <ul className="grid items-stretch gap-4 md:grid-cols-2 xl:grid-cols-3">
          {live.map((n) => {
            const personas = all.filter((p) => str(p.niche_id) === n.id);
            return (
              <li key={n.id}>
                <Link href={`/gestao/personas/${encodeURIComponent(n.id)}`} className="block h-full">
                  <Card className={cn("flex h-full flex-col gap-3 transition-colors hover:border-primary", isFocus(n) && "border-primary/60 bg-primary/10")}>
                    <div className="flex items-start justify-between gap-2">
                      <h2 className="min-w-0 font-bold">{str(n.name) || "Sem nome"}</h2>
                      {!!isFocus(n) && <Pill color="#10B981">Em foco</Pill>}
                    </div>
                    {personas.length ? (
                      <ul className="space-y-2">
                        {personas.slice(0, 3).map((p) => {
                          const who = identity(p);
                          return (
                            <li key={str(p.id)} className="flex items-center gap-2">
                              <span aria-hidden className="flex size-9 shrink-0 items-center justify-center rounded-full bg-primary/15 text-xs font-black text-primary">{who.initials}</span>
                              <span className="min-w-0">
                                <span className="block truncate text-sm font-semibold">{who.name}</span>
                                {who.role && <span className="block truncate text-xs text-muted-foreground">{who.role}</span>}
                              </span>
                            </li>
                          );
                        })}
                      </ul>
                    ) : (
                      <p className="text-sm text-muted-foreground">Sem persona</p>
                    )}
                    <p className="mt-auto flex items-center justify-between gap-2 pt-1 text-xs font-bold">
                      <span className="text-muted-foreground">{personas.length} {personas.length === 1 ? "persona" : "personas"}</span>
                      <span className="flex items-center gap-1 text-primary">Abrir <ArrowRight className="size-3.5" /></span>
                    </p>
                  </Card>
                </Link>
              </li>
            );
          })}
        </ul>
      )}
    </Page>
  );
}
