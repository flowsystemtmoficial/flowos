import { useEffect, useState } from "react";
import QRCode from "qrcode";
import { CheckCircle2, Copy } from "lucide-react";
import { Alert, AlertDescription } from "@/components/ui/alert";
import { useToast } from "@/hooks/use-toast";
import { formatCurrency } from "@/lib/utils";

export type StaticPlanPixData = {
  pixCopiaECola?: string;
  pixKey?: string;
  pixRecipientName?: string;
  pixRecipientCpf?: string;
  pixBank?: string;
  pixIdentifier?: string;
};

type StaticPlanPixPanelProps = {
  pix: StaticPlanPixData;
  primaryColor?: string;
  amountMismatchMessage?: string | null;
  compact?: boolean;
};

export function StaticPlanPixPanel({
  pix,
  primaryColor = "#f97316",
  amountMismatchMessage,
  compact = false,
}: StaticPlanPixPanelProps) {
  const { toast } = useToast();
  const [qrDataUrl, setQrDataUrl] = useState<string | null>(null);
  const [copied, setCopied] = useState(false);
  const code = (pix.pixCopiaECola ?? "").trim();

  useEffect(() => {
    if (!code) {
      setQrDataUrl(null);
      return;
    }
    let cancelled = false;
    QRCode.toDataURL(code, { width: compact ? 200 : 256, margin: 1 })
      .then((url) => {
        if (!cancelled) setQrDataUrl(url);
      })
      .catch(() => {
        if (!cancelled) setQrDataUrl(null);
      });
    return () => {
      cancelled = true;
    };
  }, [code, compact]);

  const copyToClipboard = async (text: string) => {
    try {
      await navigator.clipboard.writeText(text);
      setCopied(true);
      toast({ title: "Copiado!", description: "Código Pix copiado para a área de transferência." });
      setTimeout(() => setCopied(false), 2000);
    } catch {
      toast({
        variant: "destructive",
        title: "Não foi possível copiar",
        description: "Copie manualmente o código.",
      });
    }
  };

  if (!code) return null;

  return (
    <div className="space-y-3">
      {amountMismatchMessage && (
        <Alert variant="destructive" className="border-red-500/20 rounded-xl">
          <AlertDescription className="text-xs">{amountMismatchMessage}</AlertDescription>
        </Alert>
      )}

      {qrDataUrl && (
        <div className="mx-auto flex w-full max-w-[13.5rem] items-center justify-center rounded-xl bg-white p-4 shadow-inner">
          <img
            src={qrDataUrl}
            alt="QR Code Pix"
            className="h-auto w-full max-h-52 object-contain"
          />
        </div>
      )}

      <div className="space-y-2">
        <label className="text-[10px] font-black uppercase tracking-widest text-muted-foreground ml-1">
          Código copia e cola
        </label>
        <div className="relative">
          <textarea
            readOnly
            value={code}
            className="w-full min-w-0 rounded-xl border border-border bg-transparent p-3 pr-12 text-xs font-mono h-20 resize-none break-all focus:outline-none"
          />
          <button
            type="button"
            onClick={() => copyToClipboard(code)}
            className="absolute right-2 bottom-2 p-2 rounded-md text-white transition-colors"
            style={{ backgroundColor: primaryColor }}
            title="Copiar código Pix"
          >
            {copied ? <CheckCircle2 className="w-4 h-4" /> : <Copy className="w-4 h-4" />}
          </button>
        </div>
      </div>
    </div>
  );
}

export function buildStaticPlanPixMismatchMessage(
  estimatedAmount: number,
  planAmount: number,
  isDynamicPix?: boolean,
): string | null {
  if (isDynamicPix) return null;
  if (Math.abs(estimatedAmount - planAmount) < 0.01) return null;
  return `O valor com desconto (${formatCurrency(estimatedAmount)}) difere do Pix do plano (${formatCurrency(planAmount)}). Confirme o valor antes de pagar ou fale com a recepção.`;
}
