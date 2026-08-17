import type { ReactNode } from "react";
import { ChevronLeft } from "lucide-react";
import { Link } from "wouter";
import { cn } from "@/lib/utils";

interface MobileSubPageHeaderProps {
  title: string;
  backHref: string;
  onBack?: () => void;
  className?: string;
  rightSlot?: ReactNode;
  hideTitle?: boolean;
  titleAlign?: "left" | "center";
}

const backButtonClassName = cn(
  "flex h-9 w-9 items-center justify-center rounded-full",
  "bg-muted/40 border border-card-border text-foreground",
  "active:scale-95 transition-transform",
);

export function MobileSubPageHeader({
  title,
  backHref,
  onBack,
  className,
  rightSlot,
  hideTitle = false,
  titleAlign = "center",
}: MobileSubPageHeaderProps) {
  return (
    <>
      <header
        className={cn(
          "md:hidden fixed inset-x-0 top-0 z-40 overflow-hidden",
          "border-b border-card-border bg-card/95 backdrop-blur-md",
          "pt-safe-min-md pb-1",
          className,
        )}
      >
        <div className="relative flex items-center min-h-13 px-4 py-3 gap-3 min-w-0">
          {onBack ? (
            <button
              type="button"
              aria-label="Voltar"
              onClick={onBack}
              className={cn("relative z-10 shrink-0", backButtonClassName)}
            >
              <ChevronLeft className="w-5 h-5" strokeWidth={2.5} />
            </button>
          ) : (
            <Link href={backHref} className="relative z-10 shrink-0">
              <button type="button" aria-label="Voltar" className={backButtonClassName}>
                <ChevronLeft className="w-5 h-5" strokeWidth={2.5} />
              </button>
            </Link>
          )}
          {!hideTitle && (
            <h1
              className={cn(
                "pointer-events-none absolute inset-x-4 text-base font-bold text-foreground truncate",
                titleAlign === "center" ? "text-center" : "text-left pl-12",
              )}
            >
              {title}
            </h1>
          )}
          {rightSlot ? (
            <div className="relative z-10 ml-auto shrink-0">{rightSlot}</div>
          ) : (
            <div className="ml-auto w-9 shrink-0" aria-hidden="true" />
          )}
        </div>
      </header>
      <div className="mobile-subpage-header-spacer md:hidden shrink-0" aria-hidden="true" />
    </>
  );
}
