"use client";

// Menu e porta de entrada do painel: só o administrador de um restaurante passa.
import { BarChart3, LayoutDashboard, Loader2, LogOut, Package, Settings, Store, UsersRound, UtensilsCrossed, Wallet } from "lucide-react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { useEffect, useSyncExternalStore, type ReactNode } from "react";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { api } from "@/lib/restaurante/api";
import { sendHeartbeat } from "@/lib/restaurante/heartbeat";
import { cn } from "@/lib/utils";
import { useGrill } from "./kit";

const BASE = "/app";
const MENU = [
  { href: BASE, label: "Visão geral", icon: LayoutDashboard },
  { href: `${BASE}/cardapio`, label: "Cardápio", icon: UtensilsCrossed },
  { href: `${BASE}/equipe`, label: "Equipe", icon: UsersRound },
  { href: `${BASE}/financeiro`, label: "Financeiro", icon: Wallet },
  { href: `${BASE}/relatorios`, label: "Relatórios", icon: BarChart3 },
  { href: `${BASE}/estoque`, label: "Estoque", icon: Package },
  { href: `${BASE}/loja`, label: "Loja", icon: Store },
  { href: `${BASE}/conta`, label: "Plano e suporte", icon: Settings },
];

type Context = { user?: { role?: string | null }; organization?: { name?: string } | null };

export function Shell({ children }: { children: ReactNode }) {
  const router = useRouter();
  const pathname = usePathname();
  // `undefined` no servidor e na hidratação: a sessão só existe no navegador.
  const raw = useSyncExternalStore(api.subscribeSession, api.rawSession, () => undefined);
  const session = raw ? api.getSession() : null;
  const context = useGrill<Context>("grill:getUserContext", {}, !!session);

  useEffect(() => {
    if (raw === null) router.replace(`${BASE}/login`);
    else if (session?.needsPasswordChange) router.replace(`${BASE}/senha`);
  }, [raw, session?.needsPasswordChange, router]);

  const owner = context.data?.user?.role === "grill_admin" ? context.data.organization?.name : undefined;
  useEffect(() => {
    // Roda a cada navegação; sendHeartbeat limita a frequência dos envios.
    if (owner) void sendHeartbeat(owner);
  }, [owner, pathname]);

  const leave = () => api.logout();

  if (!session || context.isLoading) {
    return <div className="flex min-h-dvh items-center justify-center"><Loader2 className="size-7 animate-spin text-muted-foreground" /></div>;
  }

  const role = context.data?.user?.role;
  const store = context.data?.organization;
  if (context.error || role !== "grill_admin" || !store) {
    return (
      <div className="flex min-h-dvh items-center justify-center p-4">
        <Card className="max-w-sm space-y-3 text-center">
          <h1 className="text-lg font-bold">Este painel é do dono do restaurante</h1>
          <p className="text-sm text-muted-foreground">
            {context.error?.message ?? "Garçons usam o app ChefGrowth. O caixa usa o PDV no computador."}
          </p>
          <a href="/garcom#/login" className="block text-sm font-semibold text-primary">Abrir app do garçom</a>
          <Btn onClick={leave} className="w-full">Entrar com outra conta</Btn>
        </Card>
      </div>
    );
  }

  return (
    <div className="min-h-dvh md:grid md:grid-cols-[230px_1fr]">
      <aside className="border-b border-border bg-card md:sticky md:top-0 md:flex md:h-dvh md:flex-col md:border-b-0 md:border-r">
        <div className="px-4 py-4">
          <p className="truncate font-bold">{store.name}</p>
          <p className="text-xs font-semibold text-primary">ChefGrowth</p>
        </div>
        <nav className="flex gap-1 overflow-x-auto px-2 pb-2 md:flex-1 md:flex-col md:overflow-y-auto">
          {MENU.map(({ href, label, icon: Icon }) => (
            <Link key={href} href={href}
              className={cn("flex shrink-0 items-center gap-2.5 whitespace-nowrap rounded-lg px-3 py-2 text-sm font-medium",
                pathname === href ? "bg-primary text-primary-foreground" : "text-muted-foreground hover:bg-muted hover:text-foreground")}>
              <Icon className="size-4" />{label}
            </Link>
          ))}
        </nav>
        <button type="button" onClick={leave}
          className="hidden cursor-pointer items-center gap-2 px-5 py-4 text-sm text-muted-foreground hover:text-foreground md:flex">
          <LogOut className="size-4" />Sair
        </button>
      </aside>
      <div className="min-w-0">
        {children}
        <button type="button" onClick={leave} className="mx-auto mb-6 block cursor-pointer text-sm text-muted-foreground md:hidden">Sair</button>
      </div>
    </div>
  );
}
