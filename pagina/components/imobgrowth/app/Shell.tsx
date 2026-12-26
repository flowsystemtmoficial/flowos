"use client";

import { useQuery } from "@tanstack/react-query";
import {
  Bell, CalendarDays, ChartPie, FileText, Globe, Home, House, LayoutDashboard, LifeBuoy, LogOut, Menu, MessageCircle,
  Network, Plus, Search, Settings, Shuffle, User, Users, UsersRound, Wallet, Contact,
} from "lucide-react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { useEffect, useState, useSyncExternalStore, type ReactNode } from "react";
import { toast } from "sonner";
import { CommandDialog, CommandEmpty, CommandGroup, CommandInput, CommandItem, CommandList } from "@/components/ui/command";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { getSession, logout, rawSession, rest, subscribeSession } from "@/lib/imob-app/api";
import { useLeads, useProperties, useStages, useTasks, useTenant } from "@/lib/imob-app/queries";
import { isClick, leadLabel } from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { CopilotPopup } from "./Copilot";
import { useBrand } from "./Providers";
import { Btn, QueryState } from "./ui";

type Item = { label: string; href: string; icon: typeof Home; manager?: boolean;
  /** Chave em screen_access; sem ela a tela não pode ser desligada. */
  screen?: string };

export const NAV: { group: string; items: Item[] }[] = [
  { group: "Geral", items: [
    { label: "Início", href: "/painel/inicio", icon: House },
    { label: "Indicadores", href: "/painel/indicadores", icon: LayoutDashboard, manager: true, screen: "indicadores" },
    { label: "Estatísticas", href: "/painel/estatisticas", icon: ChartPie, manager: true },
  ] },
  { group: "Atendimentos", items: [
    { label: "Atendimentos", href: "/painel/atendimentos", icon: Contact, screen: "atendimentos" },
    { label: "Agenda", href: "/painel/agenda", icon: CalendarDays, screen: "agenda" },
    { label: "Clientes", href: "/painel/clientes", icon: Users, screen: "clientes" },
    { label: "Transferir leads", href: "/painel/transferir", icon: Shuffle, manager: true, screen: "transferir" },
    { label: "Importar planilha", href: "/painel/importar", icon: FileText, manager: true },
  ] },
  { group: "Imóveis", items: [
    { label: "Imóveis", href: "/painel/imoveis", icon: Home, screen: "imoveis" },
    { label: "Comunidade", href: "/painel/comunidade", icon: Network, screen: "comunidade" },
  ] },
  { group: "Mais", items: [
    { label: "Meu site", href: "/painel/site", icon: Globe, screen: "site" },
    { label: "WhatsApp", href: "/painel/whatsapp", icon: MessageCircle, screen: "whatsapp" },
    { label: "Equipe", href: "/painel/equipe", icon: UsersRound, manager: true, screen: "equipe" },
    { label: "Meu plano", href: "/painel/plano", icon: Wallet, manager: true, screen: "plano" },
  ] },
];

/** Ficam no popup de perfil do header, fora do menu lateral. */
const ACCOUNT: Item[] = [
  { label: "Meu perfil", href: "/painel/perfil", icon: User },
  { label: "Configurações", href: "/painel/configuracoes", icon: Settings, screen: "configuracoes" },
];

/** Só ícone, no header. */
const NOTIFICATIONS: Item = { label: "Notificações", href: "/painel/notificacoes", icon: Bell, screen: "notificacoes" };
const SUPPORT: Item = { label: "Suporte", href: "/painel/suporte", icon: LifeBuoy, screen: "suporte" };

/** Telas sem item no menu. */
const EXTRA: Item[] = [{ label: "Blog e medição", href: "/painel/conteudo", icon: FileText, screen: "blog" }];

const MENU_KEY = "imob_menu";

const typing = (el: EventTarget | null) =>
  el instanceof HTMLElement && (el.isContentEditable || ["INPUT", "TEXTAREA", "SELECT"].includes(el.tagName));

