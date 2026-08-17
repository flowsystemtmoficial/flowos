import { useState, type ReactNode } from "react";
import { motion } from "framer-motion";
import { ArrowLeft, Flame, MapPin, ShieldCheck, Sparkles, Zap } from "lucide-react";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";

export function PortalShell({
  children,
  primaryColor,
}: {
  children: ReactNode;
  primaryColor: string;
}) {
  return (
    <div className="relative h-[100dvh] overflow-hidden bg-background">
      <div
        className="pointer-events-none absolute inset-0 opacity-[0.35]"
        style={{
          background: `
            radial-gradient(ellipse 90% 55% at 50% -15%, ${primaryColor}50, transparent 70%),
            radial-gradient(ellipse 50% 40% at 100% 30%, ${primaryColor}20, transparent),
            radial-gradient(ellipse 45% 35% at 0% 70%, ${primaryColor}14, transparent)
          `,
        }}
      />
      <div
        className="pointer-events-none absolute inset-0 opacity-[0.04]"
        style={{
          backgroundImage: `linear-gradient(${primaryColor} 1px, transparent 1px), linear-gradient(90deg, ${primaryColor} 1px, transparent 1px)`,
          backgroundSize: "32px 32px",
        }}
      />
      <div className="pointer-events-none absolute inset-0 bg-[linear-gradient(to_bottom,transparent_0%,hsl(var(--background))_88%)]" />
      <div className="relative z-10 flex h-full min-h-0 flex-col">{children}</div>
    </div>
  );
}

function getInitials(name: string): string {
  return name
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((w) => w[0])
    .join("")
    .toUpperCase();
}

export function PortalLogo({
  name,
  logoUrl,
  primaryColor,
  size = "lg",
  animate = true,
}: {
  name: string;
  logoUrl?: string;
  primaryColor: string;
  size?: "md" | "lg";
  animate?: boolean;
}) {
  const [failed, setFailed] = useState(false);
  const showImage = Boolean(logoUrl) && !failed;
  const dim = size === "lg" ? "h-28 w-28" : "h-20 w-20";

  const logoContent = (
    <>
      <div className="flex h-full w-full items-center justify-center overflow-hidden">
        {showImage ? (
          <img
            src={logoUrl}
            alt={name}
            className="h-full w-full object-cover"
            onError={() => setFailed(true)}
          />
        ) : getInitials(name) ? (
          <span
            className="font-display text-3xl font-black tracking-tight"
            style={{ color: primaryColor }}
          >
            {getInitials(name)}
          </span>
        ) : (
          <Flame className="h-11 w-11" style={{ color: primaryColor }} />
        )}
      </div>
    </>
  );

  if (!animate) {
    return (
      <div className={cn("relative mx-auto rounded-[1.75rem] p-[3px] shadow-2xl", dim)}>
        {logoContent}
      </div>
    );
  }

  return (
    <motion.div
      initial={{ scale: 0.9, opacity: 0 }}
      animate={{ scale: 1, opacity: 1 }}
      transition={{ type: "spring", stiffness: 280, damping: 22 }}
      className={cn("relative mx-auto rounded-[1.75rem] p-[3px] shadow-2xl", dim)}
    >
      {logoContent}
    </motion.div>
  );
}

export function PortalTrustStrip() {
  return (
    <div className="flex flex-wrap items-center justify-center gap-2">
      {[
        { icon: ShieldCheck, label: "Pagamento seguro" },
        { icon: Zap, label: "Pix instantâneo" },
      ].map(({ icon: Icon, label }) => (
        <span
          key={label}
          className="inline-flex items-center gap-1 rounded-full border border-white/8 bg-background/30 px-2.5 py-1 text-[10px] font-semibold text-muted-foreground"
        >
          <Icon className="h-3 w-3" />
          {label}
        </span>
      ))}
    </div>
  );
}

export function PortalHeader({
  name,
  logoUrl,
  primaryColor,
  address,
  compact,
}: {
  name: string;
  logoUrl?: string;
  primaryColor: string;
  address?: string;
  compact?: boolean;
}) {
  return (
    <header className={cn("text-center", compact ? "mb-2 pb-2" : "mb-8")}>
      <PortalLogo
        name={name}
        logoUrl={logoUrl}
        primaryColor={primaryColor}
        size={compact ? "md" : "lg"}
        animate={!compact}
      />
      <h1
        className={cn(
          "font-black uppercase tracking-tight",
          compact ? "mt-3 text-xl" : "mt-5 text-2xl sm:text-3xl",
        )}
      >
        {name}
      </h1>
    </header>
  );
}

export function PortalBackButton({ onClick }: { onClick: () => void }) {
  return (
    <Button
      variant="ghost"
      size="sm"
      className="mb-5 w-fit rounded-full border border-white/8 bg-background/30 px-4 text-muted-foreground backdrop-blur-sm hover:border-white/15 hover:bg-background/50 hover:text-foreground"
      onClick={onClick}
    >
      <ArrowLeft className="mr-2 h-4 w-4" />
      Voltar ao menu
    </Button>
  );
}

export function PortalScreenCard({
  children,
  primaryColor,
  title,
  description,
}: {
  children: ReactNode;
  primaryColor: string;
  title: string;
  description?: string;
}) {
  return (
    <div className="rounded-2xl border border-white/10 bg-card/80 shadow-xl backdrop-blur-md">
      <div
        className="h-1 w-full"
        style={{
          background: `linear-gradient(90deg, transparent, ${primaryColor}, transparent)`,
        }}
      />
      <div className="border-b border-white/5 px-5 pb-4 pt-5">
        <h2 className="text-lg font-black tracking-tight">{title}</h2>
        {description && (
          <p className="mt-1.5 text-sm leading-relaxed text-muted-foreground">{description}</p>
        )}
      </div>
      <div className="space-y-5 p-5">{children}</div>
    </div>
  );
}

export function PortalFooter() {
  return (
    <p className="mt-8 text-center text-[11px] leading-relaxed text-muted-foreground/55">
      Pagamento seguro via Pix · Powered by FitFlow
    </p>
  );
}
