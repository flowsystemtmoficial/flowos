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
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import {
  getPaymentMethodLabel,
  resolveTuitionPaymentMethod,
  TUITION_PAYMENT_METHOD_OPTIONS,
  type TuitionPaymentMethod,
} from "@/lib/studentFormatters";
import { ChevronDown, Loader2 } from "lucide-react";
import { cn } from "@/lib/utils";

type Props = {
  payment: Doc<"payments">;
};

export function PaymentMethodEditor({ payment }: Props) {
  const { token } = useAuth();
  const { toast } = useToast();
  const updatePayment = useMutation(api.payments.updatePayment);
  const [isUpdating, setIsUpdating] = useState(false);

  const currentMethod = resolveTuitionPaymentMethod(payment.paymentMethod, payment.notes);
  const currentLabel = getPaymentMethodLabel(payment.paymentMethod, payment.notes);
  const canClear =
    currentMethod !== undefined ||
    payment.paymentMethod !== undefined ||
    payment.cashApprovalStatus === "pending" ||
    Boolean(payment.notes?.trim());

  const handleMethodChange = async (newMethod: TuitionPaymentMethod) => {
    if (!token || newMethod === currentMethod || isUpdating) return;

    setIsUpdating(true);
    try {
      await updatePayment({
        token,
        id: payment._id,
        paymentMethod: newMethod,
        ...(newMethod === "partnership"
          ? { notes: "Parceria — mensalidade isenta." }
          : payment.notes?.includes("Parceria")
            ? { notes: "" }
            : {}),
      });
      toast({ title: "Método de pagamento atualizado!" });
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : "Não foi possível alterar o método.";
      toast({
        variant: "destructive",
        title: "Erro ao alterar método",
        description: message,
      });
    } finally {
      setIsUpdating(false);
    }
  };

  const handleClear = async () => {
    if (!token || !canClear || isUpdating) return;

    setIsUpdating(true);
    try {
      await updatePayment({
        token,
        id: payment._id,
        clearPaymentMethod: true,
      });
      toast({ title: "Método de pagamento removido." });
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : "Não foi possível limpar o método.";
      toast({
        variant: "destructive",
        title: "Erro ao limpar método",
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
          "inline-flex items-center gap-0.5 rounded-md px-1 py-0.5 outline-none",
          "focus-visible:ring-2 focus-visible:ring-orange-500/50",
          "disabled:opacity-60 disabled:cursor-not-allowed",
          !isUpdating && token && "cursor-pointer hover:bg-muted/40",
        )}
      >
        {isUpdating ? (
          <Loader2 className="w-4 h-4 animate-spin text-orange-500" />
        ) : (
          <>
            <span>{currentLabel}</span>
            <ChevronDown className="w-3 h-3 text-muted-foreground shrink-0" />
          </>
        )}
      </DropdownMenuTrigger>
      <DropdownMenuContent align="start" className="min-w-[180px]">
        {TUITION_PAYMENT_METHOD_OPTIONS.map((option) => (
          <DropdownMenuItem
            key={option.value}
            disabled={option.value === currentMethod}
            onClick={() => void handleMethodChange(option.value)}
            className="text-sm font-medium"
          >
            {option.label}
          </DropdownMenuItem>
        ))}
        {canClear && (
          <>
            <DropdownMenuSeparator />
            <DropdownMenuItem
              onClick={() => void handleClear()}
              className="text-sm font-medium text-muted-foreground"
            >
              Limpar
            </DropdownMenuItem>
          </>
        )}
      </DropdownMenuContent>
    </DropdownMenu>
  );
}
