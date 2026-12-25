"use client";

// Cabeçalho do painel: onde estou, sinais vitais do negócio e a próxima jogada.
import { ArrowRight, ChevronLeft, ChevronRight, KeyRound, LogOut, Menu, Search, Settings, User, Zap } from "lucide-react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { useState } from "react";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { getSession, logout } from "@/lib/imob-app/api";
import { fee, isPaying, money, useTenants } from "@/lib/imob-gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn } from "../app/ui";
import { hasPath, SCREENS, ZONES } from "./menu";
import { NotificationsBell } from "./NotificationsBell";
import { usePendencias, type Tone } from "./usePendencias";

/** Seções do usePendencias que viram sinal vital e jogada, da mais urgente para a menos. */
const PRIORITY: { href: string; verb: string; signal?: [one: string, many: string] }[] = [
  { href: "/gestao/clientes", verb: "Cobrar", signal: ["atraso", "atrasos"] },
  { href: "/gestao/logs-erros", verb: "Corrigir", signal: ["erro", "erros"] },
  { href: "/gestao/suporte", verb: "Responder", signal: ["chamado", "chamados"] },
  { href: "/gestao/tarefas", verb: "Concluir" },
];

const DOT: Record<Tone | "ok" | "off", string> = { red: "bg-red-500", amber: "bg-amber-400", ok: "bg-emerald-500", off: "bg-muted-foreground" };

function Signal({ href, dot, value, label }: { href: string; dot: keyof typeof DOT; value: string | number; label: string }) {
  return (
    <Link href={href} className="flex h-9 shrink-0 items-center gap-1.5 rounded-full border border-border bg-card px-3 text-xs hover:bg-muted">
      <span aria-hidden className={cn("size-1.5 rounded-full", DOT[dot])} />
      <span className="font-bold tabular-nums">{value}</span>
      <span className="text-muted-foreground">{label}</span>
    </Link>
  );
}

type Props = { onOpenMenu: () => void; onOpenSearch: () => void };

