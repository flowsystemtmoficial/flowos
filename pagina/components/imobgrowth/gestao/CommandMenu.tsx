"use client";

// Central de Comando (Ctrl/Cmd+K): telas, pendências, clientes e a Imob IA num só lugar.
import { Bot, Star, Zap, type LucideIcon } from "lucide-react";
import { usePathname, useRouter } from "next/navigation";
import { useEffect, useRef, useState, type ReactNode } from "react";
import { Command, CommandEmpty, CommandGroup, CommandInput, CommandItem, CommandList } from "@/components/ui/command";
import { Dialog, DialogContent, DialogTitle } from "@/components/ui/dialog";
import { PAYMENT, PAYMENT_COLOR, paymentOf, useTenants } from "@/lib/imob-gestao/tenants";
import { cn } from "@/lib/utils";
import { CommandPanel, saveRecent } from "./CommandPanel";
import { AI_NAME } from "./CopilotChat";
import { ASK_AI_EVENT } from "./CopilotFab";
import { hasPath, SCREENS, ZONES, type Screen, type Zone } from "./menu";
import { usePendencias, type Badge } from "./usePendencias";

const plain = (text: string) => text.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();

const ASK = "ask-ai";

/** Todas as palavras digitadas nas palavras-chave do item, sem ligar para acento. */
const matches = (value: string, search: string, keywords?: string[]) => {
  // A pergunta à IA aceita qualquer texto, mas fica sempre por último.
  if (value === ASK) return 0.1;
  const text = plain((keywords ?? []).join(" "));
  return plain(search).split(/\s+/).every((word) => text.includes(word)) ? 1 : 0;
};

/** A tela mais específica que casa com a rota. */
const screenOf = (path: string) => SCREENS.filter((s) => hasPath(s, path)).sort((a, b) => b.href.length - a.href.length)[0];

type Filter = Zone | "all";
const FILTERS: Filter[] = ["all", ...(Object.keys(ZONES) as Zone[])];

type Props = { open: boolean; onOpenChange: (open: boolean) => void; favorites: string[] };

export function CommandMenu({ open, onOpenChange, favorites }: Props) {
  const pathname = usePathname();
  // Ao fechar para perguntar à IA, o foco não volta para quem abriu a busca.
  const asked = useRef(false);
  const current = screenOf(pathname)?.href;

  useEffect(() => {
    if (current) saveRecent(current);
  }, [current]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key?.toLowerCase() === "k") {
        e.preventDefault();
        onOpenChange(!open);
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [open, onOpenChange]);

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent
        aria-describedby={undefined}
        className="flex h-[min(600px,85dvh)] w-[calc(100%-1.5rem)] max-w-3xl flex-col gap-0 overflow-hidden rounded-2xl border-0 p-0 shadow-2xl shadow-primary/20 sm:rounded-2xl [&>button]:hidden"
        onCloseAutoFocus={(e) => {
          if (asked.current) e.preventDefault();
          asked.current = false;
        }}
      >
        <DialogTitle className="sr-only">Central de Comando</DialogTitle>
        <Palette
          favorites={favorites}
          current={current}
          onClose={() => onOpenChange(false)}
          onAsk={(text) => {
            asked.current = true;
            onOpenChange(false);
            window.dispatchEvent(new CustomEvent(ASK_AI_EVENT, { detail: text }));
          }}
        />
      </DialogContent>
    </Dialog>
  );
}

type PaletteProps = { favorites: string[]; current?: string; onClose: () => void; onAsk: (text: string) => void };

