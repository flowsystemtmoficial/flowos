import { useEffect, useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Doc } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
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
  formatBrlCurrencyFromNumber,
  formatBrlCurrencyInput,
  parseBrlCurrencyInput,
} from "@/lib/currencyInput";
import { formatInstallmentLabel } from "@/lib/vehicleSales";

type Installment = Doc<"vehicleInstallments">;

type InstallmentAmountDialogProps = {
  installment: Installment | null;
  open: boolean;
  onOpenChange: (open: boolean) => void;
};

export function InstallmentAmountDialog({
  installment,
  open,
  onOpenChange,
}: InstallmentAmountDialogProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const updateInstallment = useMutation(api.vehicleInstallments.update);
  const [amount, setAmount] = useState("");
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (open && installment) {
      setAmount(formatBrlCurrencyFromNumber(installment.expectedAmount));
    }
  }, [open, installment]);

  const handleOpenChange = (next: boolean) => {
    if (!next) setAmount("");
    onOpenChange(next);
  };

  const handleSubmit = async () => {
    if (!token || !installment) return;

    const expectedAmount = parseBrlCurrencyInput(amount);
    if (expectedAmount <= 0) {
      toast({
        title: "Informe um valor maior que zero",
        variant: "destructive",
      });
      return;
    }

    setSaving(true);
    try {
      await updateInstallment({
        token,
        installmentId: installment._id,
        expectedAmount,
      });
      toast({ title: "Valor da parcela atualizado" });
      handleOpenChange(false);
    } catch (e) {
      toast({
        title: "Erro ao alterar valor",
        description: e instanceof Error ? e.message : "Tente novamente",
        variant: "destructive",
      });
    } finally {
      setSaving(false);
    }
  };

  if (!installment) return null;

  return (
    <Dialog open={open} onOpenChange={handleOpenChange}>
      <DialogContent className="max-w-md">
        <DialogHeader>
          <DialogTitle>
            Alterar valor — {formatInstallmentLabel(installment.installmentNumber)}
          </DialogTitle>
        </DialogHeader>

        <div className="space-y-2">
          <Label htmlFor="installmentAmount">Valor</Label>
          <Input
            id="installmentAmount"
            inputMode="numeric"
            value={amount}
            onChange={(e) => setAmount(formatBrlCurrencyInput(e.target.value))}
            placeholder="0,00"
          />
        </div>

        <DialogFooter>
          <Button variant="outline" onClick={() => handleOpenChange(false)}>
            Cancelar
          </Button>
          <Button onClick={handleSubmit} disabled={saving}>
            {saving ? "Salvando..." : "Salvar"}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
