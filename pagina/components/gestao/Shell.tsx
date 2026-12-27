"use client";

import { usePathname, useRouter } from "next/navigation";
import { useEffect, useState, useSyncExternalStore, type ReactNode } from "react";
import { getSession, rawSession, subscribeSession } from "@/lib/imob-app/api";
import { IMOB_API_URL } from "@/lib/imobgrowth";
import { CommandMenu } from "./CommandMenu";
import { CopilotFab } from "./CopilotFab";
import { Header } from "./Header";
import { isHidden } from "./menu";
import { Sidebar, useFavorites } from "./Sidebar";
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
  // Endereço digitado de uma tela que este produto não tem.
  const pathname = usePathname();
  const blocked = isHidden(pathname);
  useEffect(() => {
    if (blocked) router.replace("/gestao/visao-geral");
  }, [blocked, router]);
  if (!raw || needsPassword || blocked) return null;
  return <Frame>{children}</Frame>;
}

function Frame({ children }: { children: ReactNode }) {
  const [menu, setMenu] = useState(false);
  const [search, setSearch] = useState(false);
  const [favorites, toggleFavorite] = useFavorites();
  // Recolhido vale só no computador. O Frame só existe no navegador, depois da sessão.
  const [collapsed, setCollapsed] = useState(() => window.localStorage.getItem(MENU_KEY) === "collapsed");
  const toggle = () => {
    window.localStorage.setItem(MENU_KEY, collapsed ? "open" : "collapsed");
    setCollapsed(!collapsed);
  };
  // Logo salvo em Posicionamento › Marca.
  const logo = String(useVisualIdentity().data?.logoUrl ?? "").trim();
  const openSearch = () => {
    setMenu(false);
    setSearch(true);
  };

  return (
    <div className="flex min-h-screen w-full">
      {menu && <div className="fixed inset-0 z-30 bg-black/50 lg:hidden" onClick={() => setMenu(false)} />}
      <Sidebar
        open={menu}
        collapsed={collapsed}
        onToggle={toggle}
        onSearch={openSearch}
        onNavigate={() => setMenu(false)}
        favorites={favorites}
        onToggleFavorite={toggleFavorite}
        logo={logo ? new URL(logo, IMOB_API_URL).toString() : ""}
      />

      <div className="flex min-w-0 flex-1 flex-col">
        <Header onOpenMenu={() => setMenu(true)} onOpenSearch={openSearch} />
        <main className="min-w-0 flex-1 pb-20">{children}</main>
      </div>
      <CopilotFab />
      <CommandMenu open={search} onOpenChange={setSearch} favorites={favorites} />
    </div>
  );
}
