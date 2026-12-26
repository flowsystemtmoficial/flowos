"use client";

import {
  CalendarDays, ChartPie, FileText, Globe, Home, House, LayoutDashboard, LifeBuoy, LogOut, Menu, MessageCircle,
  Copy, ExternalLink, Network, Plus, Search, Send, Settings, Shuffle, User, Users, UsersRound, Wallet, Contact,
} from "lucide-react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { useContext, useEffect, useState, useSyncExternalStore, type ReactNode } from "react";
import { toast } from "sonner";
import { CommandDialog, CommandEmpty, CommandGroup, CommandInput, CommandItem, CommandList } from "@/components/ui/command";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { getSession, logout, rawSession, subscribeSession } from "@/lib/imob-app/api";
import { sendHeartbeat } from "@/lib/imob-app/heartbeat";
import { sendHeartbeat } from "@/lib/imob-app/heartbeat";
import { Acting, useLeads, useMyScreens, useProperties, useTenant } from "@/lib/imob-app/queries";
import { isClick, leadLabel, siteUrl, type Tenant } from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { CopilotPopup } from "./Copilot";
import { NotificationsPopover } from "./NotificationsPopover";
import { useBrand } from "./Providers";
import { Btn, QueryState, copy } from "./ui";

type Item = { label: string; href: string; icon: typeof Home; manager?: boolean;
  /** Chave em screen_access; sem ela a tela não pode ser desligada. */
  screen?: string };

export const NAV: { group: string; items: Item[] }[] = [
  { group: "Geral", items: [
    { label: "Início", href: "/painel/inicio", icon: House },
    { label: "Indicadores", href: "/painel/indicadores", icon: LayoutDashboard, manager: true, screen: "indicadores" },
    { label: "Estatísticas", href: "/painel/estatisticas", icon: ChartPie, manager: true, screen: "estatisticas" },
  ] },
  { group: "Atendimentos", items: [
    { label: "Atendimentos", href: "/painel/atendimentos", icon: Contact, screen: "atendimentos" },
    { label: "Agenda", href: "/painel/agenda", icon: CalendarDays, screen: "agenda" },
    { label: "Clientes", href: "/painel/clientes", icon: Users, screen: "clientes" },
    { label: "Transferir leads", href: "/painel/transferir", icon: Shuffle, manager: true, screen: "transferir" },
    { label: "Importar planilha", href: "/painel/importar", icon: FileText, manager: true, screen: "importar" },
  ] },
  { group: "Imóveis", items: [
    { label: "Imóveis", href: "/painel/imoveis", icon: Home, screen: "imoveis" },
    { label: "Comunidade", href: "/painel/comunidade", icon: Network, screen: "comunidade" },
  ] },
  { group: "Mais", items: [
    { label: "Meu site", href: "/painel/site", icon: Globe, screen: "site" },
    { label: "WhatsApp", href: "/painel/whatsapp", icon: MessageCircle, screen: "whatsapp" },
    { label: "Equipe", href: "/painel/equipe", icon: UsersRound, manager: true, screen: "equipe" },
  ] },
];

/** Ficam no popup de perfil do header, fora do menu lateral. */
const ACCOUNT: Item[] = [
  { label: "Meu perfil", href: "/painel/perfil", icon: User },
  { label: "Meu plano", href: "/painel/plano", icon: Wallet, manager: true, screen: "plano" },
  { label: "Configurações", href: "/painel/configuracoes", icon: Settings, screen: "configuracoes" },
];

