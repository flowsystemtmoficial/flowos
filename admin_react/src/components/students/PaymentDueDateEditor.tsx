import { useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Doc } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import { Input } from "@/components/ui/input";
import { Button } from "@/components/ui/button";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { formatDueDate } from "@/lib/studentFormatters";
import { normalizeCalendarDateIso } from "@/lib/calendar-date";
import { Loader2, Pencil } from "lucide-react";
import { cn } from "@/lib/utils";

type Props = {
  payment: Doc<"payments">;
};

export function PaymentDueDateEditor({ payment }: Props) {
  const { token } = useAuth();
  const { toast } = useToast();
  const updatePayment = useMutation(api.payments.updatePayment);

  const currentIso = normalizeCalendarDateIso(payment.dueDate);
  const [open, setOpen] = useState(false);
  const [draft, setDraft] = useState(currentIso);
  const [isUpdating, setIsUpdating] = useState(false);

  const handleOpenChange = (nextOpen: boolean) => {
    if (nextOpen) {
      setDraft(normalizeCalendarDateIso(payment.dueDate));
    }
    setOpen(nextOpen);
  };

  const handleSave = async () => {
    if (!token || isUpdating || !draft) return;

    const normalized = normalizeCalendarDateIso(draft);
    if (normalized === currentIso) {
      setOpen(false);
      return;
    }

    setIsUpdating(true);
    try {
      await updatePayment({
        token,
        id: payment._id,
        dueDate: normalized,
      });
      toast({ title: "Vencimento atualizado!" });
      setOpen(false);
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Não foi possível alterar o vencimento.";
      toast({
        variant: "destructive",
        title: "Erro ao alterar vencimento",
        description: message,
      });
    } finally {
      setIsUpdating(false);
    }
  };

  return (
    <Popover open={open} onOpenChange={handleOpenChange}>
      <PopoverTrigger
        disabled={!token || isUpdating}
        className={cn(
          "inline-flex items-center gap-1 rounded-md px-1 py-0.5 outline-none",
          "focus-visible:ring-2 focus-visible:ring-orange-500/50",
          "disabled:opacity-60 disabled:cursor-not-allowed",
          token && !isUpdating && "cursor-pointer hover:bg-muted/40",
        )}
      >
        {isUpdating ? (
          <Loader2 className="w-4 h-4 animate-spin text-orange-500 mx-auto" />
        ) : (
          <>
            <span>{formatDueDate(payment.dueDate)}</span>
            <Pencil className="w-3 h-3 text-muted-foreground shrink-0 opacity-60" />
          </>
        )}
      </PopoverTrigger>
      <PopoverContent align="center" className="w-auto p-3 space-y-3">
        <p className="text-xs font-medium text-muted-foreground">Alterar vencimento</p>
        <Input
          type="date"
          value={draft}
          onChange={(event) => setDraft(event.target.value)}
          className="w-[160px]"
        />
        <div className="flex justify-end gap-2">
          <Button
            type="button"
            variant="ghost"
            size="sm"
            onClick={() => setOpen(false)}
            disabled={isUpdating}
          >
            Cancelar
          </Button>
          <Button
            type="button"
            size="sm"
            onClick={() => void handleSave()}
            disabled={isUpdating || !draft}
          >
            Salvar
          </Button>
        </div>
      </PopoverContent>
    </Popover>
  );
}
