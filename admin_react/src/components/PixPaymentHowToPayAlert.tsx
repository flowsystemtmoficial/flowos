import { AlertCircle } from "lucide-react";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { PIX_HOW_TO_PAY_STEPS, getPixExpirationHint } from "@/lib/pixPaymentTips";

type PixPaymentHowToPayAlertProps = {
  /** Pix da listagem admin (/alunos) com prazo longo no MP. */
  longLived?: boolean;
  className?: string;
};

export function PixPaymentHowToPayAlert({
  longLived = false,
  className,
}: PixPaymentHowToPayAlertProps) {
  return (
    <Alert className={className ?? "border-blue-500/25 bg-blue-500/5"}>
      <AlertCircle className="h-4 w-4 text-blue-500" />
      <AlertTitle className="text-sm">Como pagar sem erro no banco</AlertTitle>
      <AlertDescription className="text-xs leading-relaxed space-y-2">
        <p>{getPixExpirationHint(longLived)}</p>
        <ul className="list-disc pl-4 space-y-1">
          {PIX_HOW_TO_PAY_STEPS.map((step) => (
            <li key={step}>{step}</li>
          ))}
        </ul>
      </AlertDescription>
    </Alert>
  );
}
