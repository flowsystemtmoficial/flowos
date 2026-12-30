"use client";

// Sino do cabeçalho: a Central de comando. O que fazer primeiro, resolver sem sair da tela
// e, com a fila limpa, a próxima jogada de crescimento.
import { ArrowRight, Bell, Bug, CircleCheckBig, CircleDollarSign, LifeBuoy, ListChecks, MessageCircle, TriangleAlert, Zap, type LucideIcon } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { plays } from "@/lib/gestao/plays";
import { fee, money, useTenants } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn } from "@/components/imobgrowth/app/ui";
import { usePendencias, type Notice, type Tone } from "./usePendencias";

/** Seções do usePendencias na ordem de urgência, a mesma do cabeçalho. */
const AREAS: { href: string; chip: string; verb: string; icon: LucideIcon }[] = [
  { href: "/gestao/clientes", chip: "Cobrança", verb: "Cobrar", icon: CircleDollarSign },
  { href: "/gestao/suporte/erros", chip: "Erros", verb: "Corrigir", icon: Bug },
  { href: "/gestao/suporte", chip: "Suporte", verb: "Responder", icon: LifeBuoy },
  { href: "/gestao/tarefas", chip: "Tarefas", verb: "Concluir", icon: ListChecks },
];

const TONE: Record<Tone, { bar: string; icon: string; card: string; text: string }> = {
  red: { bar: "bg-red-500", icon: "bg-red-500/15 text-red-500", card: "border-red-500/40 from-red-500/15 shadow-red-500/20", text: "text-red-500" },
  amber: { bar: "bg-amber-400", icon: "bg-amber-400/15 text-amber-500", card: "border-amber-400/40 from-amber-400/15 shadow-amber-400/20", text: "text-amber-500" },
};

const PREVIEW = 5;
const LIMIT = 30;

const SMALL = "h-7 shrink-0 gap-1 px-2.5 py-0 text-xs";
const GHOST_LINK = "inline-flex items-center justify-center rounded-lg border border-border font-semibold hover:bg-muted";
const WHATSAPP_LINK = "inline-flex items-center justify-center rounded-lg bg-emerald-600 font-semibold text-white hover:bg-emerald-500";

