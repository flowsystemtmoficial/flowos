import { useCallback, useEffect, useState } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import {
  subscribePaymentApproval,
  type PaymentApprovalRequest,
  type PaymentApprovalType,
} from "@/lib/notification-payment-approval";
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog";

function getApprovalDescription(
  studentName: string | undefined,
  approvalType: PaymentApprovalType,
): string {
  const name = studentName ?? "este aluno";
  if (approvalType === "cash") {
    return `Confirmar o pagamento em dinheiro de ${name}? O aluno será ativado após a aprovação.`;
  }
  return `Marcar o pagamento de ${name} como pago?`;
}

export function PaymentApprovalFromNotification() {
  const { token } = useAuth();
  const { toast } = useToast();
  const [request, setRequest] = useState<PaymentApprovalRequest | null>(null);
  const [isSubmitting, setIsSubmitting] = useState(false);

  const approveCashPayment = useMutation(api.members.approveCashPayment);
  const updatePaymentStatus = useMutation(api.members.updatePaymentStatus);

  const student = useQuery(
    api.members.getById,
    request && token ? { id: request.studentId as Id<"members">, token } : "skip",
  );

  useEffect(() => {
    return subscribePaymentApproval((nextRequest) => {
      setRequest(nextRequest);
    });
  }, []);

  const closeDialog = useCallback(() => {
    if (isSubmitting) return;
    setRequest(null);
  }, [isSubmitting]);

  const handleConfirm = async () => {
    if (!token || !request) return;

    setIsSubmitting(true);
    try {
      if (request.approvalType === "cash") {
        await approveCashPayment({
          token,
          studentId: request.studentId as Id<"members">,
        });
      } else {
        await updatePaymentStatus({
          token,
          id: request.studentId as Id<"members">,
          status: "paid",
        });
      }

      toast({
        title: "Pagamento aprovado",
        description: "O pagamento do aluno foi confirmado com sucesso.",
      });
      setRequest(null);
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Não foi possível aprovar o pagamento.";
      toast({
        variant: "destructive",
        title: "Erro ao aprovar",
        description: message,
      });
    } finally {
      setIsSubmitting(false);
    }
  };

  const studentName = request?.studentName ?? student?.name;
  const open = request !== null;

  return (
    <AlertDialog
      open={open}
      onOpenChange={(nextOpen) => {
        if (!nextOpen) closeDialog();
      }}
    >
      <AlertDialogContent className="bg-card border-card-border text-foreground">
        <AlertDialogHeader>
          <AlertDialogTitle className="text-xl font-bold">Aprovar pagamento</AlertDialogTitle>
          <AlertDialogDescription className="text-muted-foreground">
            {request ? getApprovalDescription(studentName, request.approvalType) : ""}
          </AlertDialogDescription>
        </AlertDialogHeader>
        <AlertDialogFooter>
          <AlertDialogCancel disabled={isSubmitting}>Cancelar</AlertDialogCancel>
          <AlertDialogAction
            disabled={isSubmitting}
            onClick={(event) => {
              event.preventDefault();
              void handleConfirm();
            }}
            className="bg-green-600 hover:bg-green-700"
          >
            {isSubmitting ? "Aprovando..." : "Confirmar pagamento"}
          </AlertDialogAction>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  );
}
