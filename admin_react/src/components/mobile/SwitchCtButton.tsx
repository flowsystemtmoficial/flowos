import type { ReactNode } from "react";
import { Building2, Loader2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import { isNativeApp } from "@/lib/platform";
import { useAuth } from "@/hooks/use-auth";
import { useMobileCtContext } from "@/providers/MobileCtProvider";

export function SwitchCtButton() {
  const mobileCtx = useMobileCtContext();
  const { logout } = useAuth();

  if (!isNativeApp() || !mobileCtx) {
    return null;
  }

  const handleSwitch = async () => {
    await mobileCtx.clearCt();
    logout();
  };

  return (
    <Button
      type="button"
      variant="outline"
      className="w-full border-white/10"
      onClick={() => void handleSwitch()}
    >
      <Building2 className="mr-2 h-4 w-4" />
      Trocar academia
    </Button>
  );
}

export function SwitchCtButtonCompact() {
  const mobileCtx = useMobileCtContext();
  const { logout } = useAuth();

  if (!isNativeApp() || !mobileCtx) {
    return null;
  }

  return (
    <button
      type="button"
      onClick={() => void mobileCtx.clearCt().then(() => logout())}
      className="flex w-full items-center gap-2 rounded-xl px-3 py-2 text-[11px] font-semibold text-sidebar-foreground/70 hover:bg-sidebar-accent/60 hover:text-sidebar-foreground transition-all"
    >
      <Building2 className="h-4 w-4 shrink-0" />
      Trocar academia
    </button>
  );
}

export function SwitchCtLoadingGuard({ children }: { children: ReactNode }) {
  const mobileCtx = useMobileCtContext();
  if (mobileCtx?.isLoading) {
    return (
      <div className="flex items-center justify-center p-8">
        <Loader2 className="h-6 w-6 animate-spin text-orange-500" />
      </div>
    );
  }
  return <>{children}</>;
}
