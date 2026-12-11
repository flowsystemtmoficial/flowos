import { useState } from "react";
import { useAction, useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Doc, Id } from "@convex/_generated/dataModel";
import { Button } from "@/components/ui/button";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { displayCurrency } from "@/lib/hideValues";
import { useHideValues } from "@/hooks/use-hide-values";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import {
  formatInstallmentLabel,
  type InstallmentStatus,
} from "@/lib/vehicleSales";
import { MarkInstallmentPaidDialog } from "@/components/vehicle-sales/MarkInstallmentPaidDialog";
import { InstallmentNotesDialog } from "@/components/vehicle-sales/InstallmentNotesDialog";
import { InstallmentAmountDialog } from "@/components/vehicle-sales/InstallmentAmountDialog";
import { InstallmentDueDateDialog } from "@/components/vehicle-sales/InstallmentDueDateDialog";
import { InstallmentAttachProofDialog } from "@/components/vehicle-sales/InstallmentAttachProofDialog";
import { InstallmentPixDialog } from "@/components/vehicle-sales/InstallmentPixDialog";
import {
  Calendar,
  CheckCircle2,
  ChevronDown,
  Loader2,
  MessageCircle,
  Paperclip,
  Pencil,
  QrCode,
  StickyNote,
  Trash2,
} from "lucide-react";

type Installment = Doc<"vehicleInstallments">;

type InstallmentActionsMenuProps = {
  installment: Installment;
  derivedStatus: InstallmentStatus;
  clientPhone?: string | null;
  allInstallments: Installment[];
};

