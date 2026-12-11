import React from "react";
import { Menu } from "lucide-react";
import { Button } from "@/components/ui/button";
import { useCt } from "@/hooks/use-ct-context";
import { Sheet, SheetContent, SheetTrigger } from "@/components/ui/sheet";

/** Ocultar header globalmente (reativar quando necessário). */
export const SHOW_TOP_BAR = false;

interface TopBarProps {
  onMenuClick?: () => void;
  children?: (onClose: () => void) => React.ReactNode;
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
        <SheetContent side="left" className="p-0 w-72 border-border bg-sidebar">
          {children?.(() => setIsSheetOpen(false))}
        </SheetContent>
      </Sheet>
    </div>
  );
}

export function TopBar({ children }: TopBarProps) {
  if (!SHOW_TOP_BAR) return null;
  const [isSheetOpen, setIsSheetOpen] = React.useState(false);

  const { myCT } = useCt();

  const pilotEndsAt = myCT?.pilotEndsAt;
  const pilotRemainingDays = pilotEndsAt
    ? Math.max(0, Math.ceil((pilotEndsAt - Date.now()) / (24 * 60 * 60 * 1000)))
    : null;

  return (
    <header className="sticky top-0 z-40 w-full h-[72px] shrink-0 border-b border-border bg-background/80 backdrop-blur-md transition-all duration-300">
      <div className="flex h-full items-center justify-between px-4 md:px-6">
        <div className="flex items-center gap-4 md:min-w-[44px]">
          {/* Menu removido em favor da Bottom Tab Bar */}
        </div>

        <div className="hidden lg:flex flex-1 flex-col items-center justify-center text-center px-4">
          {myCT?.pilotEnabled && (
            <div className="flex items-center gap-2 bg-primary/10 border border-primary/20 px-3 py-1 rounded-full">
              <div className="w-1.5 h-1.5 rounded-full bg-primary animate-pulse" />
              <p className="text-[10px] font-bold text-primary uppercase tracking-widest">
                {pilotRemainingDays !== null
                  ? `Fase Piloto: ${pilotRemainingDays} ${pilotRemainingDays === 1 ? "dia restante" : "dias restantes"}`
                  : "FightFlow em fase piloto"}
              </p>
            </div>
          )}
        </div>

        <div className="flex items-center gap-2 md:gap-4" />
      </div>
    </header>
  );
}
