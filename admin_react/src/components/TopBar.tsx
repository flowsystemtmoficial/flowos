import React from "react";
import { Menu } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Sheet, SheetContent, SheetTrigger } from "@/components/ui/sheet";
import { MobileTopBarProfile } from "@/components/layout/MobileTopBarProfile";
import { MobileTopBarActions } from "@/components/layout/MobileTopBarActions";
import { cn } from "@/lib/utils";

/** Ocultar header globalmente (reativar quando necessário). */
export const SHOW_TOP_BAR = true;

interface TopBarProps {
  onMenuClick?: () => void;
  children?: (onClose: () => void) => React.ReactNode;
  /** When true, header scrolls with page content instead of staying fixed. */
  scrollWithContent?: boolean;
}

export function MobileSidebarMenu({
  children,
}: {
  children?: (onClose: () => void) => React.ReactNode;
}) {
  const [isSheetOpen, setIsSheetOpen] = React.useState(false);

  return (
    <div className="md:hidden fixed top-3 left-3 z-50">
      <Sheet open={isSheetOpen} onOpenChange={setIsSheetOpen}>
        <SheetTrigger asChild>
          <Button
            variant="outline"
            size="icon"
            className="h-10 w-10 bg-background/90 backdrop-blur-md border-border shadow-md"
            aria-label="Abrir menu"
          >
            <Menu className="w-5 h-5" />
          </Button>
        </SheetTrigger>
        <SheetContent side="left" className="p-0 w-64 border-border bg-sidebar">
          {children?.(() => setIsSheetOpen(false))}
        </SheetContent>
      </Sheet>
    </div>
  );
}

export function TopBar({ scrollWithContent = false }: TopBarProps) {
  if (!SHOW_TOP_BAR) return null;

  return (
    <header
      className={cn(
        "md:hidden z-40 w-full shrink-0 border-b border-border bg-background/95 backdrop-blur-md transition-all duration-300 pt-safe",
        scrollWithContent ? "relative" : "sticky top-0",
      )}
    >
      <div className="flex items-center justify-between gap-3 px-4 min-h-[56px] py-2">
        <MobileTopBarProfile />
        <MobileTopBarActions />
      </div>
    </header>
  );
}
