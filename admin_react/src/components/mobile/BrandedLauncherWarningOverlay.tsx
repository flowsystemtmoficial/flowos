import { useEffect, useRef, useState } from "react";
import {
  FIGHTFLOW_SPLASH_BACKGROUND,
  SPLASH_LOGO_FALLBACK_SRC,
  SPLASH_LOGO_SRC,
} from "@/lib/brand";

const COUNTDOWN_SECONDS = 5;

type BrandedLauncherWarningOverlayProps = {
  logoUrl?: string | null;
  onComplete: () => void;
};

export function BrandedLauncherWarningOverlay({
  logoUrl,
  onComplete,
}: BrandedLauncherWarningOverlayProps) {
  const [secondsLeft, setSecondsLeft] = useState(COUNTDOWN_SECONDS);
  const completedRef = useRef(false);

  useEffect(() => {
    if (secondsLeft <= 0) {
      if (!completedRef.current) {
        completedRef.current = true;
        onComplete();
      }
      return;
    }

    const timer = window.setTimeout(() => {
      setSecondsLeft((current) => current - 1);
    }, 1000);

    return () => {
      window.clearTimeout(timer);
    };
  }, [secondsLeft, onComplete]);

  const displayLogo =
    logoUrl && (logoUrl.startsWith("http://") || logoUrl.startsWith("https://"))
      ? logoUrl
      : SPLASH_LOGO_SRC;

  return (
    <div
      className="fixed inset-0 z-[10000] flex items-center justify-center px-6"
      style={{ backgroundColor: FIGHTFLOW_SPLASH_BACKGROUND }}
      role="alertdialog"
      aria-modal="true"
      aria-labelledby="launcher-warning-title"
      aria-describedby="launcher-warning-description"
    >
      <div className="flex max-w-sm flex-col items-center text-center">
        <img
          src={displayLogo}
          alt=""
          className="mb-6 h-20 w-20 rounded-2xl object-contain"
          onError={(event) => {
            const img = event.currentTarget;
            if (img.src.endsWith(SPLASH_LOGO_FALLBACK_SRC)) return;
            img.src = SPLASH_LOGO_FALLBACK_SRC;
          }}
        />

        <h1 id="launcher-warning-title" className="text-xl font-bold text-white">
          Atualizando ícone da academia
        </h1>

        <p id="launcher-warning-description" className="mt-3 text-sm leading-relaxed text-white/70">
          Vamos personalizar o ícone do app na gaveta com a logo da sua academia. Em alguns
          aparelhos o aplicativo pode fechar sozinho — isso é normal. Abra o FitFlow novamente
          quando a contagem terminar.
        </p>

        <div
          className="mt-8 flex h-20 w-20 items-center justify-center rounded-full border-2 border-[#FF5500]/40 bg-[#FF5500]/10"
          aria-live="polite"
          aria-atomic="true"
        >
          <span className="text-4xl font-bold tabular-nums text-[#FF5500]">
            {secondsLeft > 0 ? secondsLeft : 0}
          </span>
        </div>
      </div>
    </div>
  );
}
