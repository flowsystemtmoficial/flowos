import { useState } from "react";
import { useAction, useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Doc, Id } from "@convex/_generated/dataModel";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { Badge } from "@/components/ui/badge";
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
  INSTALLMENT_STATUS_LABELS,
  installmentStatusBadgeVariant,
  type InstallmentStatus,
} from "@/lib/vehicleSales";
import { PaymentProofLink } from "./PaymentProofLink";
import { MarkInstallmentPaidDialog } from "./MarkInstallmentPaidDialog";
import { InstallmentNotesDialog } from "./InstallmentNotesDialog";
import { InstallmentAmountDialog } from "./InstallmentAmountDialog";
import { InstallmentDueDateDialog } from "./InstallmentDueDateDialog";
import { InstallmentAttachProofDialog } from "./InstallmentAttachProofDialog";
import { InstallmentPixDialog } from "./InstallmentPixDialog";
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

type InstallmentTableProps = {
  installments: Installment[];
  readOnly?: boolean;
  clientPhone?: string | null;
};

function formatDueDate(iso: string) {
  const [y, m, d] = iso.split("-").map(Number);
  return format(new Date(y, m - 1, d), "dd/MM/yyyy", { locale: ptBR });
}

export function InstallmentTable({
  installments,
  readOnly,
  clientPhone,
}: InstallmentTableProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const [payDialogOpen, setPayDialogOpen] = useState(false);
  const [notesDialogOpen, setNotesDialogOpen] = useState(false);
  const [amountDialogOpen, setAmountDialogOpen] = useState(false);
  const [dueDateDialogOpen, setDueDateDialogOpen] = useState(false);
  const [proofDialogOpen, setProofDialogOpen] = useState(false);
  const [pixDialogOpen, setPixDialogOpen] = useState(false);
  const [selected, setSelected] = useState<Installment | null>(null);
  const [chargingWhatsAppId, setChargingWhatsAppId] = useState<Id<"vehicleInstallments"> | null>(
    null,
  );
  const [markingPaidId, setMarkingPaidId] = useState<Id<"vehicleInstallments"> | null>(null);
  const [cancellingId, setCancellingId] = useState<Id<"vehicleInstallments"> | null>(null);
  const { hideValues } = useHideValues();
  const prepareWhatsAppCharge = useAction(api.installmentReminders.prepareWhatsAppCharge);
  const markAsPaid = useMutation(api.vehicleInstallments.markAsPaid);
  const cancelInstallment = useMutation(api.vehicleInstallments.cancel);

  const infinityPayAccount = useQuery(
    api.infinityPay.getMyAccount,
    token ? { token } : "skip",
  );
  const pixIntegrationActive = !!infinityPayAccount;
  const hasClientPhone = !!clientPhone?.trim();

  const handleWhatsAppCharge = async (installment: Installment) => {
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

  const handleMarkAsPaid = async (installment: Installment) => {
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

  const handleCancelInstallment = async (installment: Installment) => {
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

  if (installments.length === 0) {
    return (
      <p className="text-sm text-muted-foreground py-4">Nenhuma parcela registrada.</p>
    );
  }

  const canManageInstallment = (status: InstallmentStatus) => status !== "cancelled";
  const canPayInstallment = (status: InstallmentStatus) =>
    status !== "paid" && status !== "cancelled";

  return (
    <>
      <div className="max-w-full overflow-x-auto rounded-xl border">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b bg-muted/40 text-left">
              <th className="px-3 py-2 font-medium">Parcela</th>
              <th className="px-3 py-2 font-medium">Vencimento</th>
              <th className="px-3 py-2 font-medium">Valor</th>
              <th className="px-3 py-2 font-medium">Status</th>
              <th className="px-3 py-2 font-medium min-w-[8rem]">Observação</th>
              <th className="px-3 py-2 font-medium">Comprovante</th>
              {!readOnly && <th className="px-3 py-2 font-medium whitespace-nowrap">Ações</th>}
            </tr>
          </thead>
          <tbody>
            {installments.map((installment) => {
              const status = installment.status as InstallmentStatus;
              return (
                <tr key={installment._id} className="border-b last:border-0">
                  <td className="px-3 py-2">
                    {formatInstallmentLabel(installment.installmentNumber)}
                  </td>
                  <td className="px-3 py-2">{formatDueDate(installment.dueDate)}</td>
                  <td className="px-3 py-2">
                    {displayCurrency(installment.expectedAmount, hideValues)}
                    {status === "paid" && installment.paidAmount !== installment.expectedAmount && (
                      <span className="block text-xs text-muted-foreground">
                        Pago: {displayCurrency(installment.paidAmount, hideValues)}
                      </span>
                    )}
                  </td>
                  <td className="px-3 py-2">
                    <Badge variant={installmentStatusBadgeVariant(status)}>
                      {INSTALLMENT_STATUS_LABELS[status]}
                    </Badge>
                  </td>
                  <td className="px-3 py-2 max-w-[12rem]">
                    {installment.notes ? (
                      <span
                        className="block truncate text-muted-foreground"
                        title={installment.notes}
                      >
                        {installment.notes}
                      </span>
                    ) : (
                      <span className="text-muted-foreground">—</span>
                    )}
                  </td>
                  <td className="px-3 py-2">
                    {installment.paymentProofStorageId ? (
                      <PaymentProofLink storageId={installment.paymentProofStorageId} />
                    ) : (
                      <span className="text-muted-foreground">—</span>
                    )}
                  </td>
                  {!readOnly && (
                    <td className="px-3 py-2">
                      {canManageInstallment(status) && (
                        <DropdownMenu>
                          <DropdownMenuTrigger asChild>
                            <Button size="sm" variant="outline" className="gap-1">
                              Ações
                              <ChevronDown className="w-3.5 h-3.5 opacity-70" />
                            </Button>
                          </DropdownMenuTrigger>
                          <DropdownMenuContent align="end">
                            <DropdownMenuItem
                              onClick={() => {
                                setSelected(installment);
                                setDueDateDialogOpen(true);
                              }}
                            >
                              <Calendar className="w-4 h-4 mr-2" />
                              Alterar vencimento
                            </DropdownMenuItem>
                            {canPayInstallment(status) && (
                              <>
                                <DropdownMenuItem
                                  onClick={() => {
                                    setSelected(installment);
                                    setNotesDialogOpen(true);
                                  }}
                                >
                                  <StickyNote className="w-4 h-4 mr-2" />
                                  Observação
                                </DropdownMenuItem>
                                <DropdownMenuItem
                                  onClick={() => {
                                    setSelected(installment);
                                    setAmountDialogOpen(true);
                                  }}
                                >
                                  <Pencil className="w-4 h-4 mr-2" />
                                  Alterar valor
                                </DropdownMenuItem>
                                <DropdownMenuItem
                                  disabled={markingPaidId === installment._id}
                                  onClick={() => void handleMarkAsPaid(installment)}
                                >
                                  {markingPaidId === installment._id ? (
                                    <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                                  ) : (
                                    <CheckCircle2 className="w-4 h-4 mr-2" />
                                  )}
                                  Marcar como pago
                                </DropdownMenuItem>
                                <DropdownMenuItem
                                  onClick={() => {
                                    setSelected(installment);
                                    setProofDialogOpen(true);
                                  }}
                                >
                                  <Paperclip className="w-4 h-4 mr-2" />
                                  Anexar comprovante
                                </DropdownMenuItem>
                                <DropdownMenuItem
                                  onClick={() => {
                                    setSelected(installment);
                                    setPayDialogOpen(true);
                                  }}
                                >
                                  <CheckCircle2 className="w-4 h-4 mr-2" />
                                  Pagar
                                </DropdownMenuItem>
                                {pixIntegrationActive ? (
                                  <>
                                    <DropdownMenuItem
                                      onClick={() => {
                                        setSelected(installment);
                                        setPixDialogOpen(true);
                                      }}
                                    >
                                      <QrCode className="w-4 h-4 mr-2 text-primary" />
                                      Pix
                                    </DropdownMenuItem>
                                    <DropdownMenuItem
                                      disabled={
                                        !hasClientPhone || chargingWhatsAppId === installment._id
                                      }
                                      title={
                                        hasClientPhone
                                          ? "Abrir WhatsApp com link de pagamento"
                                          : "Cadastre o telefone do cliente"
                                      }
                                      onClick={() => void handleWhatsAppCharge(installment)}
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
                                  onClick={() => void handleCancelInstallment(installment)}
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
                              <DropdownMenuItem
                                onClick={() => {
                                  setSelected(installment);
                                  setProofDialogOpen(true);
                                }}
                              >
                                <Paperclip className="w-4 h-4 mr-2" />
                                Anexar comprovante
                              </DropdownMenuItem>
                            )}
                          </DropdownMenuContent>
                        </DropdownMenu>
                      )}
                    </td>
                  )}
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>

      <InstallmentNotesDialog
        installment={selected}
        open={notesDialogOpen}
        onOpenChange={setNotesDialogOpen}
      />

      <InstallmentAmountDialog
        installment={selected}
        open={amountDialogOpen}
        onOpenChange={setAmountDialogOpen}
      />

      <InstallmentDueDateDialog
        installment={selected}
        allInstallments={installments}
        open={dueDateDialogOpen}
        onOpenChange={setDueDateDialogOpen}
      />

      <InstallmentAttachProofDialog
        installment={selected}
        open={proofDialogOpen}
        onOpenChange={setProofDialogOpen}
      />

      <MarkInstallmentPaidDialog
        installment={selected}
        open={payDialogOpen}
        onOpenChange={setPayDialogOpen}
      />

      <InstallmentPixDialog
        installment={selected}
        open={pixDialogOpen}
        onOpenChange={setPixDialogOpen}
      />
    </>
  );
}
