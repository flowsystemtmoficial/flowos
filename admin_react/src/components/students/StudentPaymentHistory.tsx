import { useMemo, useState } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Doc, Id } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import { formatCurrency } from "@/lib/utils";
import {
  formatDueDate,
  formatReference,
  getPaymentMethodLabel,
  getPaymentStatusFromRecord,
  getTypeLabel,
} from "@/lib/studentFormatters";
import { PaymentStatusBadge } from "./studentBadges";
import { PaymentStatusEditor } from "./PaymentStatusEditor";
import { PaymentDueDateEditor } from "./PaymentDueDateEditor";
import { PaymentMethodEditor } from "./PaymentMethodEditor";
import { PaymentProofViewer } from "./PaymentProofViewer";
import { Button } from "@/components/ui/button";
import { Calendar, Loader2, RefreshCw } from "lucide-react";

type Props = {
  studentId: Id<"members">;
  limit?: number;
  showTitle?: boolean;
  className?: string;
  editable?: boolean;
};

type TuitionPayment = Doc<"payments"> & { type: "monthly" | "daily" };

function sortPayments(payments: TuitionPayment[]) {
  return [...payments].sort((a, b) => b.referenceMonth.localeCompare(a.referenceMonth));
}

export function StudentPaymentHistory({
  studentId,
  limit,
  showTitle = true,
  className,
  editable = false,
}: Props) {
  const { token } = useAuth();
  const { toast } = useToast();
  const [isGeneratingNext, setIsGeneratingNext] = useState(false);
  const generateNextMonthlyPayments = useMutation(api.members.generateNextMonthlyPayments);
  const payments = useQuery(api.payments.listByStudent, token ? { token, studentId } : "skip");

  const tuitionPayments = useMemo(() => {
    if (!payments) return [];
    const filtered = payments.filter(
      (p): p is TuitionPayment => p.type === "monthly" || p.type === "daily",
    );
    const sorted = sortPayments(filtered);
    return limit ? sorted.slice(0, limit) : sorted;
  }, [payments, limit]);

  const hasPaidMonthly = useMemo(
    () => tuitionPayments.some((p) => p.type === "monthly" && p.status === "paid"),
    [tuitionPayments],
  );

  const handleGenerateNextMonthly = async () => {
    if (!token || isGeneratingNext) return;

    setIsGeneratingNext(true);
    try {
      const result = await generateNextMonthlyPayments({ token, memberId: studentId });
      if (result.created > 0) {
        const months = result.createdMonths.map((m) => formatReference(m)).join(", ");
        toast({
          title: "Mensalidade gerada",
          description:
            result.created === 1
              ? `Cobrança criada para ${months}.`
              : `${result.created} cobranças criadas: ${months}.`,
        });
      } else {
        toast({
          title: "Nada a gerar",
          description: "As próximas mensalidades já estavam criadas.",
        });
      }
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Não foi possível gerar a próxima mensalidade.";
      toast({
        variant: "destructive",
        title: "Erro",
        description: message,
      });
    } finally {
      setIsGeneratingNext(false);
    }
  };

  if (payments === undefined) {
    return (
      <div className={`flex items-center justify-center py-8 ${className ?? ""}`}>
        <Loader2 className="w-6 h-6 animate-spin text-orange-500" />
      </div>
    );
  }

  return (
    <div className={className}>
      {(showTitle || (editable && hasPaidMonthly)) && (
        <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between mb-6">
          {showTitle ? (
            <h3 className="text-sm font-bold text-foreground flex items-center gap-2">
              <Calendar className="w-4 h-4 text-orange-500" />
              Histórico de pagamentos
            </h3>
          ) : (
            <span />
          )}
          {editable && hasPaidMonthly && (
            <Button
              type="button"
              variant="outline"
              size="sm"
              className="shrink-0 border-card-border"
              onClick={() => void handleGenerateNextMonthly()}
              disabled={isGeneratingNext}
            >
              {isGeneratingNext ? (
                <RefreshCw className="w-4 h-4 animate-spin mr-2" />
              ) : (
                <Calendar className="w-4 h-4 mr-2" />
              )}
              Gerar próxima mensalidade
            </Button>
          )}
        </div>
      )}

      {tuitionPayments.length === 0 ? (
        <p className="text-sm text-muted-foreground py-4">Nenhum pagamento registrado.</p>
      ) : (
        <div className="overflow-x-auto">
          <table className="w-full text-left">
            <thead>
              <tr className="border-b border-card-border text-[10px] text-muted-foreground font-bold uppercase tracking-widest">
                <th className="pb-4 px-4">Referência</th>
                <th className="pb-4 px-4">Tipo</th>
                <th className="pb-4 px-4 text-center">Vencimento</th>
                <th className="pb-4 px-4">Valor</th>
                <th className="pb-4 px-4">Método</th>
                <th className="pb-4 px-4">Status</th>
                <th className="pb-4 px-4">Comprovante</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-card-border">
              {tuitionPayments.map((payment) => {
                const displayStatus = getPaymentStatusFromRecord(payment);
                const amount = payment.paidAmount || payment.expectedAmount;
                return (
                  <tr key={payment._id} className="text-sm text-muted-foreground">
                    <td className="py-4 px-4 font-bold text-foreground">
                      {formatReference(payment.referenceMonth)}
                    </td>
                    <td className="py-4 px-4">{getTypeLabel(payment.type)}</td>
                    <td className="py-4 px-4 text-center">
                      {editable ? (
                        <PaymentDueDateEditor payment={payment} />
                      ) : (
                        formatDueDate(payment.dueDate)
                      )}
                    </td>
                    <td className="py-4 px-4">{formatCurrency(amount)}</td>
                    <td className="py-4 px-4">
                      {editable ? (
                        <PaymentMethodEditor payment={payment} />
                      ) : (
                        getPaymentMethodLabel(payment.paymentMethod, payment.notes)
                      )}
                    </td>
                    <td className="py-4 px-4">
                      {editable ? (
                        <PaymentStatusEditor payment={payment} displayStatus={displayStatus} />
                      ) : (
                        <PaymentStatusBadge status={displayStatus} />
                      )}
                    </td>
                    <td className="py-4 px-4">
                      <PaymentProofViewer storageId={payment.paymentProofStorageId} compact />
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}
