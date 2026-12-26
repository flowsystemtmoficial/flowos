"use client";

import { useState, useSyncExternalStore } from "react";
import Script from "next/script";
import { usePathname } from "next/navigation";

type Props = { slug: string; gaId?: string | null; pixelId?: string | null; base: string };

const listeners = new Set<() => void>();
const subscribe = (cb: () => void) => {
  listeners.add(cb);
  return () => listeners.delete(cb);
};

/** Google Analytics e Pixel da Meta do corretor, carregados só depois do aceite (LGPD). */
export function ImobTracking({ slug, gaId, pixelId, base }: Props) {
  // Formato conferido de novo aqui porque o valor entra num script.
  const ga = gaId && /^G-[A-Z0-9]{4,20}$/.test(gaId) ? gaId : null;
  const pixel = pixelId && /^\d{5,20}$/.test(pixelId) ? pixelId : null;
  const key = `imob_cookies_${slug}`;
  const saved = useSyncExternalStore(
    subscribe,
    () => {
      try {
        return localStorage.getItem(key) ?? "";
      } catch {
        return "";
      }
    },
    () => "no", // no servidor não há banner nem script
  );
  const [session, setSession] = useState("");
  const choice = session || saved;
  // Página do cliente e contrato têm link secreto: ele não pode ir para o Google nem para a Meta.
  const path = usePathname() ?? "";
  const secret = path.includes("/selecao/") || path.includes("/contrato/");

  if (secret || (!ga && !pixel)) return null;

  function decide(value: "yes" | "no") {
    try {
      localStorage.setItem(key, value);
    } catch {
      // navegação privada: vale só para esta página
    }
    setSession(value);
    listeners.forEach((cb) => cb());
  }

  if (choice === "yes") {
    return (
      <>
        {ga && (
          <>
            <Script src={`https://www.googletagmanager.com/gtag/js?id=${ga}`} strategy="afterInteractive" />
            <Script id="imob-ga" strategy="afterInteractive">
              {`window.dataLayer=window.dataLayer||[];window.gtag=function(){dataLayer.push(arguments)};gtag('js',new Date());gtag('config','${ga}');`}
            </Script>
          </>
        )}
        {pixel && (
          <Script id="imob-pixel" strategy="afterInteractive">
            {`!function(f,b,e,v,n,t,s){if(f.fbq)return;n=f.fbq=function(){n.callMethod?n.callMethod.apply(n,arguments):n.queue.push(arguments)};if(!f._fbq)f._fbq=n;n.push=n;n.loaded=!0;n.version='2.0';n.queue=[];t=b.createElement(e);t.async=!0;t.src=v;s=b.getElementsByTagName(e)[0];s.parentNode.insertBefore(t,s)}(window,document,'script','https://connect.facebook.net/en_US/fbevents.js');fbq('init','${pixel}');fbq('track','PageView');`}
          </Script>
        )}
      </>
    );
  }

  if (choice === "no") return null;

  return (
    <div className="fixed inset-x-3 bottom-20 z-40 mx-auto max-w-xl rounded-2xl border border-white/15 bg-[#0b1020] p-4 text-sm text-slate-200 shadow-2xl lg:bottom-4">
      <p>
        Usamos cookies de medição e anúncios para melhorar o atendimento.{" "}
        <a href={`${base}/privacidade`} className="underline">
          Saiba mais
        </a>
        .
      </p>
      <div className="mt-3 flex justify-end gap-2">
        <button type="button" onClick={() => decide("no")} className="rounded-full border border-white/20 px-4 py-2 font-semibold">
          Recusar
        </button>
        <button type="button" onClick={() => decide("yes")} className="rounded-full bg-white px-4 py-2 font-bold text-slate-900">
          Aceitar
        </button>
      </div>
    </div>
  );
}
