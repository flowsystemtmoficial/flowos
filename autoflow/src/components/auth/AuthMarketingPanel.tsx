import type { ReactNode } from "react";
import { Car, Check } from "lucide-react";
import { PlatformLogo } from "@/components/brand/PlatformLogo";
import { cn } from "@/lib/utils";

const FEATURES = [
  "Controle de motos e carros",
  "Custos, FIPE e lucro por veículo",
  "Resumo financeiro da operação",
  "Multi-casas de leilão",
] as const;

type AuthMarketingPanelProps = {
  headline: ReactNode;
  subtitle: string;
  footer?: string;
  className?: string;
};

export function AuthWordmark({ className }: { className?: string }) {
  return (
    <PlatformLogo variant="full" height={36} showTagline className={className} />
  );
}

export function AuthMarketingPanel({
  headline,
  subtitle,
  footer,
  className,
}: AuthMarketingPanelProps) {
  return (
    <div
      className={cn(
        "relative hidden flex-col justify-between overflow-hidden border-r border-border bg-card p-12 ambient-glow xl:p-16 lg:flex",
        className,
      )}
    >
      <div className="relative z-10">
        <AuthWordmark />
      </div>

      <div className="relative z-10 my-12 max-w-md space-y-6">
        <div className="inline-flex items-center gap-2 rounded-sm border border-primary/20 bg-primary/10 px-3 py-1.5 text-xs font-medium uppercase tracking-wider text-primary">
          <Car className="h-3.5 w-3.5" />
          Gestão de veículos
        </div>

        <h1 className="font-display text-4xl font-medium leading-tight tracking-tight text-foreground xl:text-5xl">
          {headline}
        </h1>

        <p className="text-base leading-relaxed text-muted-foreground">{subtitle}</p>

        <ul className="space-y-3 pt-2">
          {FEATURES.map((feature) => (
            <li key={feature} className="flex items-center gap-3 text-sm text-foreground/90">
              <span className="flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-primary/15 text-primary">
                <Check className="h-3 w-3" />
              </span>
              {feature}
            </li>
          ))}
        </ul>
      </div>

      {footer && (
        <p className="relative z-10 text-xs text-muted-foreground">{footer}</p>
      )}
    </div>
  );
}