/** Só entra com sessão válida; `undefined` enquanto o navegador ainda não respondeu. */
export function Shell({ children }: { children: ReactNode }) {
  const router = useRouter();
  const raw = useSyncExternalStore<string | null | undefined>(subscribeSession, rawSession, () => undefined);
  const needsPassword = raw ? getSession()?.needsPasswordChange : false;
  useEffect(() => {
    if (raw === null) router.replace("/painel/login");
    else if (needsPassword) router.replace("/painel/senha");
  }, [raw, needsPassword, router]);
  if (!raw || needsPassword) return null;
  return <Frame>{children}</Frame>;
}

function Frame({ children }: { children: ReactNode }) {
  const brand = useBrand();
  const router = useRouter();
  const pathname = usePathname();
  const tenant = useTenant();
  const [menu, setMenu] = useState(false);
  // Recolhido vale só no computador (classes lg:). O Frame só existe no navegador, depois da sessão.
  const [collapsed, setCollapsed] = useState(() => window.localStorage.getItem(MENU_KEY) === "collapsed");
  const toggleCollapsed = () => {
    window.localStorage.setItem(MENU_KEY, collapsed ? "open" : "collapsed");
    setCollapsed(!collapsed);
  };
  const [palette, setPalette] = useState(false);

  // Telas desligadas para quem está logado. Se a consulta falhar, mostra tudo (como no app).
  const screens = useQuery({
    queryKey: ["my-screens", getSession()?.email],
    queryFn: () => rest<{ hidden: string[] }>("GET", "/api/screens/me"),
    retry: false,
  });
  const hidden = new Set(screens.data?.hidden);
  const allowed = (i: { screen?: string }) => !i.screen || !hidden.has(i.screen);
  const canLeads = allowed({ screen: "atendimentos" });
  const canProperties = allowed({ screen: "imoveis" });
  const current = [...NAV.flatMap((g) => g.items), ...ACCOUNT, NOTIFICATIONS, SUPPORT, ...EXTRA].find(
    (i) => pathname === i.href || pathname.startsWith(`${i.href}/`),
  );
  const blocked = !!current && !allowed(current);
  useEffect(() => {
    if (blocked) router.replace("/painel/inicio");
  }, [blocked, router]);

  const wrongTenant = !!brand.slug && !!tenant.data && tenant.data.slug !== brand.slug;
  useEffect(() => {
    if (wrongTenant) {
      toast.error(`Sua conta não pertence a ${brand.appName}.`);
      void logout();
    }
  }, [wrongTenant, brand.appName]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "k") {
        e.preventDefault();
        setPalette((v) => !v);
        return;
      }
      if (e.ctrlKey || e.metaKey || e.altKey || typing(e.target) || document.querySelector("[role=dialog]")) return;
      if (e.key === "n" && canLeads) router.push("/painel/atendimentos?novo=1");
      if (e.key === "i" && canProperties) router.push("/painel/imoveis/novo");
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [router, canLeads, canProperties]);

  const leads = useLeads();
  const tasks = useTasks();
  const { entry } = useStages();
  const [now] = useState(() => Date.now());
  const pending =
    (leads.data?.filter((l) => !isClick(l) && l.status === entry).length ?? 0) +
    (tasks.data?.filter((t) => t.dueAt < now).length ?? 0);

  if (!tenant.data || screens.isLoading || wrongTenant) {
    return (
      <div className="p-10">
        <QueryState q={tenant} />
        {tenant.error && <Btn className="mx-auto mt-4 flex" onClick={() => void logout()}>Sair</Btn>}
      </div>
    );
  }
  const manager = tenant.data.isManager;
  const nav = NAV.map((g) => ({ ...g, items: g.items.filter((i) => (manager || !i.manager) && allowed(i)) }))
    .filter((g) => g.items.length);

  return (
    <div className="flex min-h-screen w-full">
      {menu && <div className="fixed inset-0 z-30 bg-black/50 lg:hidden" onClick={() => setMenu(false)} />}
      <aside
        className={cn(
          "fixed inset-y-0 left-0 z-40 flex w-60 shrink-0 flex-col border-r border-border bg-card transition-[transform,width] lg:sticky lg:top-0 lg:h-screen lg:translate-x-0",
          !menu && "-translate-x-full",
          collapsed && "lg:w-16",
        )}
      >
        <button
          type="button"
          onClick={toggleCollapsed}
          aria-label={collapsed ? "Abrir menu lateral" : "Recolher menu lateral"}
          aria-expanded={!collapsed}
          className={cn("mx-3 mt-3 hidden size-9 cursor-pointer items-center justify-center rounded-lg text-muted-foreground hover:bg-muted lg:flex", collapsed ? "self-center" : "self-start")}
        >
          <Menu className="size-4" />
        </button>
        <nav className="flex-1 space-y-4 overflow-y-auto px-3 py-4 [scrollbar-width:none] lg:pt-2 [&::-webkit-scrollbar]:hidden">
          {nav.map((g) => (
            <div key={g.group} className={cn(collapsed && "lg:border-t lg:border-border lg:pt-3")}>
              <p className={cn("px-2 pb-1 text-[11px] font-semibold uppercase tracking-wider text-muted-foreground", collapsed && "lg:hidden")}>{g.group}</p>
              {g.items.map((i) => (
                <Link
                  key={i.href}
                  href={i.href}
                  onClick={() => setMenu(false)}
                  title={collapsed ? i.label : undefined}
                  aria-label={i.label}
                  className={cn(
                    "flex items-center gap-2.5 rounded-lg px-2 py-1.5 text-sm hover:bg-muted",
                    pathname.startsWith(i.href) && "bg-primary font-semibold text-primary-foreground hover:bg-primary",
                    collapsed && "lg:justify-center lg:py-2.5",
                  )}
                >
                  <i.icon className="size-4 shrink-0" />
                  <span className={cn("flex-1", collapsed && "lg:hidden")}>{i.label}</span>
                </Link>
              ))}
            </div>
          ))}
        </nav>
      </aside>

      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-20 flex items-center gap-2 border-b border-border bg-background/90 px-4 py-2 backdrop-blur">
          <Btn variant="ghost" className="lg:hidden" onClick={() => setMenu(true)} aria-label="Abrir menu"><Menu className="size-4" /></Btn>
          <button type="button" onClick={() => setPalette(true)} className="flex max-w-md flex-1 cursor-pointer items-center gap-2 rounded-lg border border-border px-3 py-2 text-sm text-muted-foreground">
            <Search className="size-4" />
            <span className="flex-1 text-left">Buscar ou criar…</span>
            <kbd className="rounded border border-border px-1.5 text-[11px]">Ctrl K</kbd>
          </button>
          <div className="ml-auto flex gap-2">
            {canLeads && (
              <Btn onClick={() => router.push("/painel/atendimentos?novo=1")}><Plus className="size-4" /><span className="hidden sm:inline">Atendimento</span></Btn>
            )}
            {allowed(NOTIFICATIONS) && (
              <Link
                href={NOTIFICATIONS.href}
                title={NOTIFICATIONS.label}
                aria-label={pending > 0 ? `${NOTIFICATIONS.label} (${pending})` : NOTIFICATIONS.label}
                className="relative flex size-9 shrink-0 items-center justify-center rounded-full border border-border bg-card hover:bg-muted"
              >
                <NOTIFICATIONS.icon className="size-4" />
                {pending > 0 && (
                  <span className="absolute -right-1 -top-1 rounded-full bg-red-500 px-1 text-[10px] font-bold leading-4 text-white">{pending > 99 ? "99+" : pending}</span>
                )}
              </Link>
            )}
            {allowed(SUPPORT) && (
              <Link href={SUPPORT.href} title={SUPPORT.label} aria-label={SUPPORT.label} className="flex size-9 shrink-0 items-center justify-center rounded-full border border-border bg-card hover:bg-muted">
                <SUPPORT.icon className="size-4" />
              </Link>
            )}
            <ProfileMenu items={ACCOUNT.filter(allowed)} />
          </div>
        </header>
        <main className="min-w-0 flex-1 pb-20">{blocked ? null : children}</main>
      </div>

      <Palette
        open={palette}
        onOpenChange={setPalette}
        screens={[...nav.flatMap((g) => g.items), ...[NOTIFICATIONS, SUPPORT, ...ACCOUNT].filter(allowed)]}
        canLeads={canLeads}
        canProperties={canProperties}
      />
      <CopilotPopup manager={manager} />
    </div>
  );
}