/** Só existe com o modal aberto: busca e filtro começam zerados a cada abertura. */
function Palette({ favorites, current, onClose, onAsk }: PaletteProps) {
  const router = useRouter();
  const input = useRef<HTMLInputElement>(null);
  const [search, setSearch] = useState("");
  const [filter, setFilter] = useState<Filter>("all");
  const [value, setValue] = useState("");
  const tenants = useTenants();
  const { badges, plays } = usePendencias();

  const go = (href: string) => {
    onClose();
    router.push(href);
  };
  const inFilter = (zone?: Zone) => filter === "all" || zone === filter;

  const play = plays.find((p) => inFilter(screenOf(p.section)?.zone));
  const screens = SCREENS.filter((s) => inFilter(s.zone));
  const pinned = screens.filter((s) => favorites.includes(s.href));
  const groups = new Map<string, Screen[]>();
  for (const s of screens) {
    if (favorites.includes(s.href)) continue;
    const group = s.group ?? "Geral";
    groups.set(group, [...(groups.get(group) ?? []), s]);
  }
  const query = search.trim();
  const clients = query.length >= 2 && inFilter("operar") ? (tenants.data ?? []) : [];

  // A cor do topo acompanha a zona do item selecionado.
  const selected = value === "play" && play ? screenOf(play.section) : SCREENS.find((s) => s.href === value);
  const accent = selected?.zone ? ZONES[selected.zone].active : "from-primary/20";

  const screenItem = (s: Screen, favorite = false) => (
    <Item key={s.href} value={s.href} keywords={[s.group ?? "", s.label]} zone={s.zone} icon={s.icon} onSelect={() => go(s.href)}>
      <span className="min-w-0 flex-1 truncate">
        {s.group && <span className="text-muted-foreground">{s.group} › </span>}
        {s.label}
      </span>
      {favorite && <Star className="fill-amber-400 text-amber-400" />}
      <Count badge={badges[s.href]} />
    </Item>
  );

  const pick = (next: Filter) => {
    setFilter(next);
    input.current?.focus();
  };

  return (
    <Command filter={matches} value={value} onValueChange={setValue} className={cn("min-h-0 flex-1 rounded-none bg-gradient-to-b to-transparent to-40% [&_[cmdk-input-wrapper]]:border-border", accent)}>
      <div className="relative">
        <CommandInput
          ref={input}
          value={search}
          onValueChange={setSearch}
          placeholder="Para onde vamos?"
          className="h-14 pr-12 text-base"
          onKeyDown={(e) => {
            if (e.key !== "Tab") return;
            e.preventDefault();
            const step = e.shiftKey ? -1 : 1;
            setFilter(FILTERS[(FILTERS.indexOf(filter) + step + FILTERS.length) % FILTERS.length]);
          }}
        />
        <button type="button" onClick={onClose} onKeyDown={(e) => e.key === "Enter" && e.stopPropagation()} aria-label="Fechar" className="absolute right-3 top-1/2 -translate-y-1/2 cursor-pointer rounded border border-border bg-muted px-1.5 py-0.5 text-[10px] text-muted-foreground hover:text-foreground">
          ESC
        </button>
      </div>

      <div className="flex gap-1.5 overflow-x-auto border-b border-border px-3 py-2" onKeyDown={(e) => e.key === "Enter" && e.stopPropagation()}>
        {FILTERS.map((f) => {
          const active = f === filter;
          return (
            <button
              key={f}
              type="button"
              aria-pressed={active}
              onClick={() => pick(f)}
              className={cn(
                "flex shrink-0 cursor-pointer items-center gap-1.5 rounded-full border px-3 py-1 text-xs transition-colors",
                active ? "border-primary bg-primary/15 font-semibold" : "border-border text-muted-foreground hover:text-foreground",
              )}
            >
              {f !== "all" && <span aria-hidden className={cn("size-1.5 rounded-full", ZONES[f].bar)} />}
              {f === "all" ? "Tudo" : ZONES[f].label}
            </button>
          );
        })}
      </div>

      <div className="flex min-h-0 flex-1">
        <CommandList className="max-h-none min-w-0 flex-1 p-1 [scrollbar-width:none] [&::-webkit-scrollbar]:hidden">
          <CommandEmpty>Nenhuma tela encontrada.</CommandEmpty>

          {play && (
            <CommandGroup heading="Próxima jogada">
              <Item value="play" keywords={[play.verb, play.title, play.detail]} zone={screenOf(play.section)?.zone} icon={Zap} iconClass="fill-amber-400 text-amber-400" onSelect={() => go(play.href)}>
                <span className="min-w-0 flex-1">
                  <span className="block truncate font-semibold">{play.verb}: {play.title}</span>
                  <span className="block truncate text-xs text-muted-foreground">{play.detail}</span>
                </span>
              </Item>
            </CommandGroup>
          )}

          {pinned.length > 0 && <CommandGroup heading="Favoritos">{pinned.map((s) => screenItem(s, true))}</CommandGroup>}
          {[...groups].map(([group, list]) => <CommandGroup key={group} heading={group}>{list.map((s) => screenItem(s))}</CommandGroup>)}

          {clients.length > 0 && (
            <CommandGroup heading="Clientes">
              {clients.map((t) => (
                <Item key={t.id} value={`client:${t.id}`} keywords={[t.name, t.slug, t.city ?? ""]} zone="operar" icon={SCREENS.find((s) => s.href === "/gestao/clientes")!.icon} onSelect={() => go(`/gestao/clientes/${t.id}`)}>
                  <span className="min-w-0 flex-1 truncate">
                    {t.name}
                    {t.city && <span className="text-muted-foreground"> · {t.city}</span>}
                  </span>
                  <span className="shrink-0 text-xs font-semibold" style={{ color: PAYMENT_COLOR[paymentOf(t)] }}>{PAYMENT[paymentOf(t)] ?? paymentOf(t)}</span>
                </Item>
              ))}
            </CommandGroup>
          )}

          {query && (
            <CommandGroup heading="Ações">
              <Item value={ASK} icon={Bot} onSelect={() => onAsk(query)}>
                <span className="min-w-0 flex-1 truncate">Perguntar à {AI_NAME}: “{query}”</span>
              </Item>
            </CommandGroup>
          )}
        </CommandList>

        <CommandPanel current={current} onGo={go} />
      </div>

      <div className="flex items-center gap-4 border-t border-border px-4 py-2 text-[11px] text-muted-foreground">
        <Hint keys="↑↓">navegar</Hint>
        <Hint keys="Enter">abrir</Hint>
        <Hint keys="Tab">trocar zona</Hint>
      </div>
    </Command>
  );
}

