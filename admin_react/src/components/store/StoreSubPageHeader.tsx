import { ArrowLeft } from "lucide-react";
import { Link } from "wouter";
import { MobileSubPageHeader } from "@/components/layout/MobileSubPageHeader";
import { StoreHeaderCartButton } from "@/components/store/StoreHeaderCartButton";

type StoreSubPageHeaderProps = {
  title: string;
  backHref: string;
  backLabel: string;
  showCart?: boolean;
};

export function StoreSubPageHeader({
  title,
  backHref,
  backLabel,
  showCart = true,
}: StoreSubPageHeaderProps) {
  return (
    <>
      <MobileSubPageHeader
        title={title}
        backHref={backHref}
        rightSlot={showCart ? <StoreHeaderCartButton /> : undefined}
      />

      <div className="hidden md:flex items-start justify-between gap-4 mb-6">
        <div className="space-y-3 min-w-0">
          <Link href={backHref}>
            <button
              type="button"
              className="inline-flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground transition-colors md:gap-2.5 md:px-3 md:py-2.5 md:-ml-3 md:rounded-lg md:hover:bg-muted/40 md:text-base"
            >
              <ArrowLeft className="w-4 h-4 shrink-0 md:w-5 md:h-5" />
              {backLabel}
            </button>
          </Link>
          <h1 className="text-2xl sm:text-3xl font-black uppercase tracking-wide text-foreground break-words">
            {title}
          </h1>
        </div>
        {showCart && (
          <div className="shrink-0 pt-1">
            <StoreHeaderCartButton className="h-10 w-10" />
          </div>
        )}
      </div>
    </>
  );
}
