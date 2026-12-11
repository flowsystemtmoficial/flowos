import { useEffect, useState } from "react";
import { Download, X } from "lucide-react";
import { Button } from "@/components/ui/button";
import { usePWAInstall } from "@/hooks/use-pwa-install";
import { useCt } from "@/hooks/use-ct-context";
import {
  buildPwaIconUrl,
  isCtLogoUsableForPwa,
  logoVersionFromStorage,
} from "../../lib/pwa-manifest";
import { cn } from "@/lib/utils";

const DISMISS_KEY = "pwa-install-dismissed";
const DEFAULT_APP_NAME = "AutoFlow";

export function PWAInstallBanner() {
  const { isInstallable, handleInstall } = usePWAInstall();
  const { myCT } = useCt();
  const [dismissed, setDismissed] = useState(true);

  useEffect(() => {
    setDismissed(localStorage.getItem(DISMISS_KEY) === "1");
  }, []);

  const slug = myCT?.subdomain ?? null;
  const brandingReady = myCT !== undefined && myCT !== null && Boolean(slug);

  if (!isInstallable || dismissed || !brandingReady) {
    return null;
  }

  const dismiss = () => {
    localStorage.setItem(DISMISS_KEY, "1");
    setDismissed(true);
  };

  const ctName = myCT.name?.trim();
  const displayName = ctName ? ctName.toUpperCase() : DEFAULT_APP_NAME;
  const logoVersion = logoVersionFromStorage(myCT.logo ?? myCT.logoUrl);
  const showLogo = isCtLogoUsableForPwa(slug);
  const iconUrl = showLogo
    ? buildPwaIconUrl(window.location.origin, slug, 192, { logoVersion })
    : null;

  return (
    <div
      className={cn(
        "md:hidden fixed left-4 right-4 z-40 pointer-events-none",
        "bottom-[calc(10.5rem+var(--safe-bottom))]",
      )}
    >
      <div className="pointer-events-auto mx-auto max-w-md flex items-center gap-3 rounded-2xl border border-primary/20 bg-card/95 backdrop-blur-xl p-3 shadow-lg">
        <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-primary/15 text-primary overflow-hidden">
          {showLogo && iconUrl ? (
            <img
              src={iconUrl}
              alt=""
              className="h-full w-full object-cover"
            />
          ) : (
            <Download className="h-5 w-5" />
          )}
        </div>
        <div className="min-w-0 flex-1">
          <p className="text-sm font-semibold text-foreground leading-tight">
            Instalar {displayName}
          </p>
          <p className="text-xs text-muted-foreground mt-0.5">
            Acesso rápido no pátio, direto da tela inicial.
          </p>
        </div>
        <Button size="sm" className="shrink-0 h-9" onClick={() => void handleInstall()}>
          Instalar
        </Button>
        <button
          type="button"
          onClick={dismiss}
          className="shrink-0 p-1.5 rounded-lg text-muted-foreground hover:text-foreground"
          aria-label="Fechar"
        >
          <X className="h-4 w-4" />
        </button>
      </div>
    </div>
  );
}
