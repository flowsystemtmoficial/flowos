import { useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Doc } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { PaymentStatusBadge } from "./studentBadges";
import {
  isCashPendingApproval,
  hasSubmittedPaymentProof,
  type PaymentDisplayStatus,
} from "@/lib/paymentDisplayStatus";
import { ChevronDown, Loader2, CheckCircle2 } from "lucide-react";
import { cn } from "@/lib/utils";

const STATUS_OPTIONS: { value: PaymentDisplayStatus; label: string }[] = [
  { value: "paid", label: "Pago" },
  { value: "pending", label: "Pendente" },
  { value: "late", label: "Atrasado" },
];

const STATUS_TOAST: Record<PaymentDisplayStatus, string> = {
  paid: "Pagamento confirmado!",
  pending: "Pagamento marcado como pendente.",
  late: "Pagamento marcado como atrasado.",
};

type Props = {
  payment: Doc<"payments">;
  displayStatus: PaymentDisplayStatus;
};

export function PaymentStatusEditor({ payment, displayStatus }: Props) {
  const { token } = useAuth();
  const { toast } = useToast();
  const markAsPaid = useMutation(api.payments.markAsPaid);
  const markAsPending = useMutation(api.payments.markAsPending);
  const markAsLate = useMutation(api.payments.markAsLate);
  const approveCashPayment = useMutation(api.payments.approveCashPayment);

  const [isUpdating, setIsUpdating] = useState(false);

  const handleStatusChange = async (newStatus: PaymentDisplayStatus) => {
    if (!token || newStatus === displayStatus || isUpdating) return;

    setIsUpdating(true);
    try {
      if (newStatus === "paid") {
        if (isCashPendingApproval(payment)) {
          await approveCashPayment({ token, paymentId: payment._id });
        } else {
          await markAsPaid({
            token,
            id: payment._id,
            paidAmount: payment.expectedAmount,
          });
        }
      } else if (newStatus === "pending") {
        await markAsPending({ token, id: payment._id });
      } else {
        await markAsLate({ token, id: payment._id });
      }

      toast({ title: STATUS_TOAST[newStatus] });
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : "Não foi possível alterar o status.";
      toast({
        variant: "destructive",
        title: "Erro ao alterar status",
        description: message,
      });
    } finally {
      setIsUpdating(false);
    }
  };

  return (
    <DropdownMenu>
      <DropdownMenuTrigger
        disabled={isUpdating || !token}
        className={cn(
          "inline-flex items-center gap-1 rounded-md outline-none",
          "focus-visible:ring-2 focus-visible:ring-orange-500/50",
          "disabled:opacity-60 disabled:cursor-not-allowed",
          !isUpdating && token && "cursor-pointer hover:opacity-80",
        )}
      >
        {isUpdating ? (
          <Loader2 className="w-4 h-4 animate-spin text-orange-500" />
        ) : (
          <>
            <PaymentStatusBadge status={displayStatus} />
            {hasSubmittedPaymentProof(payment) && (
              <CheckCircle2 className="w-3.5 h-3.5 text-emerald-500" />
            )}
            <ChevronDown className="w-3 h-3 text-muted-foreground shrink-0" />
          </>
        )}
      </DropdownMenuTrigger>
      <DropdownMenuContent align="start" className="min-w-[140px]">
        {STATUS_OPTIONS.map((option) => (
          <DropdownMenuItem
            key={option.value}
            disabled={option.value === displayStatus}
            onClick={() => void handleStatusChange(option.value)}
            className="text-sm font-medium"
          >
            {option.label}
          </DropdownMenuItem>
        ))}
      </DropdownMenuContent>
    </DropdownMenu>
  );
}
