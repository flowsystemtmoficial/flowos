import { useState } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { Dialog, DialogContent, DialogDescription, DialogTitle } from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Loader2, QrCode } from "lucide-react";

type PaymentProofViewerProps = {
  storageId?: Id<"_storage"> | string;
  label?: string;
  /** Exibe só um botão compacto (para tabelas). */
  compact?: boolean;
};

export function PaymentProofViewer({
  storageId,
  label = "Comprovante Pix",
  compact = false,
}: PaymentProofViewerProps) {
  const [open, setOpen] = useState(false);
  const proofUrl = useQuery(
    api.auth.getFileUrl,
    storageId ? { storageId: String(storageId) } : "skip",
  );

  if (!storageId) {
    return compact ? <span className="text-muted-foreground">—</span> : null;
  }

  if (compact) {
    return (
      <>
        <Button
          type="button"
          variant="ghost"
          size="sm"
          className="h-8 px-2 text-xs font-semibold text-sky-400 hover:text-sky-300 hover:bg-sky-500/10"
          disabled={proofUrl === undefined}
          onClick={() => setOpen(true)}
        >
          {proofUrl === undefined ? (
            <Loader2 className="w-3.5 h-3.5 animate-spin" />
          ) : proofUrl ? (
            <>
              <QrCode className="w-3.5 h-3.5 mr-1" />
              Ver
            </>
          ) : (
            "—"
          )}
        </Button>

        <Dialog open={open} onOpenChange={setOpen}>
          <DialogContent className="max-w-md border-none bg-transparent p-0 shadow-none sm:max-w-lg [&>button]:text-white">
            <DialogTitle className="sr-only">{label}</DialogTitle>
            <DialogDescription className="sr-only">
              Visualização ampliada do comprovante de pagamento Pix.
            </DialogDescription>
            {proofUrl && (
              <div className="overflow-hidden rounded-2xl border border-white/10 bg-card shadow-2xl">
                <img
                  src={proofUrl}
                  alt={label}
                  className="max-h-[70vh] w-full object-contain bg-black/40"
                />
              </div>
            )}
          </DialogContent>
        </Dialog>
      </>
    );
  }

  return (
    <>
      <div className="rounded-xl border border-sky-500/20 bg-sky-500/5 p-4 space-y-3">
        <div className="flex items-center gap-2 text-sky-400">
          <QrCode className="w-4 h-4 shrink-0" />
          <p className="text-xs font-bold uppercase tracking-widest">{label}</p>
        </div>
        {proofUrl === undefined ? (
          <div className="flex items-center justify-center py-6">
            <Loader2 className="w-5 h-5 animate-spin text-muted-foreground" />
          </div>
        ) : proofUrl ? (
          <button
            type="button"
            onClick={() => setOpen(true)}
            className="block w-full overflow-hidden rounded-lg border border-border bg-black/20 cursor-zoom-in"
          >
            <img src={proofUrl} alt={label} className="max-h-40 w-full object-contain" />
          </button>
        ) : (
          <p className="text-xs text-muted-foreground">Comprovante indisponível.</p>
        )}
        {proofUrl && (
          <Button
            type="button"
            variant="outline"
            size="sm"
            className="w-full text-[10px] font-bold uppercase tracking-widest"
            onClick={() => setOpen(true)}
          >
            Ampliar comprovante
          </Button>
        )}
      </div>

      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent className="max-w-md border-none bg-transparent p-0 shadow-none sm:max-w-lg [&>button]:text-white">
          <DialogTitle className="sr-only">{label}</DialogTitle>
          <DialogDescription className="sr-only">
            Visualização ampliada do comprovante de pagamento Pix.
          </DialogDescription>
          {proofUrl && (
            <div className="overflow-hidden rounded-2xl border border-white/10 bg-card shadow-2xl">
              <img
                src={proofUrl}
                alt={label}
                className="max-h-[70vh] w-full object-contain bg-black/40"
              />
            </div>
          )}
        </DialogContent>
      </Dialog>
    </>
  );
}
