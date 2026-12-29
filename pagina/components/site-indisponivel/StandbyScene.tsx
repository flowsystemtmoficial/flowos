"use client";

import { useEffect, useState, useSyncExternalStore } from "react";
import { ArrowLeft, Check, ChevronDown, Copy, LockKeyhole, RotateCw } from "lucide-react";
import styles from "./StandbyScene.module.css";

/** Header que o proxy.ts coloca enquanto o site está desativado. */
const STANDBY_HEADER = "x-site-indisponivel";
const CHECK_EVERY_MS = 30_000;

const noSubscribe = () => () => {};

export function StandbyScene() {
  // O proxy faz rewrite: só o navegador conhece o endereço que foi pedido.
  const path = useSyncExternalStore(noSubscribe, () => window.location.pathname, () => "");
  const canGoBack = useSyncExternalStore(noSubscribe, () => window.history.length > 1, () => false);
  const [ownerOpen, setOwnerOpen] = useState(false);
  const [copy, setCopy] = useState<"idle" | "done" | "failed">("idle");

  // Recarrega sozinha quando o site volta.
  useEffect(() => {
    // Aberta direto em /site-indisponivel não há site para esperar (recarregaria em laço).
    if (window.location.pathname === "/site-indisponivel") return;
    const check = async () => {
      if (document.visibilityState !== "visible") return;
      try {
        const res = await fetch(window.location.href, { method: "HEAD", cache: "no-store" });
        if (res.ok && !res.headers.has(STANDBY_HEADER)) window.location.reload();
      } catch {
        // Sem rede: tenta de novo no próximo ciclo.
      }
    };
    const timer = window.setInterval(check, CHECK_EVERY_MS);
    document.addEventListener("visibilitychange", check);
    return () => {
      window.clearInterval(timer);
      document.removeEventListener("visibilitychange", check);
    };
  }, []);

  const copyAddress = async () => {
    try {
      await navigator.clipboard.writeText(window.location.href);
      setCopy("done");
    } catch {
      setCopy("failed");
    }
  };

  return (
    <main className={`${styles.scene} flex min-h-dvh flex-1 flex-col items-center px-5 py-8 text-center text-white`}>
      <div className={styles.grid} aria-hidden />

      <div className="my-auto flex w-full max-w-xl flex-col items-center">
        <div className={styles.vault} aria-hidden>
          <span className={styles.wave} />
          <span className={`${styles.wave} ${styles.waveLate}`} />
          <span className={`${styles.ring} ${styles.ringOuter}`} />
          <span className={`${styles.ring} ${styles.ringMiddle}`} />
          <span className={`${styles.ring} ${styles.ringInner}`} />
          <span className={styles.core}>
            <LockKeyhole className="size-[34%]" strokeWidth={1.5} />
          </span>
        </div>

        <h1 className={`${styles.rise} ${styles.title} font-display mt-8 text-4xl uppercase tracking-wide sm:text-6xl`}>
          Este site está em stand-by
        </h1>
        <p className={`${styles.rise} mt-4 max-w-md text-balance text-white/60`}>
          Está temporariamente fora do ar. O endereço está reservado e o acesso pode voltar a qualquer momento.
        </p>

        <dl
          className={`${styles.rise} ${styles.panel} mt-6 flex max-w-full flex-wrap items-center justify-center gap-x-5 gap-y-1 rounded-full px-5 py-2.5 font-mono text-[11px] uppercase tracking-widest text-white/50`}
        >
          {path && (
            <div className="flex min-w-0 max-w-full gap-2">
              <dt>Endereço:</dt>
              <dd className="truncate normal-case text-white">{path}</dd>
            </div>
          )}
          <div className="flex items-center gap-2">
            <dt>Status:</dt>
            <dd className="flex items-center gap-2 text-amber-300">
              <span className={styles.dot} aria-hidden />
              em stand-by
            </dd>
          </div>
        </dl>

        <div className={`${styles.rise} mt-7 flex w-full flex-col justify-center gap-3 sm:flex-row`}>
          <button
            type="button"
            onClick={() => window.location.reload()}
            className={`${styles.primary} inline-flex cursor-pointer items-center justify-center gap-2 rounded-xl px-6 py-3 text-sm font-bold`}
          >
            <RotateCw className="size-4" aria-hidden />
            Tentar novamente
          </button>
          {canGoBack && (
            <button
              type="button"
              onClick={() => window.history.back()}
              className={`${styles.panel} ${styles.ghost} inline-flex cursor-pointer items-center justify-center gap-2 rounded-xl px-6 py-3 text-sm font-semibold`}
            >
              <ArrowLeft className="size-4" aria-hidden />
              Voltar
            </button>
          )}
        </div>
        <p className="mt-3 text-xs text-white/35">Esta tela verifica o retorno do site sozinha.</p>

        <button
          type="button"
          onClick={() => setOwnerOpen((open) => !open)}
          aria-expanded={ownerOpen}
          aria-controls="responsavel"
          className="mt-8 inline-flex cursor-pointer items-center gap-1.5 text-sm text-white/60 underline-offset-4 hover:text-white hover:underline"
        >
          Sou o responsável por este site
          <ChevronDown className={`size-4 transition-transform ${ownerOpen ? "rotate-180" : ""}`} aria-hidden />
        </button>

        <div id="responsavel" hidden={!ownerOpen} className={`${styles.panel} mt-4 w-full rounded-2xl p-5 text-left`}>
          <ol className="list-inside list-decimal space-y-2 text-sm text-white/70 marker:font-mono marker:text-amber-300">
            <li>Fale com o suporte que entregou o seu site.</li>
            <li>Envie o endereço abaixo para agilizar a reativação.</li>
          </ol>
          <button
            type="button"
            onClick={copyAddress}
            className={`${styles.ghost} ${styles.panel} mt-4 inline-flex w-full cursor-pointer items-center justify-center gap-2 rounded-xl px-4 py-2.5 text-sm font-semibold`}
          >
            {copy === "done" ? <Check className="size-4 text-amber-300" aria-hidden /> : <Copy className="size-4" aria-hidden />}
            <span aria-live="polite">
              {copy === "done" ? "Endereço copiado" : copy === "failed" ? "Copie pela barra do navegador" : "Copiar endereço do site"}
            </span>
          </button>
        </div>
      </div>

      <footer className="mt-10 text-[11px] uppercase tracking-[0.35em] text-white/30">
        Infraestrutura{" "}
        <a href="https://fgaos.com.br" target="_blank" rel="noopener" className="font-semibold text-white/60 hover:text-amber-300">
          FGA OS
        </a>
      </footer>
    </main>
  );
}