export function Header({ onOpenMenu, onOpenSearch }: Props) {
  const router = useRouter();
  const pathname = usePathname();
  const tenants = useTenants();
  const { sections, loading } = usePendencias();
  const [index, setIndex] = useState(0);
  const email = getSession()?.email ?? "";

  // A tela mais específica que casa com a rota.
  const screen = SCREENS.filter((s) => hasPath(s, pathname)).sort((a, b) => b.href.length - a.href.length)[0];
  const zone = screen?.zone ? ZONES[screen.zone] : undefined;

  const mrr = tenants.data?.filter(isPaying).reduce((total, t) => total + fee(t), 0);

  const plays = PRIORITY.flatMap(({ href, verb }) => (sections.find((s) => s.href === href)?.items ?? []).map((item) => ({ ...item, verb })));
  // A lista muda quando algo é resolvido: o índice nunca passa do fim.
  const current = plays.length ? index % plays.length : 0;
  const play = loading ? undefined : plays[current];
  const step = (by: number) => setIndex((current + by + plays.length) % plays.length);

  return (
    <header className="sticky top-0 z-20 border-b border-border bg-background/90 backdrop-blur">
      <div className={cn("flex items-center gap-2 bg-gradient-to-r to-transparent to-60% px-4 py-2", zone?.active ?? "from-primary/20")}>
        <Btn variant="ghost" className="lg:hidden" onClick={onOpenMenu} aria-label="Abrir menu"><Menu className="size-4" /></Btn>

        <span aria-hidden className={cn("h-9 w-[3px] shrink-0 rounded-full shadow-[0_0_10px]", zone?.bar ?? "bg-primary shadow-primary/70")} />
        <div className="min-w-0 flex-1">
          <p className={cn("truncate text-[10px] font-bold uppercase tracking-widest", zone?.text ?? "text-primary")}>{zone?.label ?? "Panorama"}</p>
          <p className="truncate text-sm">
            {screen?.group && <span className="hidden text-muted-foreground sm:inline">{screen.group} › </span>}
            <span className="font-semibold">{screen?.label ?? "ImobGrowth"}</span>
          </p>
        </div>

        <div className="hidden items-center gap-2 lg:flex">
          <Signal href="/gestao/financeiro/visao-geral" dot={tenants.isError ? "off" : "ok"} value={tenants.isError ? "—" : mrr === undefined ? "…" : money(mrr)} label="MRR" />
          {PRIORITY.map(({ href, signal }) => {
            const section = sections.find((s) => s.href === href);
            if (!signal || !section) return null;
            const count = section.items.length;
            // Sem resposta não é "zerado": nada fica verde antes da hora.
            const unknown = section.failed || (loading && !count);
            return (
              <Signal
                key={href}
                href={href}
                dot={unknown ? "off" : count ? section.tone : "ok"}
                value={section.failed ? "—" : unknown ? "…" : count}
                label={count === 1 ? signal[0] : signal[1]}
              />
            );
          })}
        </div>

        <Btn variant="ghost" className="shrink-0" onClick={onOpenSearch} aria-label="Buscar tela" title="Buscar tela (Ctrl K)"><Search className="size-4" /></Btn>
        <NotificationsBell />
        <DropdownMenu>
          <DropdownMenuTrigger aria-label="Abrir menu do perfil" className="flex size-9 shrink-0 cursor-pointer items-center justify-center rounded-full border border-border bg-card text-sm font-bold uppercase hover:bg-muted">
            {email[0] ?? <User className="size-4" />}
          </DropdownMenuTrigger>
          <DropdownMenuContent align="end" className="w-60">
            <DropdownMenuLabel className="truncate font-normal text-muted-foreground">{email}</DropdownMenuLabel>
            <DropdownMenuSeparator />
            <DropdownMenuItem className="cursor-pointer gap-2" onSelect={() => router.push("/gestao/configuracoes")}>
              <Settings className="size-4" /> Configurações
            </DropdownMenuItem>
            <DropdownMenuItem className="cursor-pointer gap-2" onSelect={() => router.push("/gestao/senha")}>
              <KeyRound className="size-4" /> Alterar senha
            </DropdownMenuItem>
            <DropdownMenuItem className="cursor-pointer gap-2" onSelect={() => void logout()}>
              <LogOut className="size-4" /> Sair
            </DropdownMenuItem>
          </DropdownMenuContent>
        </DropdownMenu>
      </div>

      {play && (
        <div className="flex items-center gap-2 border-t border-border px-4 py-1.5 text-sm">
          <Zap aria-hidden className="size-4 shrink-0 fill-amber-400 text-amber-400" />
          <p className="min-w-0 flex-1 truncate">
            <span className="hidden text-muted-foreground sm:inline">Próxima jogada: </span>
            <span className="font-semibold">{play.verb}: {play.title}</span>
            <span className="text-muted-foreground"> · {play.detail}</span>
          </p>
          {plays.length > 1 && (
            <div className="flex shrink-0 items-center text-xs text-muted-foreground">
              <button type="button" onClick={() => step(-1)} aria-label="Jogada anterior" className="cursor-pointer rounded-md p-1 hover:bg-muted"><ChevronLeft className="size-4" /></button>
              <span className="tabular-nums">{current + 1}/{plays.length}</span>
              <button type="button" onClick={() => step(1)} aria-label="Próxima pendência" className="cursor-pointer rounded-md p-1 hover:bg-muted"><ChevronRight className="size-4" /></button>
            </div>
          )}
          <Link href={play.href} className="flex shrink-0 items-center gap-1 rounded-lg bg-primary px-3 py-1 text-xs font-semibold text-primary-foreground hover:opacity-90">
            Resolver <ArrowRight className="size-3.5" />
          </Link>
        </div>
      )}
    </header>
  );
}
