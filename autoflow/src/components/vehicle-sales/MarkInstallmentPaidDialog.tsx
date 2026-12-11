import { useRef, useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Doc, Id } from "@convex/_generated/dataModel";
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
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import {
  formatBrlCurrencyFromNumber,
  formatBrlCurrencyInput,
  parseBrlCurrencyInput,
} from "@/lib/currencyInput";
import {
  formatInstallmentLabel,
  PAYMENT_METHOD_LABELS,
  type PaymentMethod,
} from "@/lib/vehicleSales";

type Installment = Doc<"vehicleInstallments">;

type MarkInstallmentPaidDialogProps = {
  installment: Installment | null;
  open: boolean;
  onOpenChange: (open: boolean) => void;
};

export function MarkInstallmentPaidDialog({
  installment,
  open,
  onOpenChange,
}: MarkInstallmentPaidDialogProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const fileInputRef = useRef<HTMLInputElement>(null);
  const markAsPaid = useMutation(api.vehicleInstallments.markAsPaid);
  const generateUploadUrl = useMutation(api.auth.generateUploadUrl);

  const [paidAmount, setPaidAmount] = useState("");
  const [paymentMethod, setPaymentMethod] = useState<PaymentMethod>("pix");
  const [proofFile, setProofFile] = useState<File | null>(null);
  const [saving, setSaving] = useState(false);

  const resetForm = () => {
    setPaidAmount("");
    setPaymentMethod("pix");
    setProofFile(null);
    if (fileInputRef.current) fileInputRef.current.value = "";
  };

  const handleOpenChange = (next: boolean) => {
    if (!next) resetForm();
    if (next && installment) {
      setPaidAmount(formatBrlCurrencyFromNumber(installment.expectedAmount));
    }
    onOpenChange(next);
  };

  const handleSubmit = async () => {
    if (!token || !installment) return;
    setSaving(true);
    try {
      let paymentProofStorageId: Id<"_storage"> | undefined;
      if (proofFile) {
        const postUrl = await generateUploadUrl({ token });
        const result = await fetch(postUrl, {
          method: "POST",
          headers: { "Content-Type": proofFile.type },
          body: proofFile,
        });
        const { storageId } = await result.json();
        paymentProofStorageId = storageId as Id<"_storage">;
      }

      await markAsPaid({
        token,
        installmentId: installment._id,
        paidAmount: parseBrlCurrencyInput(paidAmount) || installment.expectedAmount,
        paymentMethod,
        paymentProofStorageId,
      });

      toast({ title: "Pagamento registrado" });
      handleOpenChange(false);
    } catch (e) {
      toast({
        title: "Erro ao registrar pagamento",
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
      <DialogContent fullscreenMobile>
        <DialogHeader>
          <DialogTitle>
            Registrar pagamento — {formatInstallmentLabel(installment.installmentNumber)}
          </DialogTitle>
        </DialogHeader>

        <div className="space-y-4">
          <div className="space-y-2">
            <Label htmlFor="paidAmount">Valor pago</Label>
            <Input
              id="paidAmount"
              inputMode="numeric"
              value={paidAmount}
              onChange={(e) => setPaidAmount(formatBrlCurrencyInput(e.target.value))}
            />
          </div>

          <div className="space-y-2">
            <Label>Método de pagamento</Label>
            <Select
              value={paymentMethod}
              onValueChange={(v) => setPaymentMethod(v as PaymentMethod)}
            >
              <SelectTrigger>
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                {Object.entries(PAYMENT_METHOD_LABELS).map(([key, label]) => (
                  <SelectItem key={key} value={key}>
                    {label}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </div>

          <div className="space-y-2">
            <Label htmlFor="proof">Comprovante (opcional)</Label>
            <Input
              id="proof"
              ref={fileInputRef}
              type="file"
              accept="image/*,.pdf"
              onChange={(e) => setProofFile(e.target.files?.[0] ?? null)}
            />
          </div>
        </div>

        <DialogFooter>
          <Button variant="outline" onClick={() => handleOpenChange(false)}>
            Cancelar
          </Button>
          <Button onClick={handleSubmit} disabled={saving}>
            {saving ? "Salvando..." : "Confirmar pagamento"}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
