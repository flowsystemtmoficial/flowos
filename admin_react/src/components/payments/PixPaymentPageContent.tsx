import { QrCode, Loader2 } from "lucide-react";
import { Link } from "wouter";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { Button } from "@/components/ui/button";
import { StaticPlanPixPanel } from "@/components/StaticPlanPixPanel";
import { formatCurrency } from "@/lib/utils";

export type PixPaymentData = {
  qr_code: string;
  qr_code_base64?: string;
  pixError?: string;
  hasStaticPix?: boolean;
};

type PixPaymentPageContentProps = {
  amount: number;
  paymentLabel?: string;
  description?: string;
  pixCode?: string;
  pixError?: string | null;
  isLoading?: boolean;
  backHref?: string;
  backLabel?: string;
  showBackButton?: boolean;
  confirmHref?: string;
};

const DEFAULT_DESCRIPTION =
  "Escaneie o QR Code ou copie o código Pix do plano. Confirme o pagamento manualmente após o aluno enviar o comprovante.";

export function PixPaymentPageContent({
  amount,
  paymentLabel = "Pagamento via Pix",
  description = DEFAULT_DESCRIPTION,
  pixCode,
  pixError,
  isLoading = false,
  backHref,
  backLabel = "Voltar",
  showBackButton = true,
  confirmHref,
}: PixPaymentPageContentProps) {
  const errorMessage = pixError?.trim() || undefined;
  const code = pixCode?.trim();

  return (
    <div className="space-y-6">
      <div className="space-y-2">
        <div className="flex items-center gap-2">
          <QrCode className="w-5 h-5 shrink-0 text-blue-500" />
          <h2 className="text-xl font-bold text-foreground">{paymentLabel}</h2>
        </div>
        <p className="text-sm text-muted-foreground leading-relaxed">{description}</p>
        <p className="text-sm font-semibold text-foreground">Valor: {formatCurrency(amount)}</p>
      </div>

      <div className="flex w-full min-w-0 flex-col items-center gap-4">
        {isLoading ? (
          <div className="flex items-center justify-center gap-2 py-12 text-sm text-muted-foreground">
            <Loader2 className="h-5 w-5 animate-spin" />
            Gerando Pix…
          </div>
        ) : errorMessage ? (
          <Alert variant="destructive" className="w-full">
            <AlertTitle>Pix indisponível</AlertTitle>
            <AlertDescription>{errorMessage}</AlertDescription>
          </Alert>
        ) : code ? (
          <>
            <StaticPlanPixPanel pix={{ pixCopiaECola: code }} amountMismatchMessage={null} />
            {confirmHref ? (
              <Link href={confirmHref}>
                <Button className="w-full">Confirmar pagamento</Button>
              </Link>
            ) : null}
          </>
        ) : (
          <Alert className="w-full">
            <AlertTitle>Pix não configurado</AlertTitle>
            <AlertDescription>
              Configure o Pix no plano em Planos (campo copia e cola Pix).
            </AlertDescription>
          </Alert>
        )}
      </div>

      {showBackButton && backHref ? (
        <Link href={backHref}>
          <Button className="w-full" variant="outline">
            {backLabel}
          </Button>
        </Link>
      ) : null}
    </div>
  );
}
