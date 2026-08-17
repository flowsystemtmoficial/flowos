import { LogOut } from "lucide-react";
import { Button } from "@/components/ui/button";
import { useAuth } from "@/hooks/use-auth";
import { SwitchCtButton } from "@/components/mobile/SwitchCtButton";

export function SettingsAccountActions() {
  const { logout } = useAuth();

  return (
    <div className="md:hidden mt-6 space-y-3 border-t border-card-border pt-5">
      <p className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground">Conta</p>
      <SwitchCtButton />
      <Button
        type="button"
        variant="outline"
        className="w-full border-red-500/20 text-red-500 hover:bg-red-500/10 hover:text-red-400"
        onClick={() => void logout()}
      >
        <LogOut className="mr-2 h-4 w-4" />
        Sair da Conta
      </Button>
    </div>
  );
}
