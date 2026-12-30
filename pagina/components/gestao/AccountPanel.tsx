"use client";

// Central de comando do avatar: quem está logado, como está o negócio, o que fazer agora e os controles rápidos.
import { useQuery } from "@tanstack/react-query";
import { ArrowRight, Check, ChevronRight, KeyRound, LogOut, Monitor, Moon, Search, Settings, Sun, Target, User, Zap } from "lucide-react";
import Link from "next/link";
import { useRef, useState, type ReactNode } from "react";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { getSession, logout, rest } from "@/lib/imob-app/api";
import { INFRA_KEY, useAln } from "@/lib/gestao/queries";
import { fee, isPaying, money, useTenants } from "@/lib/gestao/tenants";
import type { BuMetrics } from "@/lib/gestao/types";
import { cn } from "@/lib/utils";
import { useTheme } from "@/components/imobgrowth/app/Providers";
import type { ZONES } from "./menu";
import { usePendencias, type Tone } from "./usePendencias";

/** Blocos do radar, pela seção do usePendencias. */
const RADAR = [
  { href: "/gestao/clientes", label: "Atrasos" },
  { href: "/gestao/suporte/erros", label: "Erros" },
  { href: "/gestao/suporte", label: "Chamados" },
  { href: "/gestao/tarefas", label: "Tarefas" },
];

const PENDING: Record<Tone, string> = {
  red: "border-red-500/40 bg-red-500/10 text-red-500",
  amber: "border-amber-500/40 bg-amber-500/10 text-amber-500",
};

const THEMES = [
  { value: "light", label: "Claro", icon: Sun },
  { value: "dark", label: "Escuro", icon: Moon },
  { value: "system", label: "Automático", icon: Monitor },
];

const ROW = "flex w-full cursor-pointer items-center gap-2 rounded-lg px-2 py-2 text-left text-sm hover:bg-muted";

type Props = {
  zone?: (typeof ZONES)[keyof typeof ZONES];
  play?: { verb: string; title: string; detail: string; href: string };
  onOpenSearch: () => void;
};

export function AccountPanel({ zone, play, onOpenSearch }: Props) {
  const [open, setOpen] = useState(false);
  // Ao abrir a busca, o foco não volta para o avatar.
  const searching = useRef(false);
  const email = getSession()?.email ?? "";
  // Foto da própria conta; sem foto, ou com a URL quebrada, fica a inicial.
  const me = useQuery({
    queryKey: ["authMe", email],
    queryFn: () => rest<{ user: { photo_url?: string | null } }>("GET", "/auth/me"),
    staleTime: 5 * 60_000,
  });
  const photo = me.data?.user.photo_url;
  const initial = (
    <>
      {email[0] ?? <User className="size-4" />}
      {photo && (
        // eslint-disable-next-line @next/next/no-img-element
        <img key={photo} src={photo} alt="" className="absolute inset-0 size-full rounded-full object-cover" onError={(e) => (e.currentTarget.style.display = "none")} />
      )}
    </>
  );

  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger
        aria-label="Abrir central de comando"
        className="relative flex size-9 shrink-0 cursor-pointer items-center justify-center rounded-full border border-border bg-card text-sm font-bold uppercase hover:bg-muted data-[state=open]:border-primary data-[state=open]:ring-2 data-[state=open]:ring-primary/30"
      >
        {initial}
      </PopoverTrigger>
      <PopoverContent
        align="end"
        sideOffset={8}
        className="max-h-[var(--radix-popover-content-available-height)] w-80 max-w-[calc(100vw-1rem)] overflow-y-auto rounded-2xl border-0 p-0 shadow-2xl [scrollbar-width:none] [&::-webkit-scrollbar]:hidden"
        onCloseAutoFocus={(e) => {
          if (searching.current) e.preventDefault();
          searching.current = false;
        }}
      >
        <Panel
          zone={zone}
          play={play}
          email={email}
          initial={initial}
          close={() => setOpen(false)}
          search={() => {
            searching.current = true;
            setOpen(false);
            onOpenSearch();
          }}
        />
      </PopoverContent>
    </Popover>
  );
}

