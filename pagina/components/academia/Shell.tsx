"use client";

// Menu e porta de entrada do painel: só o dono ou administrador de uma academia passa.
import { LayoutDashboard, Loader2, LogOut, Settings, Store, UsersRound, Wallet } from "lucide-react";
import { useQueryClient } from "@tanstack/react-query";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { useEffect, useSyncExternalStore, type ReactNode } from "react";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { api } from "@/lib/academia/api";
import { cn } from "@/lib/utils";
import { useFit } from "./kit";

const BASE = "/painel-academia";
const MENU = [
  { href: BASE, label: "Visão geral", icon: LayoutDashboard },
  { href: `${BASE}/alunos`, label: "Alunos", icon: UsersRound },
  { href: `${BASE}/financeiro`, label: "Financeiro", icon: Wallet },
  { href: `${BASE}/loja`, label: "Loja", icon: Store },
  { href: `${BASE}/conta`, label: "Plano", icon: Settings },
];

type Me = { _id: string; role: string; adminModules: string[] | null; ctId?: string; ctName?: string } | null;

/** O backend devolve um usuário "de reserva" para contas sem academia: esse não entra. */
function isOwner(me: Me | undefined) {
  return !!me && me._id !== "fallback-user-id" && !!me.ctId && !me.adminModules?.length &&
    ["admin", "fitflow_admin", "owner", "dono"].includes(me.role);
}

export function Shell({ children }: { children: ReactNode }) {
  const router = useRouter();
  const pathname = usePathname();
  const client = useQueryClient();
  // `undefined` no servidor e na hidratação: a sessão só existe no navegador.
  const raw = useSyncExternalStore(api.subscribeSession, api.rawSession, () => undefined);
  const session = raw ? api.getSession() : null;
  // O e-mail na chave evita reaproveitar a permissão da conta anterior depois de trocar de login.
  const me = useFit<Me>("auth:me", { account: session?.email }, !!session);

  useEffect(() => {
    if (raw === null) router.replace(`${BASE}/login`);
    else if (session?.needsPasswordChange) router.replace(`${BASE}/senha`);
  }, [raw, session?.needsPasswordChange, router]);

  // Limpa o cache para a próxima conta não ver dados desta.
  const leave = () => {
    client.clear();
    return api.logout();
  };

  if (!session || me.isLoading) {
    return <div className="flex min-h-dvh items-center justify-center"><Loader2 className="size-7 animate-spin text-muted-foreground" /></div>;
  }

  if (me.error || !isOwner(me.data)) {
    return (
      <div className="flex min-h-dvh items-center justify-center p-4">
        <Card className="max-w-sm space-y-3 text-center">
          <h1 className="text-lg font-bold">Este painel é do dono da academia</h1>
          <p className="text-sm text-muted-foreground">
            {me.error?.message ?? "Alunos e professores usam o app da academia."}
          </p>
          <Btn onClick={leave} className="w-full">Entrar com outra conta</Btn>
        </Card>
      </div>
    );
  }

  return (
    <div className="min-h-dvh md:grid md:grid-cols-[230px_1fr]">
      <aside className="border-b border-border bg-card md:sticky md:top-0 md:flex md:h-dvh md:flex-col md:border-b-0 md:border-r">
        <div className="px-4 py-4">
          <p className="truncate font-bold">{me.data?.ctName}</p>
          <p className="text-xs font-semibold text-primary">FightGrowth</p>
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