/** Só ícone, no header. */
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
  // No domínio do site o endereço é /app/...; o menu compara com /painel/...
  const pathname = usePathname().replace(/^\/app(?=\/|$)/, "/painel");
  const tenant = useTenant();
  const [menu, setMenu] = useState(false);
  // Recolhido vale só no computador (classes lg:). O Frame só existe no navegador, depois da sessão.
  const [collapsed, setCollapsed] = useState(() => window.localStorage.getItem(MENU_KEY) === "collapsed");
  const toggleCollapsed = () => {
    window.localStorage.setItem(MENU_KEY, collapsed ? "open" : "collapsed");
    setCollapsed(!collapsed);
  };
  const [palette, setPalette] = useState(false);

  const screens = useMyScreens();
  const allowed = (i: Item) => screens.allowed(i.screen);
  const canLeads = screens.allowed("atendimentos");
  const canProperties = screens.allowed("imoveis");
  const current = [...NAV.flatMap((g) => g.items), ...ACCOUNT, SUPPORT, ...EXTRA].find(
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

  const tenantSlug = wrongTenant ? undefined : tenant.data?.slug;
  useEffect(() => {
    if (tenantSlug) void sendHeartbeat(tenantSlug);
  }, [tenantSlug, pathname]);

  // Admin gerenciando um cliente não conta como uso dele.
  const acting = useContext(Acting).slug;
  const usingSlug = tenant.data?.slug;
  useEffect(() => {
    if (!acting && !wrongTenant && usingSlug) void sendHeartbeat(usingSlug);
  }, [acting, wrongTenant, usingSlug]);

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

  if (!tenant.data || screens.isLoading || wrongTenant) {
    return (
      <div className="p-10">
        <QueryState q={tenant} />
        {tenant.error && <Btn className="mx-auto mt-4 flex" onClick={() => void logout()}>Sair</Btn>}
      </div>
    );
  }
  const manager = tenant.data.isManager;
  const account = ACCOUNT.filter((i) => (manager || !i.manager) && allowed(i));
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
        <header className="sticky top-0 z-20 flex items-center gap-3 border-b border-border bg-background/90 px-4 py-2 backdrop-blur">
          <Btn variant="ghost" className="lg:hidden" onClick={() => setMenu(true)} aria-label="Abrir menu"><Menu className="size-4" /></Btn>
          <button type="button" onClick={() => setPalette(true)} aria-label="Buscar ou criar"
            className="flex h-10 max-w-md flex-1 cursor-pointer items-center gap-2 rounded-full border border-border bg-card px-4 text-sm text-muted-foreground transition hover:border-primary">
            <Search className="size-4 shrink-0" />
            <span className="hidden flex-1 truncate text-left sm:inline">
              {canProperties ? "Buscar imóvel, tela ou ação…" : "Buscar ou criar…"}
            </span>
            <kbd className="ml-auto hidden rounded border border-border px-1.5 text-[11px] md:inline">Ctrl K</kbd>
          </button>
          <div className="ml-auto flex items-center gap-2">
            {screens.allowed("site") && (
              <div className="hidden h-10 items-center rounded-full border border-border bg-card md:flex">
                <a href={siteUrl(tenant.data)} target="_blank" rel="noreferrer" className="flex h-full items-center gap-2 rounded-l-full pl-4 pr-3 text-sm font-semibold hover:text-primary">
                  <span className="size-2 rounded-full bg-emerald-500" /> Ver site
                </a>
                <button type="button" aria-label="Copiar link do site" title="Copiar link do site" onClick={() => void copy(siteUrl(tenant.data!), toast.success)}
                  className="flex h-full cursor-pointer items-center rounded-r-full border-l border-border px-3 text-muted-foreground hover:text-primary">
                  <Copy className="size-4" />
                </button>
              </div>
            )}
            {(canProperties || canLeads) && <CreateButton canLeads={canLeads} canProperties={canProperties} />}
            {(screens.allowed("notificacoes") || allowed(SUPPORT)) && (
              <div className="flex h-10 items-center gap-1 rounded-full border border-border bg-card px-1">
                {screens.allowed("notificacoes") && <NotificationsPopover className={headerIcon} />}
                {allowed(SUPPORT) && (
                  <Link href={SUPPORT.href} title={SUPPORT.label} aria-label={SUPPORT.label} className={cn(headerIcon, pathname.startsWith(SUPPORT.href) && headerIconOn)}>
                    <SUPPORT.icon className="size-4" />
                  </Link>
                )}
              </div>
            )}
            <ProfileMenu items={account} tenant={tenant.data} showSite={screens.allowed("site")} />
          </div>
        </header>
        <main className="min-w-0 flex-1 pb-20">{blocked ? null : children}</main>
      </div>

      <Palette
        open={palette}
        onOpenChange={setPalette}
        screens={[...nav.flatMap((g) => g.items), ...[SUPPORT].filter(allowed), ...account]}
        canLeads={canLeads}
        canProperties={canProperties}
      />
      <CopilotPopup manager={manager} />
    </div>
  );
}

const headerIcon = "relative flex size-8 items-center justify-center rounded-full hover:bg-muted";
const headerIconOn = "bg-primary/15 text-primary";