function ProfileMenu({ items }: { items: Item[] }) {
  const router = useRouter();
  const email = getSession()?.email ?? "";
  return (
    <DropdownMenu>
      <DropdownMenuTrigger aria-label="Abrir menu do perfil" className="flex size-9 shrink-0 cursor-pointer items-center justify-center rounded-full border border-border bg-card text-sm font-bold uppercase hover:bg-muted">
        {email[0] ?? <User className="size-4" />}
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" className="w-60">
        <DropdownMenuLabel className="truncate font-normal text-muted-foreground">{email}</DropdownMenuLabel>
        <DropdownMenuSeparator />
        {items.map((i) => (
          <DropdownMenuItem key={i.href} className="cursor-pointer gap-2" onSelect={() => router.push(i.href)}>
            <i.icon className="size-4" /> {i.label}
          </DropdownMenuItem>
        ))}
        <DropdownMenuSeparator />
        <DropdownMenuItem className="cursor-pointer gap-2" onSelect={() => void logout()}>
          <LogOut className="size-4" /> Sair
        </DropdownMenuItem>
      </DropdownMenuContent>
    </DropdownMenu>
  );
}

type PaletteProps = { open: boolean; onOpenChange: (v: boolean) => void; screens: Item[]; canLeads: boolean; canProperties: boolean };