export function NotificationsBell() {
  const { sections, loading } = usePendencias();
  const tenants = useTenants();
  const { busy, run } = useAction();
  const [open, setOpen] = useState(false);
  const [filter, setFilter] = useState("all");
  const [pending, setPending] = useState("");

  const areas = AREAS.flatMap((area) => {
    const section = sections.find((s) => s.href === area.href);
    return section ? [{ ...area, tone: section.tone, failed: section.failed, label: section.label, items: section.items }] : [];
  });
  const total = areas.reduce((sum, a) => sum + a.items.length, 0);
  const failed = areas.filter((a) => a.failed);
  const filled = areas.filter((a) => a.items.length > 0);
  const urgent = filled.some((a) => a.tone === "red");
  // Área zerada depois de resolver tudo volta para "Tudo".
  const selected = filled.find((a) => a.href === filter);

  const top = filled[0];
  const first = top?.items[0];

  const overdue = new Set(areas.find((a) => a.href === "/gestao/clientes")?.items.map((i) => i.key));
  const atRisk = (tenants.data ?? []).filter((t) => overdue.has(t.id)).reduce((sum, t) => sum + fee(t), 0);

  // Uma jogada por cliente, a mais urgente. Cobrança já é uma área própria.
  const growth = (tenants.data ?? [])
    .flatMap((t) => {
      const play = plays(t).find((p) => p.key !== "cobrar");
      return play ? [{ ...play, id: t.id, name: t.name }] : [];
    })
    .sort((a, b) => a.rank - b.rank)
    .slice(0, 3);

  const close = () => setOpen(false);

  const act = async (key: string, fn: () => Promise<unknown>, ok: string) => {
    setPending(key);
    await run(fn, ok);
    setPending("");
  };

  /** O botão que resolve a pendência; `big` é o da jogada nº 1. */
  const action = (item: Notice, big = false) => {
    const size = big ? "h-9 flex-1 gap-1.5 px-3 text-sm" : SMALL;
    const { errorId, taskId, whatsapp } = item;
    if (errorId || taskId) {
      return (
        <Btn
          variant={big ? "primary" : "ghost"}
          className={size}
          loading={pending === item.key}
          disabled={busy}
          onClick={() => void (errorId
            ? act(item.key, () => mutate("app_errors:resolve", { id: errorId }), "Incidente marcado como resolvido.")
            : act(item.key, () => mutate("alinhamento:marcarHoje", { taskId, feito: true }), "Tarefa concluída."))}
        >
          {errorId ? "Resolver" : "Concluir"}
        </Btn>
      );
    }
    if (whatsapp) {
      return (
        <a href={whatsapp} target="_blank" rel="noreferrer" className={cn(WHATSAPP_LINK, size)}>
          <MessageCircle className="size-3.5" /> {big ? "Cobrar no WhatsApp" : "WhatsApp"}
        </a>
      );
    }
    return (
      <Link href={item.href} onClick={close} className={cn(GHOST_LINK, size)}>
        {item.href === "/gestao/suporte" ? "Responder" : "Abrir"}
      </Link>
    );
  };

  const rows = (selected ? [selected] : filled).flatMap((area) => {
    // Em "Tudo" a jogada nº 1 já está no destaque.
    const items = !selected && area === top ? area.items.slice(1) : area.items;
    return items.slice(0, selected ? LIMIT : PREVIEW).map((item) => ({ item, area }));
  });
  const hidden = selected ? [] : filled.filter((a) => a.items.length - (a === top ? 1 : 0) > PREVIEW);

  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger
        aria-label={total ? `Notificações: ${total} pendentes` : "Notificações"}
        className="relative ml-auto flex size-9 shrink-0 cursor-pointer items-center justify-center rounded-full border border-border bg-card hover:bg-muted data-[state=open]:border-primary data-[state=open]:bg-primary/15"
      >
        <Bell className="size-4" />
        {total > 0 && (
          <span className="absolute -right-1 -top-1 flex h-4 min-w-4">
            <span aria-hidden className={cn("absolute inset-0 hidden rounded-full opacity-60 motion-safe:block motion-safe:animate-ping", urgent ? "bg-red-500" : "bg-amber-400")} />
            <span className={cn("relative flex h-4 min-w-4 items-center justify-center rounded-full px-1 text-[10px] font-bold", urgent ? "bg-red-500 text-white" : "bg-amber-400 text-black")}>
              {total > 99 ? "99+" : total}
            </span>
          </span>
        )}
      </PopoverTrigger>

      <PopoverContent
        align="end"
        sideOffset={8}
        collisionPadding={8}
        aria-label="Central de comando"
        className="flex max-h-[min(75vh,var(--radix-popover-content-available-height))] w-[420px] max-w-[calc(100vw-1rem)] flex-col overflow-hidden rounded-2xl border-border p-0 shadow-2xl shadow-black/40"
      >
        <div className="shrink-0 border-b border-border bg-gradient-to-br from-primary/20 to-transparent px-4 py-3">
          <div className="flex items-start justify-between gap-3">
            <div className="min-w-0">
              <p className="flex items-center gap-1.5 text-[10px] font-bold uppercase tracking-widest text-primary">
                <Zap aria-hidden className="size-3 fill-current" /> Central de comando
              </p>
              <p className="text-lg font-bold leading-tight">
                {total ? `${total} ${total === 1 ? "pendência" : "pendências"}` : loading ? "Carregando…" : failed.length ? "Dados incompletos" : "Tudo em dia"}
              </p>
            </div>
            {atRisk > 0 && (
              <div className="shrink-0 text-right">
                <p className="text-lg font-bold leading-tight tabular-nums text-red-500">{money(atRisk)}</p>
                <p className="text-[11px] text-muted-foreground">em atraso</p>
              </div>
            )}
          </div>
          {total > 0 && (
            <div aria-hidden className="mt-2.5 flex h-1.5 gap-0.5 overflow-hidden rounded-full">
              {filled.map((a) => (
                <span key={a.href} title={`${a.chip}: ${a.items.length}`} className={cn("min-w-2", TONE[a.tone].bar)} style={{ flexGrow: a.items.length }} />
              ))}
            </div>
          )}
        </div>

        <div className="min-h-0 flex-1 overflow-y-auto">
          {failed.length > 0 && (
            <p className="flex items-center gap-2 border-b border-red-500/30 bg-red-500/10 px-4 py-2 text-xs text-red-500">
              <TriangleAlert aria-hidden className="size-4 shrink-0" /> Não carregou: {failed.map((a) => a.label).join(", ")}.
            </p>
          )}

          {!selected && top && first && (
            <div className={cn("m-3 rounded-xl border bg-gradient-to-br to-transparent p-3 shadow-lg", TONE[top.tone].card)}>
              <p className={cn("text-[10px] font-bold uppercase tracking-widest", TONE[top.tone].text)}>Jogada nº 1 · {top.verb}</p>
              <p className="mt-1 line-clamp-2 break-words font-semibold">{first.title}</p>
              <p className="truncate text-xs text-muted-foreground">{first.detail}</p>
              <div className="mt-2.5 flex gap-2">
                {action(first, true)}
                {/* Sem ação própria, o botão principal já abre a tela. */}
                {(first.errorId || first.taskId || first.whatsapp) && (
                  <Link href={first.href} onClick={close} className={cn(GHOST_LINK, "h-9 gap-1 px-3 text-sm")}>
                    Abrir <ArrowRight className="size-3.5" />
                  </Link>
                )}
              </div>
            </div>
          )}

          {total > 0 && (
            <div className="sticky top-0 z-10 flex gap-1.5 overflow-x-auto border-b border-border bg-popover px-3 py-2">
              {[{ href: "all", chip: "Tudo", count: total }, ...areas.map((a) => ({ href: a.href, chip: a.chip, count: a.items.length }))].map((c) => {
                const active = c.href === (selected?.href ?? "all");
                return (
                  <button
                    key={c.href}
                    type="button"
                    aria-pressed={active}
                    disabled={!c.count}
                    onClick={() => setFilter(c.href)}
                    className={cn(
                      "shrink-0 cursor-pointer rounded-full border px-2.5 py-1 text-xs disabled:cursor-default disabled:opacity-40",
                      active ? "border-primary bg-primary/15 font-semibold" : "border-border text-muted-foreground hover:bg-muted",
                    )}
                  >
                    {c.chip} <span className="tabular-nums">{c.count}</span>
                  </button>
                );
              })}
            </div>
          )}

          {rows.map(({ item, area }) => (
            <div key={`${area.href}:${item.key}`} className="flex items-center gap-3 px-3 py-2 hover:bg-muted/60">
              <span className={cn("flex size-8 shrink-0 items-center justify-center rounded-lg", TONE[area.tone].icon)}>
                <area.icon aria-hidden className="size-4" />
              </span>
              <Link href={item.href} onClick={close} className="min-w-0 flex-1">
                <span className="line-clamp-2 break-words text-sm">{item.title}</span>
                <span className="block truncate text-xs text-muted-foreground">{item.detail}</span>
              </Link>
              {action(item)}
            </div>
          ))}

          {hidden.map((a) => (
            <button key={a.href} type="button" onClick={() => setFilter(a.href)} className="block w-full cursor-pointer px-4 py-1.5 text-left text-xs text-primary hover:bg-muted/60">
              Ver mais em {a.chip} ({a.items.length})
            </button>
          ))}
          {selected && selected.items.length > LIMIT && (
            <Link href={selected.href} onClick={close} className="block px-4 py-1.5 text-xs text-primary hover:bg-muted/60">
              Ver todos ({selected.items.length})
            </Link>
          )}

          {total === 0 && loading && (
            <div aria-hidden className="space-y-3 p-4">
              {[0, 1, 2].map((i) => <div key={i} className="h-10 animate-pulse rounded-lg bg-muted" />)}
            </div>
          )}

          {total === 0 && !loading && failed.length === 0 && (
            <>
              <div className="flex flex-col items-center px-4 pb-4 pt-6 text-center">
                <span className="flex size-14 items-center justify-center rounded-full bg-emerald-500/15 text-emerald-500 shadow-[0_0_30px] shadow-emerald-500/30">
                  <CircleCheckBig aria-hidden className="size-7" />
                </span>
                <p className="mt-3 font-bold">Fila limpa</p>
                <p className="text-xs text-muted-foreground">
                  {growth.length ? "Nada urgente. Hora de jogar no ataque." : "Nada pendente por aqui."}
                </p>
                {!growth.length && (
                  <Link href="/gestao/clientes" onClick={close} className="mt-3 inline-flex rounded-lg bg-primary px-3.5 py-2 text-sm font-semibold text-primary-foreground hover:opacity-90">
                    Ver clientes
                  </Link>
                )}
              </div>
              {growth.length > 0 && (
                <div className="border-t border-border pb-1">
                  <p className="px-4 pb-1 pt-3 text-[10px] font-bold uppercase tracking-widest text-muted-foreground">Próximas jogadas de crescimento</p>
                  {growth.map((play) => (
                    <div key={play.id} className="flex items-center gap-3 px-3 py-2 hover:bg-muted/60">
                      <span aria-hidden className="size-2 shrink-0 rounded-full" style={{ backgroundColor: play.color }} />
                      <Link href={`/gestao/clientes/${play.id}`} onClick={close} className="min-w-0 flex-1">
                        <span className="block truncate text-sm font-semibold">{play.title}</span>
                        <span className="block truncate text-xs text-muted-foreground">{play.name} · {play.detail}</span>
                      </Link>
                      {play.whatsapp ? (
                        <a href={play.whatsapp}target="_blank" rel="noreferrer" className={cn(WHATSAPP_LINK, SMALL)}>
                          <MessageCircle className="size-3.5" /> WhatsApp
                        </a>
                      ) : (
                        <Link href={`/gestao/clientes/${play.id}`} onClick={close} className={cn(GHOST_LINK, SMALL)}>Abrir</Link>
                      )}
                    </div>
                  ))}
                </div>
              )}
            </>
          )}
        </div>

        <div className="grid shrink-0 grid-cols-2 divide-x divide-border border-t border-border text-xs font-semibold">
          {[["/gestao/tarefas", "Tarefas"], ["/gestao/clientes", "Clientes"]].map(([href, label]) => (
            <Link key={href} href={href} onClick={close} className="flex items-center justify-center gap-1 py-2.5 text-muted-foreground hover:bg-muted hover:text-foreground">
              {label} <ArrowRight aria-hidden className="size-3.5" />
            </Link>
          ))}
        </div>
      </PopoverContent>
    </Popover>
  );
}
