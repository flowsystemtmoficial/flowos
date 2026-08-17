import { useEffect, useState } from "react";
import QRCode from "qrcode";
import { AlertCircle, CheckCircle2, Copy } from "lucide-react";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { Button } from "@/components/ui/button";
import { formatCurrency } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";
import type { PixCheckoutData } from "../portalTypes";

type ChatPixCheckoutWidgetProps = {
  checkout: PixCheckoutData | null;
  primaryColor: string;
  onBack?: () => void;
  onDone?: () => void;
};

export function ChatPixCheckoutWidget({
  checkout,
  primaryColor,
  onBack,
  onDone,
}: ChatPixCheckoutWidgetProps) {
  const { toast } = useToast();
  const [qrDataUrl, setQrDataUrl] = useState<string | null>(null);
  const [copied, setCopied] = useState(false);

  const pixCode = checkout?.pixQrCode?.trim();
  const showStaticPix = Boolean(pixCode && checkout?.hasStaticPix && !checkout.pixError);

  useEffect(() => {
    if (!pixCode || checkout?.pixError) {
      setQrDataUrl(null);
      return;
    }
    let cancelled = false;
    QRCode.toDataURL(pixCode, { width: 256, margin: 1 })
      .then((url) => {
        if (!cancelled) setQrDataUrl(url);
      })
      .catch(() => {
        if (!cancelled) setQrDataUrl(null);
      });
    return () => {
      cancelled = true;
    };
  }, [pixCode, checkout?.pixError]);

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

  if (!checkout) {
    return <p className="text-sm text-muted-foreground">Nenhum pagamento em andamento.</p>;
  }

  return (
    <div className="space-y-4">
      {checkout.pixError && (
        <Alert variant="destructive" className="border-red-500/20">
          <AlertCircle className="h-4 w-4" />
          <AlertTitle>Pagamento indisponível</AlertTitle>
          <AlertDescription>{checkout.pixError}</AlertDescription>
        </Alert>
      )}

      {!checkout.hasStaticPix && !checkout.pixError && (
        <Alert variant="destructive" className="border-red-500/20">
          <AlertCircle className="h-4 w-4" />
          <AlertTitle>Pix indisponível</AlertTitle>
          <AlertDescription>
            Este plano ainda não tem Pix configurado. Fale com a recepção da academia.
          </AlertDescription>
        </Alert>
      )}

      <div className="rounded-xl border border-white/10 p-4 text-center">
        <p className="text-xs font-bold uppercase text-muted-foreground">Valor</p>
        <p className="text-2xl font-black" style={{ color: primaryColor }}>
          {formatCurrency(checkout.amount)}
        </p>
        {checkout.studentName && (
          <p className="mt-1 text-sm text-muted-foreground">{checkout.studentName}</p>
        )}
      </div>

      {showStaticPix && (
        <>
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
            <label className="text-xs font-semibold uppercase tracking-wider text-muted-foreground">
              Código copia e cola
            </label>
            <div className="relative">
              <textarea
                readOnly
                value={pixCode ?? ""}
                className="w-full min-w-0 rounded-lg border border-white/10 bg-transparent p-3 pr-12 text-xs font-mono h-24 resize-none break-all focus:outline-none"
              />
              <button
                type="button"
                onClick={() => pixCode && copyToClipboard(pixCode)}
                className="absolute right-2 bottom-2 p-2 rounded-md text-white transition-colors"
                style={{ backgroundColor: primaryColor }}
                title="Copiar código Pix"
              >
                {copied ? <CheckCircle2 className="w-4 h-4" /> : <Copy className="w-4 h-4" />}
              </button>
            </div>
          </div>
        </>
      )}

      <div className="flex flex-col gap-2">
        {onBack && (
          <Button type="button" variant="ghost" size="sm" className="w-full" onClick={onBack}>
            Voltar
          </Button>
        )}
        {onDone && (
          <Button
            type="button"
            className="w-full rounded-xl text-white"
            style={{ backgroundColor: primaryColor }}
            onClick={onDone}
          >
            Voltar ao menu
          </Button>
        )}
      </div>
    </div>
  );
}
