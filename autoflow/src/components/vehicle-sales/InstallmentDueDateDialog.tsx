import { useEffect, useMemo, useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Doc } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useTodayIso } from "@/hooks/use-today-iso";
import { useToast } from "@/hooks/use-toast";
import {
  Dialog,
  DialogContent,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  addMonthsToIsoDate,
  formatDueDateBr,
  formatInstallmentLabel,
} from "@/lib/vehicleSales";

type Installment = Doc<"vehicleInstallments">;

type InstallmentDueDateDialogProps = {
  installment: Installment | null;
  allInstallments: Installment[];
  open: boolean;
  onOpenChange: (open: boolean) => void;
};

function buildCascadePreview(
  target: Installment,
  newDueDate: string,
  allInstallments: Installment[],
): Array<{ label: string; dueDate: string }> {
  if (!newDueDate) return [];

  if (target.installmentNumber === 0) {
    return [{ label: formatInstallmentLabel(0), dueDate: newDueDate }];
  }

  const anchorNumber = target.installmentNumber;
  return allInstallments
    .filter((i) => {
      if (i.installmentNumber < anchorNumber) return false;
      if (i._id === target._id) return true;
      if (i.status === "paid" || i.status === "cancelled") return false;
      return true;
    })
    .sort((a, b) => a.installmentNumber - b.installmentNumber)
    .map((i) => ({
      label: formatInstallmentLabel(i.installmentNumber),
      dueDate: addMonthsToIsoDate(newDueDate, i.installmentNumber - anchorNumber),
    }));
}

export function InstallmentDueDateDialog({
  installment,
  allInstallments,
  open,
  onOpenChange,
}: InstallmentDueDateDialogProps) {
  const { token } = useAuth();
  const today = useTodayIso();
  const { toast } = useToast();
  const updateDueDateCascade = useMutation(api.vehicleInstallments.updateDueDateCascade);
  const [dueDate, setDueDate] = useState("");
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (open && installment) {
      setDueDate(installment.dueDate);
    }
  }, [open, installment]);

  const preview = useMemo(() => {
    if (!installment || !dueDate) return [];
    return buildCascadePreview(installment, dueDate, allInstallments);
  }, [installment, dueDate, allInstallments]);

  const handleOpenChange = (next: boolean) => {
    if (!next) setDueDate("");
    onOpenChange(next);
  };

  const handleSubmit = async () => {
    if (!token || !installment || !dueDate) return;

    setSaving(true);
    try {
      await updateDueDateCascade({
        token,
        installmentId: installment._id,
        dueDate,
        today,
      });
      toast({
        title: preview.length > 1 ? "Vencimentos atualizados" : "Vencimento atualizado",
      });
      handleOpenChange(false);
    } catch (e) {
      toast({
        title: "Erro ao alterar vencimento",
        description: e instanceof Error ? e.message : "Tente novamente",
        variant: "destructive",
      });
    } finally {
      setSaving(false);
    }
  };

  if (!installment) return null;

  const isEntrada = installment.installmentNumber === 0;

  return (
    <Dialog open={open} onOpenChange={handleOpenChange}>
      <DialogContent className="max-w-md">
        <DialogHeader>
          <DialogTitle>
            Alterar vencimento — {formatInstallmentLabel(installment.installmentNumber)}
          </DialogTitle>
        </DialogHeader>

        <div className="space-y-4">
          <div className="space-y-2">
            <Label htmlFor="installmentDueDate">Vencimento</Label>
            <Input
              id="installmentDueDate"
              type="date"
              value={dueDate}
              onChange={(e) => setDueDate(e.target.value)}
            />
          </div>

          {isEntrada ? (
            <p className="text-sm text-muted-foreground">
              Apenas o vencimento da entrada será alterado. As parcelas mensais não serão
              recalculadas.
            </p>
          ) : preview.length > 1 ? (
            <div className="space-y-2">
              <p className="text-sm text-muted-foreground">
                As seguintes parcelas serão atualizadas com intervalo mensal:
              </p>
              <ul className="text-sm space-y-1 max-h-40 overflow-y-auto rounded-md border p-3 bg-muted/30">
                {preview.map((row) => (
                  <li key={row.label} className="flex justify-between gap-4">
                    <span>{row.label}</span>
                    <span className="text-muted-foreground">{formatDueDateBr(row.dueDate)}</span>
                  </li>
                ))}
              </ul>
            </div>
          ) : null}
        </div>

        <DialogFooter>
          <Button variant="outline" onClick={() => handleOpenChange(false)}>
            Cancelar
          </Button>
          <Button onClick={handleSubmit} disabled={saving || !dueDate}>
            {saving ? "Salvando..." : "Salvar"}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
