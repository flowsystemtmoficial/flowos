import { Button } from "@/components/ui/button";
import { Flag, X, ListChecks } from "lucide-react";

type Props = {
  count: number;
  onClear: () => void;
  onSetNextAction: () => void;
  onSetStatus: () => void;
};

export function CrmBulkActionBar({
  count,
  onClear,
  onSetNextAction,
  onSetStatus,
}: Props) {
  if (count === 0) return null;

  return (
    <div className="flex flex-wrap items-center gap-3 rounded-lg border border-primary/30 bg-primary/10 px-4 py-3 mb-4">
      <span className="text-sm font-medium text-gold-light">
        {count} lead{count !== 1 ? "s" : ""} selecionado{count !== 1 ? "s" : ""}
      </span>
      <div className="flex flex-wrap gap-2 ml-auto">
        <Button size="sm" variant="secondary" onClick={onSetNextAction}>
          <Flag className="h-4 w-4 mr-1.5" />
          Definir próxima ação
        </Button>
        <Button size="sm" variant="secondary" onClick={onSetStatus}>
          <ListChecks className="h-4 w-4 mr-1.5" />
          Alterar status
        </Button>
        <Button size="sm" variant="ghost" onClick={onClear}>
          <X className="h-4 w-4 mr-1.5" />
          Limpar
        </Button>
      </div>
    </div>
  );
}
