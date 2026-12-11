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
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { formatInstallmentLabel } from "@/lib/vehicleSales";

type Installment = Doc<"vehicleInstallments">;

type InstallmentNotesDialogProps = {
  installment: Installment | null;
  open: boolean;
  onOpenChange: (open: boolean) => void;
};

export function InstallmentNotesDialog({
  installment,
  open,
  onOpenChange,
}: InstallmentNotesDialogProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const updateInstallment = useMutation(api.vehicleInstallments.update);
  const [notes, setNotes] = useState("");
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (open && installment) {
      setNotes(installment.notes ?? "");
    }
  }, [open, installment]);

  const handleOpenChange = (next: boolean) => {
    if (!next) setNotes("");
    onOpenChange(next);
  };

  const handleSubmit = async () => {
    if (!token || !installment) return;

    setSaving(true);
    try {
      await updateInstallment({
        token,
        installmentId: installment._id,
        notes: notes.trim() || undefined,
      });
      toast({ title: "Observação salva" });
      handleOpenChange(false);
    } catch (e) {
      toast({
        title: "Erro ao salvar observação",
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
            Observação — {formatInstallmentLabel(installment.installmentNumber)}
          </DialogTitle>
        </DialogHeader>

        <div className="space-y-2">
          <Label htmlFor="installmentNotes">Observação</Label>
          <Textarea
            id="installmentNotes"
            value={notes}
            onChange={(e) => setNotes(e.target.value)}
            placeholder="Anotações sobre esta parcela..."
            rows={4}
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
