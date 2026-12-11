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
import { formatInstallmentLabel } from "@/lib/vehicleSales";

type Installment = Doc<"vehicleInstallments">;

type InstallmentAttachProofDialogProps = {
  installment: Installment | null;
  open: boolean;
  onOpenChange: (open: boolean) => void;
};

export function InstallmentAttachProofDialog({
  installment,
  open,
  onOpenChange,
}: InstallmentAttachProofDialogProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const fileInputRef = useRef<HTMLInputElement>(null);
  const attachPaymentProof = useMutation(api.vehicleInstallments.attachPaymentProof);
  const generateUploadUrl = useMutation(api.auth.generateUploadUrl);
  const [proofFile, setProofFile] = useState<File | null>(null);
  const [saving, setSaving] = useState(false);

  const resetForm = () => {
    setProofFile(null);
    if (fileInputRef.current) fileInputRef.current.value = "";
  };

  const handleOpenChange = (next: boolean) => {
    if (!next) resetForm();
    onOpenChange(next);
  };

  const handleSubmit = async () => {
    if (!token || !installment) return;
    if (!proofFile) {
      toast({ title: "Selecione um arquivo", variant: "destructive" });
      return;
    }

    setSaving(true);
    try {
      const postUrl = await generateUploadUrl({ token });
      const result = await fetch(postUrl, {
        method: "POST",
        headers: { "Content-Type": proofFile.type },
        body: proofFile,
      });
      const { storageId } = await result.json();

      await attachPaymentProof({
        token,
        installmentId: installment._id,
        paymentProofStorageId: storageId as Id<"_storage">,
      });

      toast({ title: "Comprovante anexado" });
      handleOpenChange(false);
    } catch (e) {
      toast({
        title: "Erro ao anexar comprovante",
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
            Anexar comprovante — {formatInstallmentLabel(installment.installmentNumber)}
          </DialogTitle>
        </DialogHeader>

        <div className="space-y-2">
          <Label htmlFor="attachProof">Comprovante</Label>
          <Input
            id="attachProof"
            ref={fileInputRef}
            type="file"
            accept="image/*,.pdf"
            onChange={(e) => setProofFile(e.target.files?.[0] ?? null)}
          />
          <p className="text-xs text-muted-foreground">
            Imagem ou PDF. O status da parcela não será alterado.
          </p>
        </div>

        <DialogFooter>
          <Button variant="outline" onClick={() => handleOpenChange(false)}>
            Cancelar
          </Button>
          <Button onClick={handleSubmit} disabled={saving || !proofFile}>
            {saving ? "Enviando..." : "Anexar"}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
