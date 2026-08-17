import type { ReactNode } from "react";
import { Link } from "wouter";
import { motion } from "framer-motion";
import { ArrowLeft, type LucideIcon } from "lucide-react";
import { MobileSubPageHeader } from "@/components/layout/MobileSubPageHeader";
import { MARKETING_ROUTES } from "@/lib/marketingRoutes";
import { cn } from "@/lib/utils";

type MarketingSubPageShellProps = {
  title: string;
  icon: LucideIcon;
  description?: string;
  rightSlot?: ReactNode;
  desktopActions?: ReactNode;
  children: ReactNode;
  className?: string;
  maxWidthClassName?: string;
};

export function MarketingSubPageShell({
  title,
  icon: Icon,
  description,
  rightSlot,
  desktopActions,
  children,
  className,
  maxWidthClassName = "max-w-4xl",
}: MarketingSubPageShellProps) {
  const desktopHeaderActions = desktopActions ?? rightSlot;

  return (
    <motion.div
      initial={{ opacity: 0, y: 8 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.35, ease: "easeOut" }}
      className={cn(
        "w-full min-w-0 mx-auto space-y-4 md:space-y-6 pb-40 md:pb-8 pt-0 md:pt-6 overflow-x-hidden px-4 md:px-0",
        maxWidthClassName,
        className,
      )}
    >
      <MobileSubPageHeader title={title} backHref={MARKETING_ROUTES.base} rightSlot={rightSlot} />

      {description ? (
        <p className="md:hidden text-sm text-muted-foreground">{description}</p>
      ) : null}

      <div className="hidden md:flex flex-col gap-3 md:space-y-5 min-w-0 md:pt-1">
        <Link href={MARKETING_ROUTES.base}>
          <button
            type="button"
            className="inline-flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground transition-colors"
          >
            <ArrowLeft className="w-4 h-4 shrink-0" />
            Voltar para marketing
          </button>
        </Link>
        <div className="flex items-start justify-between gap-4">
          <div className="space-y-3 min-w-0">
            <h1 className="text-2xl font-bold text-foreground flex items-center gap-3">
              <div className="p-2 icon-gradient-orange rounded-xl border border-orange-500/20 shrink-0">
                <Icon className="w-5 h-5 text-orange-500" />
              </div>
              {title}
            </h1>
            {description ? (
              <p className="text-sm text-muted-foreground max-w-xl">{description}</p>
            ) : null}
          </div>
          {desktopHeaderActions ? <div className="shrink-0">{desktopHeaderActions}</div> : null}
        </div>
      </div>

      {children}
    </motion.div>
  );
}
