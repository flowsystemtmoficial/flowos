import type { ReactNode } from "react";
import { Link } from "wouter";
import { Home, PartyPopper, ArrowUpRight } from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { cn } from "@/lib/utils";
import { vehicleRoutes } from "@/lib/vehicleRoutes";

type HomeHeroProps = {
  greeting: string;
  userName: string;
  subtitle?: string;
  motivationLine?: string;
  showAllClearStatus?: boolean;
  allClearHref?: string;
  primaryColor?: string;
  logoUrl?: string | null;
  backgroundImageUrl?: string | null;
  showLogo?: boolean;
  healthScore?: number;
  badges?: Array<{ label: string; variant?: "default" | "destructive" | "outline" }>;
  trailing?: ReactNode;
  children?: ReactNode;
  variant?: "default" | "banner";
  greetingVariant?: "stacked" | "inline";
};

function HealthRing({ score, color }: { score: number; color: string }) {
  const radius = 28;
  const circumference = 2 * Math.PI * radius;
  const offset = circumference - (score / 100) * circumference;

  return (
    <div className="relative w-[72px] h-[72px] shrink-0">
      <svg className="w-full h-full -rotate-90" viewBox="0 0 72 72">
        <circle
          cx="36"
          cy="36"
          r={radius}
          fill="none"
          stroke="currentColor"
          strokeWidth="5"
          className="text-muted/30"
        />
        <circle
          cx="36"
          cy="36"
          r={radius}
          fill="none"
          stroke={color}
          strokeWidth="5"
          strokeLinecap="round"
          strokeDasharray={circumference}
          strokeDashoffset={offset}
          className="transition-all duration-700"
        />
      </svg>
      <div className="absolute inset-0 flex flex-col items-center justify-center">
        <span className="text-lg font-black text-foreground leading-none">{score}</span>
        <span className="text-[8px] font-bold uppercase text-muted-foreground tracking-wider">
          saúde
        </span>
      </div>
    </div>
  );
}

export function HomeHeroAllClearChip({ href = vehicleRoutes.carros }: { href?: string }) {
  return (
    <Link
      href={href}
      className="inline-flex items-center gap-2 rounded-full border border-emerald-500/30 bg-emerald-500/10 px-3.5 py-2 text-xs font-bold text-emerald-500 hover:bg-emerald-500/15 transition-colors group shrink-0"
    >
      <PartyPopper className="w-4 h-4 shrink-0" />
      <span>Tudo em dia</span>
      <ArrowUpRight className="w-3.5 h-3.5 opacity-50 group-hover:opacity-100 transition-opacity" />
    </Link>
  );
}

export function HomeHero({
  greeting,
  userName,
  subtitle,
  motivationLine,
  showAllClearStatus,
  allClearHref = vehicleRoutes.carros,
  primaryColor = "#3b82f6",
  logoUrl,
  backgroundImageUrl,
  showLogo = false,
  healthScore,
  badges,
  trailing,
  children,
  variant = "banner",
  greetingVariant = "stacked",
}: HomeHeroProps) {
  const useBanner = variant === "banner";
  const inlineGreeting = greetingVariant === "inline";

  const textBlock = (
    <div className="space-y-3 min-w-0 flex-1">
      <div className="space-y-1">
        {inlineGreeting ? (
          <h1 className="text-3xl sm:text-4xl font-black tracking-tight leading-[1.1]">
            <span className="text-muted-foreground font-bold text-2xl sm:text-3xl">
              {greeting},{" "}
            </span>
            <span style={{ color: primaryColor }}>{userName}</span>
          </h1>
        ) : (
          <>
            <p className="text-[10px] font-bold uppercase tracking-[0.22em] text-muted-foreground">
              {greeting}
            </p>
            <h1 className="text-3xl sm:text-4xl font-black text-foreground tracking-tight leading-[1.1]">
              <span style={{ color: primaryColor }}>{userName}</span>
            </h1>
          </>
        )}
        {subtitle ? (
          <p className="text-sm text-muted-foreground font-medium tracking-tight">{subtitle}</p>
        ) : null}
      </div>

      {motivationLine ? (
        <p
          className="text-sm text-muted-foreground/90 max-w-lg leading-relaxed pl-3 border-l-2"
          style={{ borderColor: `${primaryColor}50` }}
        >
          {motivationLine}
        </p>
      ) : null}

      {badges && badges.length > 0 && (
        <div className="flex flex-wrap gap-2">
          {badges.map((b) => (
            <Badge
              key={b.label}
              variant={b.variant ?? "outline"}
              className="bg-card border-card-border font-medium text-xs"
            >
              {b.label}
            </Badge>
          ))}
        </div>
      )}

      {children}

      {showAllClearStatus && !useBanner && (
        <HomeHeroAllClearChip href={allClearHref} />
      )}
    </div>
  );

  const logoBlock =
    showLogo && logoUrl ? (
      <img
        src={logoUrl}
        alt=""
        className="h-14 w-14 rounded-xl object-contain border border-card-border bg-card shrink-0"
      />
    ) : showLogo ? (
      <div className="h-14 w-14 rounded-xl border border-primary/20 shrink-0 flex items-center justify-center icon-gradient-orange">
        <Home className="w-6 h-6 text-primary" />
      </div>
    ) : null;

  const statusChip =
    showAllClearStatus && useBanner ? (
      <HomeHeroAllClearChip href={allClearHref} />
    ) : null;

  if (useBanner) {
    const hasBackground = !!backgroundImageUrl;

    return (
      <div
        className={cn(
          "relative overflow-hidden rounded-2xl border border-card-border/60",
          "px-5 py-6 sm:px-7 sm:py-7",
          !hasBackground && "bg-linear-to-br from-card/80 via-card/40 to-transparent",
        )}
      >
        {hasBackground && (
          <>
            <img
              src={backgroundImageUrl}
              alt=""
              aria-hidden
              className="absolute inset-0 h-full w-full object-cover"
            />
            <div
              className="absolute inset-0 bg-linear-to-br from-card/90 via-card/70 to-card/40"
              aria-hidden
            />
            <div className="absolute inset-0 bg-black/40" aria-hidden />
          </>
        )}

        <div
          className="absolute inset-x-0 top-0 h-px opacity-80"
          style={{
            background: `linear-gradient(90deg, transparent, ${primaryColor}, transparent)`,
          }}
        />
        <div
          className={cn(
            "pointer-events-none absolute -top-24 -right-16 h-48 w-48 rounded-full blur-3xl",
            hasBackground ? "opacity-10" : "opacity-20",
          )}
          style={{ backgroundColor: primaryColor }}
        />

        <div className="relative z-10 flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
          <div className={cn("flex gap-4 min-w-0 flex-1", logoBlock && "items-start")}>
            {logoBlock}
            {textBlock}
          </div>
          <div className="flex flex-col items-stretch sm:items-end gap-3 shrink-0">
            {statusChip}
            {healthScore !== undefined && <HealthRing score={healthScore} color={primaryColor} />}
            {trailing}
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="flex flex-col lg:flex-row lg:items-start justify-between gap-5">
      <div className={cn("flex gap-4 min-w-0 flex-1", logoBlock && "items-start")}>
        {logoBlock}
        {textBlock}
      </div>
      <div className="flex items-center gap-3 shrink-0">
        {healthScore !== undefined && <HealthRing score={healthScore} color={primaryColor} />}
        {trailing && <div className={cn("flex flex-col sm:flex-row gap-2")}>{trailing}</div>}
      </div>
    </div>
  );
}
