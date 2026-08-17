import { Loader2, RefreshCw, XCircle } from "lucide-react";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";
import {
  portalRegistrationPrimaryButtonStyle,
  portalRegistrationTint,
} from "@/components/portal/registrationPortalUi";

type RegistrationPaymentActionsProps = {
  primaryColor: string;
  onVerifyPayment?: () => void;
  onCancelPayment?: () => void;
  onCancelRegistration?: () => void;
  showVerifyPayment?: boolean;
  showCancelPayment?: boolean;
  showCancelRegistration?: boolean;
  isChecking?: boolean;
  isCancellingPayment?: boolean;
  isCancellingRegistration?: boolean;
  verifyDisabled?: boolean;
  cancelPaymentDisabled?: boolean;
  cancelRegistrationDisabled?: boolean;
};

export function RegistrationPaymentActions({
  primaryColor,
  onVerifyPayment,
  onCancelPayment,
  onCancelRegistration,
  showVerifyPayment = false,
  showCancelPayment = false,
  showCancelRegistration = false,
  isChecking = false,
  isCancellingPayment = false,
  isCancellingRegistration = false,
  verifyDisabled = false,
  cancelPaymentDisabled = false,
  cancelRegistrationDisabled = false,
}: RegistrationPaymentActionsProps) {
  const hasPaymentActions = showVerifyPayment || showCancelPayment;
  const hasAnyAction = hasPaymentActions || showCancelRegistration;

  if (!hasAnyAction) return null;

  return (
    <div className="overflow-hidden rounded-2xl border border-white/10 bg-white/[0.03] shadow-[inset_0_1px_0_0_rgba(255,255,255,0.06)]">
      {hasPaymentActions && (
        <div className="flex flex-col gap-2 p-3">
          {showVerifyPayment && onVerifyPayment && (
            <Button
              type="button"
              className="h-11 w-full gap-2 rounded-xl border-0 text-sm font-semibold text-white shadow-none transition-transform active:scale-[0.98]"
              style={portalRegistrationPrimaryButtonStyle(primaryColor)}
              onClick={() => void onVerifyPayment()}
              disabled={
                verifyDisabled || isChecking || isCancellingPayment || isCancellingRegistration
              }
            >
              {isChecking ? (
                <Loader2 className="h-4 w-4 shrink-0 animate-spin" />
              ) : (
                <RefreshCw className="h-4 w-4 shrink-0" />
              )}
              Verificar pagamento
            </Button>
          )}

          {showCancelPayment && onCancelPayment && (
            <Button
              type="button"
              variant="outline"
              className={cn(
                "h-10 w-full gap-2 rounded-xl border text-sm font-medium transition-colors",
                "border-red-500/25 bg-red-500/[0.06] text-red-300",
                "hover:border-red-500/40 hover:bg-red-500/12 hover:text-red-200",
              )}
              onClick={() => void onCancelPayment()}
              disabled={
                cancelPaymentDisabled ||
                isCancellingPayment ||
                isChecking ||
                isCancellingRegistration
              }
            >
              {isCancellingPayment ? (
                <Loader2 className="h-4 w-4 shrink-0 animate-spin" />
              ) : (
                <XCircle className="h-4 w-4 shrink-0 opacity-90" />
              )}
              Cancelar pagamento
            </Button>
          )}
        </div>
      )}

      {showCancelRegistration && onCancelRegistration && (
        <>
          {hasPaymentActions && <div className="h-px bg-white/8" />}
          <button
            type="button"
            className={cn(
              "flex w-full items-center justify-center gap-2 px-3 py-3 text-xs font-medium transition-colors",
              "text-muted-foreground hover:bg-white/[0.04] hover:text-red-300",
              "disabled:pointer-events-none disabled:opacity-40",
            )}
            onClick={onCancelRegistration}
            disabled={
              cancelRegistrationDisabled ||
              isCancellingRegistration ||
              isCancellingPayment ||
              isChecking
            }
          >
            {isCancellingRegistration ? (
              <Loader2
                className="h-3.5 w-3.5 shrink-0 animate-spin"
                style={{ color: portalRegistrationTint(primaryColor, 0.9) }}
              />
            ) : (
              <XCircle className="h-3.5 w-3.5 shrink-0 opacity-70" />
            )}
            Cancelar cadastro
          </button>
        </>
      )}
    </div>
  );
}

/** Botão isolado para fluxos sem Pix (dinheiro, parceria, antes do QR). */
export function RegistrationCancelRegistrationButton({
  primaryColor,
  onClick,
  disabled,
  isLoading,
}: {
  primaryColor: string;
  onClick: () => void;
  disabled?: boolean;
  isLoading?: boolean;
}) {
  return (
    <button
      type="button"
      className={cn(
        "flex h-11 w-full items-center justify-center gap-2 rounded-xl border border-white/10",
        "bg-white/[0.03] text-xs font-medium text-muted-foreground transition-colors",
        "hover:border-red-500/20 hover:bg-red-500/[0.06] hover:text-red-300",
        "disabled:pointer-events-none disabled:opacity-40",
      )}
      onClick={onClick}
      disabled={disabled || isLoading}
    >
      {isLoading ? (
        <Loader2
          className="h-3.5 w-3.5 shrink-0 animate-spin"
          style={{ color: portalRegistrationTint(primaryColor, 0.9) }}
        />
      ) : (
        <XCircle className="h-3.5 w-3.5 shrink-0 opacity-70" />
      )}
      Cancelar cadastro
    </button>
  );
}
