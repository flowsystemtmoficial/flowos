"use client";

import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { useCallback, useEffect, useState, useSyncExternalStore, type CSSProperties } from "react";
import { ArrowLeft, Globe, Home, LayoutDashboard, type LucideIcon } from "lucide-react";
import { PRODUCTS, productFromHost } from "@/lib/gestao/product";
import styles from "./NotFoundScene.module.css";

/** Sem `href`, a rota é "voltar". */
type Route = { title: string; detail: string; icon: LucideIcon; href?: string };

const BACK: Route = { title: "Recuar", detail: "Voltar para a página anterior", icon: ArrowLeft };
const HOME: Route = { title: "Voltar à base", detail: "Ir para o início", icon: Home, href: "/" };

/** Posição de cada rota no radar, em %. */
const BLIPS = [
  { left: "66%", top: "30%" },
  { left: "28%", top: "58%" },
  { left: "60%", top: "74%" },
];

/**
 * Cor, nome e saídas conforme o domínio e o caminho. Sem host (servidor) ou em domínio
 * de cliente a tela fica neutra, sem marca nossa.
 */
function scenario(host: string, path: string): { accent: string; brand?: string; routes: Route[] } {
  const inPanel = path === "/gestao" || path.startsWith("/gestao/");
  const isProductHost = host.startsWith("chefgrowth") || host.startsWith("imobgrowth");
  const product = host && (inPanel || isProductHost) ? PRODUCTS[productFromHost(host)] : undefined;

  if (product && inPanel) {
    return {
      accent: product.primary,
      brand: product.name,
      routes: [
        { title: "Central de comando", detail: "Voltar ao painel de gestão", icon: LayoutDashboard, href: "/gestao" },
        { title: "Mercado", detail: "Estudar o terreno", icon: Globe, href: "/gestao/mercado" },
        BACK,
      ],
    };
  }

  const ours = host === "localhost" || host === "fgaos.com.br" || host === "www.fgaos.com.br";
  return { accent: product?.primary ?? (ours ? "#6366F1" : "#38BDF8"), brand: product?.name, routes: [HOME, BACK] };
}

const noSubscribe = () => () => {};

export function NotFoundScene() {
  const host = useSyncExternalStore(noSubscribe, () => window.location.hostname.toLowerCase(), () => "");
  const pathname = usePathname();
  // O caminho só entra depois de montar: o HTML pré-renderizado não conhece o endereço pedido.
  const path = host ? pathname : "";
  const router = useRouter();
  const [active, setActive] = useState(0);
  const { accent, brand, routes } = scenario(host, path);

  const goBack = useCallback(() => {
    if (window.history.length > 1) router.back();
    else router.push("/");
  }, [router]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.ctrlKey || e.metaKey || e.altKey || e.repeat) return;
      const route = scenario(host, path).routes[Number(e.key) - 1];
      if (!route) return;
      if (route.href) router.push(route.href);
      else goBack();
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [host, path, router, goBack]);

  return (
    <main
      className={`${styles.scene} flex min-h-dvh flex-1 flex-col items-center justify-center px-5 py-10 text-center text-white`}
      style={{ "--accent": accent } as CSSProperties}
    >
      <div className={styles.stars} aria-hidden />
      <div className={styles.floor} aria-hidden />

      {brand && <p className="mb-2 text-xs font-semibold uppercase tracking-[0.4em] text-white/50">{brand}</p>}

      <h1 aria-label="Erro 404" className={`${styles.digits} ${styles.rise} font-display flex items-center gap-[0.06em]`}>
        <span aria-hidden className={styles.digit}>4</span>
        <span aria-hidden className={styles.radar}>
          <span className={styles.sweep} />
          {routes.map((route, i) => (
            <span key={route.title} className={`${styles.blip} ${i === active ? styles.blipActive : ""}`} style={BLIPS[i]} />
          ))}
        </span>
        <span aria-hidden className={styles.digit}>4</span>
      </h1>

      <div className="mt-4 flex min-h-5 max-w-full flex-wrap items-center justify-center gap-x-5 gap-y-1 font-mono text-xs uppercase tracking-widest text-white/50">
        {path && (
          <>
            <span className="flex max-w-full min-w-0 gap-2">
              Alvo:
              <span className={`${styles.typed} normal-case text-white`} style={{ "--chars": path.length } as CSSProperties}>
                {path}
              </span>
            </span>
            <span>
              Status: <span style={{ color: accent }}>sinal perdido</span>
            </span>
          </>
        )}
      </div>

      <h2 className={`${styles.rise} font-display mt-5 text-3xl tracking-wide sm:text-5xl`}>Território não mapeado</h2>
      <p className={`${styles.rise} mt-3 max-w-md text-balance text-white/60`}>
        Este endereço não está no mapa. Reposicione e siga o plano.
      </p>

      <nav aria-label="Rotas táticas" className={`${styles.rise} mt-8 flex w-full max-w-3xl flex-col gap-3 sm:flex-row sm:justify-center`}>
        {routes.map((route, i) => {
          const Icon = route.icon;
          const props = {
            className: `${styles.card} ${i === 0 ? styles.primary : ""} flex flex-1 cursor-pointer items-center gap-3 rounded-xl p-4 text-left sm:max-w-64`,
            onMouseEnter: () => setActive(i),
            onFocus: () => setActive(i),
          };
          const content = (
            <>
              <Icon className="size-5 shrink-0" style={{ color: accent }} aria-hidden />
              <span className="min-w-0 flex-1">
                <span className="block font-semibold">{route.title}</span>
                <span className="block text-xs text-white/50">{route.detail}</span>
              </span>
              <kbd className="hidden rounded border border-white/20 px-1.5 py-0.5 font-mono text-[10px] text-white/50 sm:block">{i + 1}</kbd>
            </>
          );
          return route.href ? (
            <Link key={route.title} href={route.href} {...props}>
              {content}
            </Link>
          ) : (
            <button key={route.title} type="button" onClick={goBack} {...props}>
              {content}
            </button>
          );
        })}
      </nav>
    </main>
  );
}