type ItemProps = {
  value: string;
  keywords?: string[];
  zone?: Zone;
  icon: LucideIcon;
  iconClass?: string;
  onSelect: () => void;
  children: ReactNode;
};

/** Linha da lista: ícone na cor da zona e barra luminosa quando selecionada. */
function Item({ value, keywords, zone, icon: Icon, iconClass, onSelect, children }: ItemProps) {
  return (
    <CommandItem value={value} keywords={keywords} onSelect={onSelect} className="group cursor-pointer gap-2.5 rounded-lg py-1.5 pl-3">
      <span aria-hidden className={cn("absolute inset-y-1.5 left-0 w-[3px] rounded-full opacity-0 shadow-[0_0_10px] group-data-[selected=true]:opacity-100", zone ? ZONES[zone].bar : "bg-primary shadow-primary/70")} />
      <span className="flex size-8 shrink-0 items-center justify-center rounded-lg border border-border bg-background">
        <Icon className={iconClass ?? (zone ? ZONES[zone].text : "text-primary")} />
      </span>
      {children}
      <kbd aria-hidden className="shrink-0 font-sans text-xs text-muted-foreground opacity-0 group-data-[selected=true]:opacity-100">↵</kbd>
    </CommandItem>
  );
}

/** Mesmo contador do menu lateral. */
function Count({ badge }: { badge?: Badge }) {
  if (!badge) return null;
  return (
    <span className={cn("flex h-4 min-w-4 shrink-0 items-center justify-center rounded-full px-1 text-[10px] font-bold tabular-nums", badge.tone === "red" ? "bg-red-500 text-white" : "bg-amber-400 text-black")}>
      {badge.count > 99 ? "99+" : badge.count}
    </span>
  );
}

function Hint({ keys, children }: { keys: string; children: ReactNode }) {
  return (
    <span className="flex items-center gap-1.5">
      <kbd className="rounded border border-border bg-muted px-1.5 font-sans">{keys}</kbd>
      {children}
    </span>
  );
}