type PanelProps = Pick<Props, "zone" | "play"> & { email: string; initial: ReactNode; close: () => void; search: () => void };

/** Só monta com o painel aberto: é quando a meta é buscada. */
function Panel({ zone, play, email, initial, close, search }: PanelProps) {
  const tenants = useTenants();
  const metrics = useAln<BuMetrics>("getBuMetrics", { key: INFRA_KEY });
  const { sections, loading } = usePendencias();
  const { mode, setMode } = useTheme();

  const paying = tenants.data?.filter(isPaying);
  const mrr = paying?.reduce((total, t) => total + fee(t), 0);

  // A meta de MRR em aberto com prazo mais próximo; todas batidas, a de prazo mais distante.
  const goals = (metrics.data?.metas ?? []).filter((m) => m.metric === "mrr").sort((a, b) => a.dueOn.localeCompare(b.dueOn));
  const goal = goals.find((m) => !m.atingida) ?? goals[goals.length - 1];
  const percent = Math.min(100, Math.max(0, Math.round(goal?.progressoPct ?? 0)));

  // Sem resposta não é "em dia".
  const failed = sections.some((s) => s.failed);
  const allClear = !loading && !failed && sections.every((s) => s.items.length === 0);

  const hour = new Date().getHours();
  const greeting = hour >= 5 && hour < 12 ? "Bom dia" : hour >= 12 && hour < 18 ? "Boa tarde" : "Boa noite";

  return (
    <>
      <div className={cn("flex items-center gap-3 border-b border-border bg-gradient-to-br to-transparent p-4", zone?.active ?? "from-primary/20")}>
        <span aria-hidden className="relative flex size-12 shrink-0 items-center justify-center rounded-full border-2 border-primary bg-card text-lg font-bold uppercase ring-4 ring-primary/15">
          {initial}
        </span>
        <div className="min-w-0">
          <p className="font-bold">{greeting}</p>
          <p className="truncate text-xs text-muted-foreground" title={email}>{email}</p>
        </div>
      </div>

      <div className="space-y-3 p-3">
        <section className="rounded-xl border border-border bg-card p-3">
          <div className="flex items-end justify-between gap-2">
            <Link href="/gestao/financeiro/visao-geral" onClick={close} className="min-w-0 hover:opacity-80">
              <p className="text-[10px] font-bold uppercase tracking-widest text-muted-foreground">MRR</p>
              <p className="truncate text-2xl font-bold tabular-nums">{tenants.isError ? "—" : mrr === undefined ? "…" : money(mrr)}</p>
            </Link>
            {paying && (
              <Link href="/gestao/clientes" onClick={close} className="shrink-0 pb-1 text-xs text-muted-foreground hover:text-foreground">
                <b className="text-foreground">{paying.length}</b> {paying.length === 1 ? "pagante" : "pagantes"}
              </Link>
            )}
          </div>

          <Link href="/gestao/visao-geral" onClick={close} className="mt-2 block border-t border-border pt-2 text-xs hover:opacity-80">
            {goal ? (
              <>
                <span className="flex items-center justify-between gap-2">
                  <span className="truncate text-muted-foreground">
                    Meta {money(goal.alvo)} até {goal.dueOn.split("-").reverse().join("/")}
                  </span>
                  <b className={cn("shrink-0 tabular-nums", goal.atingida ? "text-emerald-500" : goal.atrasada && "text-red-500")}>
                    {goal.atingida ? "Batida" : `${percent}%`}
                  </b>
                </span>
                <span aria-hidden className="mt-1.5 block h-1.5 overflow-hidden rounded-full bg-muted">
                  <span
                    className={cn("block h-full rounded-full", goal.atingida ? "bg-emerald-500" : goal.atrasada ? "bg-red-500" : "bg-primary")}
                    style={{ width: `${goal.atingida ? 100 : percent}%` }}
                  />
                </span>
              </>
            ) : (
              <span className="flex items-center gap-1.5 text-muted-foreground">
                <Target aria-hidden className="size-3.5" />
                {metrics.isError ? "A meta não carregou" : metrics.isLoading ? "Carregando meta…" : "Definir meta de MRR"}
              </span>
            )}
          </Link>
        </section>

        <nav aria-label="Pendências" className="grid grid-cols-4 gap-2">
          {RADAR.map(({ href, label }) => {
            const section = sections.find((s) => s.href === href);
            const count = section?.items.length ?? 0;
            const unknown = !section || section.failed || (loading && !count);
            return (
              <Link
                key={href}
                href={href}
                onClick={close}
                className={cn(
                  "flex flex-col items-center rounded-xl border py-2 hover:brightness-125",
                  unknown ? "border-border text-muted-foreground" : count ? PENDING[section.tone] : "border-emerald-500/30 text-emerald-500",
                )}
              >
                <span className="flex h-6 items-center text-lg font-bold tabular-nums">
                  {unknown ? (section?.failed ? "—" : "…") : count || <Check aria-label="Zerado" className="size-4" />}
                </span>
                <span className="text-[10px] text-muted-foreground">{label}</span>
              </Link>
            );
          })}
        </nav>

        {play ? (
          <Link href={play.href} onClick={close} className="flex items-center gap-2 rounded-xl border border-amber-400/40 bg-amber-400/10 p-3 hover:bg-amber-400/20">
            <Zap aria-hidden className="size-4 shrink-0 fill-amber-400 text-amber-400" />
            <span className="min-w-0 flex-1">
              <span className="block text-[10px] font-bold uppercase tracking-widest text-amber-500">Próxima jogada</span>
              <span className="block truncate text-sm font-semibold">{play.verb}: {play.title}</span>
              <span className="block truncate text-xs text-muted-foreground">{play.detail}</span>
            </span>
            <ArrowRight aria-hidden className="size-4 shrink-0" />
          </Link>
        ) : allClear ? (
          <p className="flex items-center gap-2 rounded-xl border border-emerald-500/30 bg-emerald-500/10 p-3 text-sm font-semibold text-emerald-500">
            <Check aria-hidden className="size-4 shrink-0" /> Tudo em dia
          </p>
        ) : (
          (loading || failed) && (
            <p className="rounded-xl border border-border p-3 text-xs text-muted-foreground">
              {loading ? "Procurando a próxima jogada…" : "Não deu para checar todas as pendências."}
            </p>
          )
        )}
      </div>

      <div className="border-t border-border p-2">
        <div role="group" aria-label="Tema" className="mb-1 grid grid-cols-3 gap-1 rounded-lg bg-muted p-1">
          {THEMES.map((t) => (
            <button
              key={t.value}
              type="button"
              aria-pressed={mode === t.value}
              aria-label={t.label}
              title={t.label}
              onClick={() => setMode(t.value)}
              className={cn("flex cursor-pointer justify-center rounded-md py-1.5", mode === t.value ? "bg-card text-primary shadow-sm" : "text-muted-foreground hover:text-foreground")}
            >
              <t.icon className="size-4" />
            </button>
          ))}
        </div>
        <button type="button" onClick={search} className={ROW}>
          <Search className="size-4" /> Buscar tela
          <kbd className="ml-auto rounded border border-border bg-muted px-1.5 font-sans text-[10px]">Ctrl K</kbd>
        </button>
        <Link href="/gestao/configuracoes" onClick={close} className={ROW}>
          <Settings className="size-4" /> Configurações <ChevronRight aria-hidden className="ml-auto size-4 text-muted-foreground" />
        </Link>
        <Link href="/gestao/senha" onClick={close} className={ROW}>
          <KeyRound className="size-4" /> Alterar senha <ChevronRight aria-hidden className="ml-auto size-4 text-muted-foreground" />
        </Link>
      </div>

      <div className="border-t border-border p-2">
        <button type="button" onClick={() => void logout()} className={cn(ROW, "text-red-500 hover:bg-red-500/10")}>
          <LogOut className="size-4" /> Sair
        </button>
      </div>
    </>
  );
}
