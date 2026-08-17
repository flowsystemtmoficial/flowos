import { Button } from "@/components/ui/button";

interface ChatPlanConfirmWidgetProps {
  onConfirm: () => void;
  onEdit: () => void;
  busy?: boolean;
}

export function ChatPlanConfirmWidget({ onConfirm, onEdit, busy }: ChatPlanConfirmWidgetProps) {
  return (
    <div className="flex flex-col gap-2 sm:flex-row">
      <Button
        type="button"
        onClick={onConfirm}
        disabled={busy}
        className="flex-1 rounded-full bg-orange-500 hover:bg-orange-600"
      >
        Criar plano
      </Button>
      <Button
        type="button"
        variant="outline"
        onClick={onEdit}
        disabled={busy}
        className="flex-1 rounded-full"
      >
        Editar
      </Button>
    </div>
  );
}
