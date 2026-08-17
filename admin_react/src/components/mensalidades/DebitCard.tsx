import type { StudentDebitPayment } from "@/lib/studentDebits";
import { formatDebitDate, getPaymentAmount } from "@/lib/studentDebits";
import { formatCurrency } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Loader2 } from "lucide-react";
import { cn } from "@/lib/utils";
import { hasSubmittedPaymentProof } from "@/lib/paymentDisplayStatus";

type Props = {
  payment: StudentDebitPayment;
  onPay: (payment: StudentDebitPayment) => void;
  isPayLoading?: boolean;
  variant?: "upcoming" | "overdue";
};

export function DebitCard({ payment, onPay, isPayLoading, variant = "upcoming" }: Props) {
  const isOverdue = variant === "overdue";
  const hasProof = hasSubmittedPaymentProof(payment);

  return (
    <div
      className={cn(
        "rounded-xl border p-4 space-y-3",
        isOverdue ? "border-destructive/40 bg-destructive/5" : "border-card-border bg-card",
      )}
    >
      <div className="flex items-start justify-between gap-3">
        <div>
          <p className="font-bold text-foreground">Mensalidade</p>
          <p className="text-sm text-muted-foreground mt-1">
            Valor:{" "}
            <span className="font-semibold text-foreground">
              {formatCurrency(getPaymentAmount(payment))}
            </span>
          </p>
          {hasProof && (
            <p className="text-sm text-emerald-500 font-medium mt-1">Comprovante enviado</p>
          )}
        </div>
        <p className="text-sm text-muted-foreground text-right shrink-0">
          Vencimento
          <br />
          <span className={cn("font-semibold", isOverdue && "text-destructive")}>
            {formatDebitDate(payment.dueDate)}
          </span>
        </p>
      </div>
      {!hasProof && (
        <Button
          variant="outline"
          className="w-full text-[#f0edea] bg-[#ff6900] border-[#ff6900] hover:bg-[#ff6900]/90 hover:text-[#f0edea]"
          onClick={() => onPay(payment)}
          disabled={isPayLoading}
        >
          {isPayLoading ? <Loader2 className="w-4 h-4 mr-2 animate-spin" /> : null}
          Pagar agora
        </Button>
      )}
    </div>
  );
}
