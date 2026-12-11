import { AlertCircle, CheckCircle2, Loader2 } from "lucide-react";
import type { AutoSaveStatus } from "@/hooks/use-auto-save";

type AutoSaveStatusProps = {
  status: AutoSaveStatus;
  className?: string;
};

export function AutoSaveStatus({ status, className }: AutoSaveStatusProps) {
  if (status === "idle") {
    return <div className={className} aria-hidden="true" />;
  }

  return (
    <div
      className={`text-[10px] font-black uppercase tracking-widest shrink-0 ${className ?? ""}`}
      aria-live="polite"
    >
      {status === "saving" && (
        <span className="flex items-center gap-1.5 text-[#5A6070]">
          <Loader2 className="h-3.5 w-3.5 animate-spin" />
          Salvando...
        </span>
      )}
      {status === "saved" && (
        <span className="flex items-center gap-1.5 text-emerald-500">
          <CheckCircle2 className="h-3.5 w-3.5" />
          Salvo
        </span>
      )}
      {status === "error" && (
        <span className="flex items-center gap-1.5 text-rose-500">
          <AlertCircle className="h-3.5 w-3.5" />
          Erro ao salvar
        </span>
      )}
    </div>
  );
}