export function InstallmentActionsMenu({
  installment,
  derivedStatus,
  clientPhone,
  allInstallments,
}: InstallmentActionsMenuProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const { hideValues } = useHideValues();
  const [payDialogOpen, setPayDialogOpen] = useState(false);
  const [notesDialogOpen, setNotesDialogOpen] = useState(false);
  const [amountDialogOpen, setAmountDialogOpen] = useState(false);
  const [dueDateDialogOpen, setDueDateDialogOpen] = useState(false);
  const [proofDialogOpen, setProofDialogOpen] = useState(false);
  const [pixDialogOpen, setPixDialogOpen] = useState(false);
  const [chargingWhatsAppId, setChargingWhatsAppId] = useState<Id<"vehicleInstallments"> | null>(
    null,
  );
  const [markingPaidId, setMarkingPaidId] = useState<Id<"vehicleInstallments"> | null>(null);
  const [cancellingId, setCancellingId] = useState<Id<"vehicleInstallments"> | null>(null);

  const prepareWhatsAppCharge = useAction(api.installmentReminders.prepareWhatsAppCharge);
  const markAsPaid = useMutation(api.vehicleInstallments.markAsPaid);
  const cancelInstallment = useMutation(api.vehicleInstallments.cancel);

  const infinityPayAccount = useQuery(
    api.infinityPay.getMyAccount,
    token ? { token } : "skip",
  );
  const pixIntegrationActive = !!infinityPayAccount;
  const hasClientPhone = !!clientPhone?.trim();

  const status = derivedStatus;
  const canManageInstallment = status !== "cancelled";
  const canPayInstallment = status !== "paid" && status !== "cancelled";

  const handleWhatsAppCharge = async () => {
    if (!token) return;
    setChargingWhatsAppId(installment._id);
    try {
      const { waUrl } = await prepareWhatsAppCharge({
        token,
        installmentId: installment._id,
      });
      window.open(waUrl, "_blank", "noopener,noreferrer");
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro ao cobrar no WhatsApp",
        description: error instanceof Error ? error.message : "Tente novamente",
      });
    } finally {
      setChargingWhatsAppId(null);
    }
  };

  const handleMarkAsPaid = async () => {
    if (!token) return;
    const label = formatInstallmentLabel(installment.installmentNumber);
    if (
      !confirm(
        `Marcar ${label} como pago no valor de ${displayCurrency(installment.expectedAmount, hideValues)}?`,
      )
    ) {
      return;
    }

    setMarkingPaidId(installment._id);
    try {
      await markAsPaid({
        token,
        installmentId: installment._id,
        paidAmount: installment.expectedAmount,
        paymentMethod: "other",
      });
      toast({ title: "Parcela marcada como paga" });
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro ao marcar como pago",
        description: error instanceof Error ? error.message : "Tente novamente",
      });
    } finally {
      setMarkingPaidId(null);
    }
  };

  const handleCancelInstallment = async () => {
    if (!token) return;
    const label = formatInstallmentLabel(installment.installmentNumber);
    if (
      !confirm(
        `Excluir ${label} no valor de ${displayCurrency(installment.expectedAmount, hideValues)}? Esta ação não pode ser desfeita.`,
      )
    ) {
      return;
    }

    setCancellingId(installment._id);
    try {
      await cancelInstallment({
        token,
        installmentId: installment._id,
      });
      toast({ title: "Parcela excluída" });
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro ao excluir parcela",
        description: error instanceof Error ? error.message : "Tente novamente",
      });
    } finally {
      setCancellingId(null);
    }
  };

  if (!canManageInstallment) return null;

  return (
    <>
      <DropdownMenu>
        <DropdownMenuTrigger asChild>
          <Button size="sm" variant="outline" className="gap-1">
            Ações
            <ChevronDown className="w-3.5 h-3.5 opacity-70" />
          </Button>
        </DropdownMenuTrigger>
        <DropdownMenuContent align="end">
          <DropdownMenuItem onClick={() => setDueDateDialogOpen(true)}>
            <Calendar className="w-4 h-4 mr-2" />
            Alterar vencimento
          </DropdownMenuItem>
          {canPayInstallment && (
            <>
              <DropdownMenuItem onClick={() => setNotesDialogOpen(true)}>
                <StickyNote className="w-4 h-4 mr-2" />
                Observação
              </DropdownMenuItem>
              <DropdownMenuItem onClick={() => setAmountDialogOpen(true)}>
                <Pencil className="w-4 h-4 mr-2" />
                Alterar valor
              </DropdownMenuItem>
              <DropdownMenuItem
                disabled={markingPaidId === installment._id}
                onClick={() => void handleMarkAsPaid()}
              >
                {markingPaidId === installment._id ? (
                  <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                ) : (
                  <CheckCircle2 className="w-4 h-4 mr-2" />
                )}
                Marcar como pago
              </DropdownMenuItem>
              <DropdownMenuItem onClick={() => setProofDialogOpen(true)}>
                <Paperclip className="w-4 h-4 mr-2" />
                Anexar comprovante
              </DropdownMenuItem>
              <DropdownMenuItem onClick={() => setPayDialogOpen(true)}>
                <CheckCircle2 className="w-4 h-4 mr-2" />
                Pagar
              </DropdownMenuItem>
              {pixIntegrationActive ? (
                <>
                  <DropdownMenuItem onClick={() => setPixDialogOpen(true)}>
                    <QrCode className="w-4 h-4 mr-2 text-primary" />
                    Pix
                  </DropdownMenuItem>
                  <DropdownMenuItem
                    disabled={!hasClientPhone || chargingWhatsAppId === installment._id}
                    title={
                      hasClientPhone
                        ? "Abrir WhatsApp com link de pagamento"
                        : "Cadastre o telefone do cliente"
                    }
                    onClick={() => void handleWhatsAppCharge()}
                  >
                    {chargingWhatsAppId === installment._id ? (
                      <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                    ) : (
                      <MessageCircle className="w-4 h-4 mr-2" />
                    )}
                    WhatsApp
                  </DropdownMenuItem>
                </>
              ) : null}
              <DropdownMenuItem
                className="text-destructive focus:text-destructive"
                disabled={cancellingId === installment._id}
                onClick={() => void handleCancelInstallment()}
              >
                {cancellingId === installment._id ? (
                  <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                ) : (
                  <Trash2 className="w-4 h-4 mr-2" />
                )}
                Excluir parcela
              </DropdownMenuItem>
            </>
          )}
          {status === "paid" && !installment.paymentProofStorageId && (
            <DropdownMenuItem onClick={() => setProofDialogOpen(true)}>
              <Paperclip className="w-4 h-4 mr-2" />
              Anexar comprovante
            </DropdownMenuItem>
          )}
        </DropdownMenuContent>
      </DropdownMenu>

      <InstallmentNotesDialog
        installment={installment}
        open={notesDialogOpen}
        onOpenChange={setNotesDialogOpen}
      />
      <InstallmentAmountDialog
        installment={installment}
        open={amountDialogOpen}
        onOpenChange={setAmountDialogOpen}
      />
      <InstallmentDueDateDialog
        installment={installment}
        allInstallments={allInstallments}
        open={dueDateDialogOpen}
        onOpenChange={setDueDateDialogOpen}
      />
      <InstallmentAttachProofDialog
        installment={installment}
        open={proofDialogOpen}
        onOpenChange={setProofDialogOpen}
      />
      <MarkInstallmentPaidDialog
        installment={installment}
        open={payDialogOpen}
        onOpenChange={setPayDialogOpen}
      />
      <InstallmentPixDialog
        installment={installment}
        open={pixDialogOpen}
        onOpenChange={setPixDialogOpen}
      />
    </>
  );
}