/** Criar pelo header: um botão só; com as duas telas liberadas, abre a escolha. */
function CreateButton({ canLeads, canProperties }: { canLeads: boolean; canProperties: boolean }) {
  const router = useRouter();
  const options = [
    ...(canProperties ? [{ label: "Novo imóvel", href: "/painel/imoveis/novo", icon: Home, key: "I" }] : []),
    ...(canLeads ? [{ label: "Novo atendimento", href: "/painel/atendimentos?novo=1", icon: Contact, key: "N" }] : []),
  ];
  const style = "flex h-10 shrink-0 cursor-pointer items-center gap-2 rounded-full bg-primary px-4 text-sm font-semibold text-primary-foreground hover:opacity-90";
  if (options.length === 1) {
    const [only] = options;
    return (
      <Link href={only.href} aria-label={only.label} className={style}>
        <Plus className="size-4" /><span className="hidden sm:inline">{only.label}</span>
      </Link>
    );
  }
  return (
    <DropdownMenu>
      <DropdownMenuTrigger aria-label="Criar" className={style}>
        <Plus className="size-4" /><span className="hidden sm:inline">Novo</span>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" sideOffset={8} className="w-56">
        {options.map((o) => (
          <DropdownMenuItem key={o.href} className="cursor-pointer gap-2" onSelect={() => router.push(o.href)}>
            <o.icon className="size-4" /> <span className="flex-1">{o.label}</span>
            <kbd className="rounded border border-border px-1.5 text-[11px] text-muted-foreground">{o.key}</kbd>
          </DropdownMenuItem>
        ))}
      </DropdownMenuContent>
    </DropdownMenu>
  );
}

/** O que cada item da conta resolve, mostrado abaixo do nome. */
const ACCOUNT_HINTS: Record<string, string> = {
  "/painel/perfil": "Marca, contato e CRECI",
  "/painel/plano": "Assinatura e pagamentos",
  "/painel/configuracoes": "Aparência e preferências",
};

function ProfileMenu({ items, tenant, showSite }: { items: Item[]; tenant: Tenant; showSite: boolean }) {
  const router = useRouter();
  const email = getSession()?.email ?? "";
  const name = tenant.ownerName || tenant.name;
  const creci = [tenant.creci, tenant.creciState].filter(Boolean).join("/");
  const site = siteUrl(tenant);
  const initial = (name || email).charAt(0);
  const avatar = (size: string) => (
    <span className={cn("flex shrink-0 items-center justify-center overflow-hidden rounded-full bg-primary font-bold uppercase text-primary-foreground", size)}>
      {tenant.logoUrl ? (
        // eslint-disable-next-line @next/next/no-img-element
        <img src={tenant.logoUrl} alt="" className="size-full object-cover" />
      ) : initial}
    </span>
  );
  const siteAction = "flex flex-1 cursor-pointer flex-col items-center gap-1 rounded-lg border border-border py-2 text-xs font-semibold focus:bg-muted";
  return (
    <DropdownMenu>
      <DropdownMenuTrigger aria-label="Abrir menu do perfil" className="flex size-9 shrink-0 cursor-pointer items-center justify-center rounded-full border border-border bg-card text-sm hover:opacity-90">
        {avatar("size-full")}
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" sideOffset={8} className="w-72 rounded-2xl border-border bg-card p-2">
        <DropdownMenuLabel className="flex items-center gap-3 rounded-xl bg-gradient-to-br from-primary/20 to-transparent p-3 font-normal">
          {avatar("size-11 text-base")}
          <div className="min-w-0">
            <p className="truncate text-sm font-bold text-foreground">{name}</p>
            <p className="truncate text-xs text-muted-foreground">{email}</p>
            <p className="truncate text-xs font-semibold text-primary">
              {[tenant.isManager ? "Gestor" : "Corretor", creci && `CRECI ${creci}`].filter(Boolean).join(" · ")}
            </p>
          </div>
        </DropdownMenuLabel>
        {showSite && (
          <div className="flex gap-2 py-2">
            <DropdownMenuItem className={siteAction} onSelect={() => window.open(site, "_blank", "noopener")}>
              <ExternalLink className="size-4" /> Ver site
            </DropdownMenuItem>
            <DropdownMenuItem className={siteAction} onSelect={() => void copy(site, toast.success)}>
              <Copy className="size-4" /> Copiar link
            </DropdownMenuItem>
            <DropdownMenuItem className={siteAction}
              onSelect={() => window.open(`https://wa.me/?text=${encodeURIComponent(`Veja nossos imóveis: ${site}`)}`, "_blank", "noopener")}>
              <Send className="size-4" /> Divulgar
            </DropdownMenuItem>
          </div>
        )}
        <DropdownMenuSeparator />
        {items.map((i) => (
          <DropdownMenuItem key={i.href} className="cursor-pointer gap-3 rounded-lg py-2" onSelect={() => router.push(i.href)}>
            <i.icon className="size-4" />
            <span className="flex flex-col">
              <span className="text-sm font-semibold">{i.label}</span>
              <span className="text-xs text-muted-foreground">{ACCOUNT_HINTS[i.href]}</span>
            </span>
          </DropdownMenuItem>
        ))}
        <DropdownMenuSeparator />
        <DropdownMenuItem className="cursor-pointer gap-3 rounded-lg py-2 text-red-500 focus:bg-red-500/10 focus:text-red-500" onSelect={() => void logout()}>
          <LogOut className="size-4 text-red-500" /> Sair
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