function Palette({ open, onOpenChange, screens, canLeads, canProperties }: PaletteProps) {
  const router = useRouter();
  const leads = useLeads();
  const properties = useProperties();
  const go = (href: string) => {
    onOpenChange(false);
    router.push(href);
  };
  return (
    <CommandDialog open={open} onOpenChange={onOpenChange}>
      <CommandInput placeholder="Imóvel, cliente, tela ou ação…" />
      <CommandList className="max-h-[60vh]">
        <CommandEmpty>Nada encontrado.</CommandEmpty>
        {(canLeads || canProperties) && (
          <CommandGroup heading="Criar">
            {canLeads && <CommandItem onSelect={() => go("/painel/atendimentos?novo=1")}><Plus /> Novo atendimento (N)</CommandItem>}
            {canProperties && <CommandItem onSelect={() => go("/painel/imoveis/novo")}><Plus /> Novo imóvel (I)</CommandItem>}
          </CommandGroup>
        )}
        <CommandGroup heading="Telas">
          {screens.map((i) => (
            <CommandItem key={i.href} onSelect={() => go(i.href)}><i.icon /> {i.label}</CommandItem>
          ))}
        </CommandGroup>
        {canProperties && (
          <CommandGroup heading="Imóveis">
            {properties.data?.map((p) => (
              <CommandItem key={p._id} value={`${p.title} ${p.neighborhood ?? ""} ${p.city ?? ""} ${p._id}`} onSelect={() => go(`/painel/imoveis/${p._id}`)}>
                <Home /> <span className="truncate">{p.title}</span>
              </CommandItem>
            ))}
          </CommandGroup>
        )}
        {canLeads && (
          <CommandGroup heading="Clientes">
            {leads.data?.filter((l) => !isClick(l)).map((l) => (
              <CommandItem key={l._id} value={`${leadLabel(l)} ${l.phone ?? ""} ${l.email ?? ""} ${l._id}`} onSelect={() => go(`/painel/atendimentos?lead=${l._id}`)}>
                <User /> <span className="truncate">{leadLabel(l)}</span>
                <span className="ml-auto text-xs text-muted-foreground">{l.propertyTitle}</span>
              </CommandItem>
            ))}
          </CommandGroup>
        )}
      </CommandList>
    </CommandDialog>
  );
}
