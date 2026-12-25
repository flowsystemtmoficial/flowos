"use client";

import { ChevronRight, ChevronsLeft, ChevronsRight, KeyRound, LogOut, Menu, Settings, TrendingUp, User } from "lucide-react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { useEffect, useState, useSyncExternalStore, type ReactNode } from "react";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { getSession, logout, rawSession, subscribeSession } from "@/lib/imob-app/api";
import { IMOB_API_URL } from "@/lib/imobgrowth";
import { cn } from "@/lib/utils";
import { Btn } from "../app/ui";
import { CopilotFab } from "./CopilotFab";
import { MENU, type MenuItem } from "./menu";
import { NotificationsBell } from "./NotificationsBell";
import { useVisualIdentity } from "./VisualIdentity";

const MENU_KEY = "imob_gestao_menu";

/** Só entra com sessão válida; `undefined` enquanto o navegador ainda não respondeu. */
export function Shell({ children }: { children: ReactNode }) {
  const router = useRouter();
  const raw = useSyncExternalStore<string | null | undefined>(subscribeSession, rawSession, () => undefined);
  const needsPassword = raw ? getSession()?.needsPasswordChange : false;
  useEffect(() => {
    if (raw === null) router.replace("/gestao/login");
    else if (needsPassword) router.replace("/gestao/senha");
  }, [raw, needsPassword, router]);
  if (!raw || needsPassword) return null;
  return <Frame>{children}</Frame>;
}

function Frame({ children }: { children: ReactNode }) {
  const router = useRouter();
  const [menu, setMenu] = useState(false);
  // Recolhido vale só no computador (classes lg:). O Frame só existe no navegador, depois da sessão.
  const [collapsed, setCollapsed] = useState(() => window.localStorage.getItem(MENU_KEY) === "collapsed");
  const toggle = () => {
    window.localStorage.setItem(MENU_KEY, collapsed ? "open" : "collapsed");
    setCollapsed(!collapsed);
  };
  const email = getSession()?.email ?? "";
  // Logo salvo em Posicionamento › Marca.
  const logo = String(useVisualIdentity().data?.logoUrl ?? "").trim();
  const footer = "flex w-full cursor-pointer items-center gap-2.5 rounded-lg px-2 py-2 text-sm text-muted-foreground hover:bg-muted";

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
        <div className={cn("flex items-center gap-2.5 border-b border-border px-4 py-3", collapsed && "lg:justify-center lg:px-0")}>
          {logo ? (
            // eslint-disable-next-line @next/next/no-img-element
            <img src={new URL(logo, IMOB_API_URL).toString()} alt="" className="size-6 shrink-0 object-contain" />
          ) : (
            <TrendingUp className="size-6 shrink-0 text-primary" />
          )}
          <span className={cn("truncate text-sm font-bold uppercase tracking-wider", collapsed && "lg:hidden")}>ImobGrowth</span>
        </div>
        <nav className="flex-1 space-y-1 overflow-y-auto px-3 py-3">
          {MENU.map((i) => <Node key={i.label} item={i} collapsed={collapsed} onExpand={toggle} onNavigate={() => setMenu(false)} />)}
        </nav>
        <div className="space-y-1 border-t border-border p-3">
          <button type="button" onClick={toggle} aria-expanded={!collapsed} title={collapsed ? "Expandir" : "Recolher"} className={cn(footer, "hidden lg:flex", collapsed && "lg:justify-center")}>
            {collapsed ? <ChevronsRight className="size-4" /> : <><ChevronsLeft className="size-4" /> Recolher</>}
          </button>
        </div>
      </aside>

      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-20 flex items-center gap-2 border-b border-border bg-background/90 px-4 py-2 backdrop-blur">
          <Btn variant="ghost" className="lg:hidden" onClick={() => setMenu(true)} aria-label="Abrir menu"><Menu className="size-4" /></Btn>
          <span className="text-sm text-muted-foreground">ImobGrowth</span>
          <NotificationsBell />
          <DropdownMenu>
            <DropdownMenuTrigger aria-label="Abrir menu do perfil" className="flexsize-9 cursor-pointer items-center justify-center rounded-full border border-border bg-card text-sm font-bold uppercase hover:bg-muted">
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
        </header>
        <main className="min-w-0 flex-1 pb-20">{children}</main>
      </div>
      <CopilotFab />
    </div>
  );
}

const hasPath = (item: MenuItem, path: string): boolean =>
  (!!item.href && (item.exact ? path === item.href : path.startsWith(item.href))) || !!item.children?.some((c) => hasPath(c, path));

type NodeProps = { item: MenuItem; collapsed: boolean; onExpand: () => void; onNavigate: () => void };

function Node({ item, collapsed, onExpand, onNavigate }: NodeProps) {
  const pathname = usePathname();
  const [open, setOpen] = useState(() => hasPath(item, pathname));
  const row = cn("flex w-full cursor-pointer items-center gap-2.5 rounded-lg px-2 py-1.5 text-left text-sm hover:bg-muted", collapsed && "lg:justify-center lg:py-2.5");
  const label = <span className={cn("flex-1", collapsed && "lg:hidden")}>{item.label}</span>;

  if (!item.children) {
    return (
      <Link
        href={item.href!}
        onClick={onNavigate}
        title={collapsed ? item.label : undefined}
        aria-label={item.label}
        className={cn(row, hasPath(item, pathname) && "bg-primary/15 font-semibold")}
      >
        <item.icon className="size-4 shrink-0" />
        {label}
      </Link>
    );
  }
  return (
    <div>
      <button
        type="button"
        aria-expanded={open}
        title={collapsed ? item.label : undefined}
        onClick={() => {
          if (collapsed) onExpand();
          setOpen(collapsed || !open);
        }}
        className={row}
      >
        <item.icon className="size-4 shrink-0" />
        {label}
        <ChevronRight className={cn("size-4 transition-transform", open && "rotate-90", collapsed && "lg:hidden")} />
      </button>
      {open && (
        <div className={cn("ml-3 space-y-1 border-l border-border pl-2", collapsed && "lg:hidden")}>
          {item.children.map((c) => <Node key={c.label} item={c} collapsed={false} onExpand={onExpand} onNavigate={onNavigate} />)}
        </div>
      )}
    </div>
  );
}
