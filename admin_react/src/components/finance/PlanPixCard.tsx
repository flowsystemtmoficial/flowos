import { useEffect, useMemo, useState } from "react";
import QRCode from "qrcode";
import { AlertCircle, CreditCard, Sparkles } from "lucide-react";
import { Textarea } from "@/components/ui/textarea";
import { Alert, AlertDescription } from "@/components/ui/alert";
import { Label } from "@/components/ui/label";
import { Badge } from "@/components/ui/badge";
import { formatCurrency } from "@/lib/utils";
import { buildPixCopiaECola, parsePixEmvAmount, pixEmvAmountMatchesPlan } from "@/lib/pixEmv";
import type { Id } from "@convex/_generated/dataModel";
import type { CtReceiverFormValues } from "@/components/finance/CtPixReceiverForm";

export type PlanPixEntry = {
  planId: Id<"plans">;
  name: string;
  amount: number;
  pixCopiaECola: string;
};

type PlanPixCardProps = {
  plan: PlanPixEntry;
  receiver: CtReceiverFormValues;
  hasDynamicPix: boolean;
  onChange: (planId: Id<"plans">, pixCopiaECola: string) => void;
};

export function PlanPixCard({ plan, receiver, hasDynamicPix, onChange }: PlanPixCardProps) {
  const [pixQrPreview, setPixQrPreview] = useState<string | null>(null);
  const [showLegacyOverride, setShowLegacyOverride] = useState(
    !hasDynamicPix || plan.pixCopiaECola.trim().length > 0,
  );

  const dynamicPreviewCode = useMemo(() => {
    if (!hasDynamicPix || !receiver.pixKey.trim()) return "";
    try {
      return buildPixCopiaECola({
        key: receiver.pixKey.trim(),
        merchantName: receiver.pixRecipientName.trim() || "RECEBEDOR",
        merchantCity: receiver.pixCity.trim() || undefined,
        amount: plan.amount,
        txid: receiver.pixIdentifier.trim() || undefined,
      });
    } catch {
      return "";
    }
  }, [hasDynamicPix, receiver, plan.amount]);

  const displayCode = plan.pixCopiaECola.trim() || dynamicPreviewCode;

  const pixEmvAmount = useMemo(() => parsePixEmvAmount(displayCode), [displayCode]);

  const amountMismatch =
    !hasDynamicPix &&
    plan.pixCopiaECola.trim().length > 0 &&
    pixEmvAmount !== null &&
    !pixEmvAmountMatchesPlan(pixEmvAmount, plan.amount);

  useEffect(() => {
    const code = displayCode.trim();
    if (!code) {
      setPixQrPreview(null);
      return;
    }
    let cancelled = false;
    QRCode.toDataURL(code, { width: 160, margin: 1 })
      .then((url) => {
        if (!cancelled) setPixQrPreview(url);
      })
      .catch(() => {
        if (!cancelled) setPixQrPreview(null);
      });
    return () => {
      cancelled = true;
    };
  }, [displayCode]);

  return (
    <div className="rounded-xl border border-card-border bg-muted/10 p-4 space-y-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex items-center gap-2 min-w-0">
          <CreditCard className="w-4 h-4 text-orange-500 shrink-0" />
          <p className="text-sm font-semibold text-foreground truncate">{plan.name}</p>
        </div>
        <Badge variant="outline" className="text-xs font-bold tabular-nums">
          {formatCurrency(plan.amount)}/mês
        </Badge>
      </div>

      {hasDynamicPix && (
        <div className="flex items-start gap-2 text-[11px] text-emerald-400/90">
          <Sparkles className="w-3.5 h-3.5 shrink-0 mt-0.5" />
          <span>
            Pix gerado automaticamente para {formatCurrency(plan.amount)} na cobrança. Descontos
            usam o valor real do aluno.
          </span>
        </div>
      )}

      {hasDynamicPix && (
        <button
          type="button"
          className="text-[11px] text-muted-foreground underline underline-offset-2 hover:text-foreground"
          onClick={() => setShowLegacyOverride((v) => !v)}
        >
          {showLegacyOverride
            ? "Ocultar código fixo (opcional)"
            : "Substituir com código fixo (opcional)"}
        </button>
      )}

      {(showLegacyOverride || !hasDynamicPix) && (
        <div className="space-y-2">
          <Label className="text-xs font-bold uppercase tracking-wide">
            {hasDynamicPix ? "Código fixo (override legado)" : "Código copia e cola"}
          </Label>
          <Textarea
            value={plan.pixCopiaECola}
            onChange={(e) => onChange(plan.planId, e.target.value)}
            placeholder="00020126580014BR.GOV.BCB.PIX..."
            className="bg-background border-card-border font-mono text-xs min-h-[72px]"
          />
        </div>
      )}

      {amountMismatch && pixEmvAmount !== null && (
        <Alert variant="destructive" className="border-red-500/20">
          <AlertCircle className="h-4 w-4" />
          <AlertDescription className="text-xs">
            O valor no código Pix ({formatCurrency(pixEmvAmount)}) difere do plano (
            {formatCurrency(plan.amount)}).
          </AlertDescription>
        </Alert>
      )}

      {pixQrPreview && (
        <div className="flex justify-center">
          <div className="rounded-xl bg-white p-2 shadow-inner">
            <img
              src={pixQrPreview}
              alt={`QR Code Pix ${plan.name}`}
              className="w-32 h-32 object-contain"
            />
          </div>
        </div>
      )}
    </div>
  );
}
