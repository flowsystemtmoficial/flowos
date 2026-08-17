import { cn } from "@/lib/utils";
import {
  FIGHTFLOW_SPLASH_BACKGROUND,
  SPLASH_LOGO_FALLBACK_SRC,
  SPLASH_LOGO_SRC,
} from "@/lib/brand";

type BrandBootSplashProps = {
  fadingOut?: boolean;
  logoSrc?: string;
  backgroundColor?: string;
};

export function BrandBootSplash({
  fadingOut = false,
  logoSrc = SPLASH_LOGO_SRC,
  backgroundColor = FIGHTFLOW_SPLASH_BACKGROUND,
}: BrandBootSplashProps) {
  return (
    <div
      className={cn(
        "fixed inset-0 z-[9999] flex items-center justify-center transition-opacity duration-300",
        fadingOut && "pointer-events-none opacity-0 invisible",
      )}
      style={{
        backgroundColor,
        ...(fadingOut ? { display: "none" } : {}), // Extra safety: ensure it's not rendered when fading out
      }}
      role="status"
      aria-label="Carregando FitFlow"
    >
      <img
        src={logoSrc}
        alt="FitFlow"
        className="loading-logo"
        onError={(event) => {
          const img = event.currentTarget;
          if (img.src.endsWith(SPLASH_LOGO_FALLBACK_SRC)) return;
          img.src = SPLASH_LOGO_FALLBACK_SRC;
        }}
      />
    </div>
  );
}
