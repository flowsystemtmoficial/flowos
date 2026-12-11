import { useState } from "react";
import { useAction, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Doc } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import QRCode from "qrcode";
import {
  Dialog,
  DialogContent,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { formatInstallmentLabel } from "@/lib/vehicleSales";

type Installment = Doc<"vehicleInstallments">;

type InstallmentPixDialogProps = {
  installment: Installment | null;
  open: boolean;
  onOpenChange: (open: boolean) => void;
};

export function InstallmentPixDialog({
  installment,
  open,
  onOpenChange,
}: InstallmentPixDialogProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const createPixCheckoutForInstallment = useAction(
    api.infinityPay.createPixCheckoutForInstallment,
  );
  const refreshPaymentStatus = useAction(api.infinityPay.refreshPaymentStatusForInstallment);
  const latestCharge = useQuery(
    api.infinityPay.getLatestChargeForInstallment,
    token && installment && open ? { token, installmentId: installment._id } : "skip",
  );

  const [creatingPix, setCreatingPix] = useState(false);
  const [refreshingStatus, setRefreshingStatus] = useState(false);
  const [pixCheckoutUrl, setPixCheckoutUrl] = useState<string | null>(null);
  const [pixQrDataUrl, setPixQrDataUrl] = useState<string | null>(null);

  const resetForm = () => {
    setPixCheckoutUrl(null);
    setPixQrDataUrl(null);
  };

  const handleOpenChange = (next: boolean) => {
    if (!next) resetForm();
    onOpenChange(next);
  };

  const handleCreatePix = async () => {
    if (!token || !installment) return;
    setCreatingPix(true);
    try {
      const result = await createPixCheckoutForInstallment({
        token,
        installmentId: installment._id,
      });
      setPixCheckoutUrl(result.checkoutUrl);
      const dataUrl = await QRCode.toDataURL(result.checkoutUrl, {
        margin: 1,
        width: 220,
      });
      setPixQrDataUrl(dataUrl);
      window.open(result.checkoutUrl, "_blank", "noopener,noreferrer");
      toast({
        title: "Pix gerado",
        description: "Abrimos o checkout da InfinityPay em uma nova aba.",
      });
    } catch (e) {
      toast({
        title: "Erro ao gerar Pix",
        description: e instanceof Error ? e.message : "Tente novamente",
        variant: "destructive",
      });
    } finally {
      setCreatingPix(false);
    }
  };

  const handleRefreshStatus = async () => {
    if (!token || !installment) return;
    setRefreshingStatus(true);
    try {
      const result = await refreshPaymentStatus({
        token,
        installmentId: installment._id,
      });
      if (result.paid && result.installmentPaid) {
        toast({
          title: "Pagamento confirmado",
          description: "A parcela foi marcada como paga.",
        });
        handleOpenChange(false);
      } else if (result.paid) {
        toast({
          title: "Pagamento detectado",
          description: "Cobrança paga; atualize a tela se a parcela ainda não refletir.",
        });
      } else {
        toast({
          title: "Pagamento pendente",
          description: "A InfinityPay ainda não confirmou este pagamento.",
        });
      }
    } catch (e) {
      toast({
        title: "Erro ao revalidar",
        description: e instanceof Error ? e.message : "Tente novamente",
        variant: "destructive",
      });
    } finally {
      setRefreshingStatus(false);
    }
  };

  if (!installment) return null;

  const checkoutUrl = pixCheckoutUrl ?? latestCharge?.checkoutUrl;
  const showPendingCharge = !pixCheckoutUrl && latestCharge && latestCharge.status !== "paid";

  return (
    <Dialog open={open} onOpenChange={handleOpenChange}>
      <DialogContent fullscreenMobile>
        <DialogHeader>
          <DialogTitle>
            Pix — {formatInstallmentLabel(installment.installmentNumber)}
          </DialogTitle>
        </DialogHeader>

        <div className="space-y-4">
          {pixCheckoutUrl && pixQrDataUrl ? (
            <div className="rounded-xl border border-card-border bg-muted/10 p-4">
              <div className="flex flex-col sm:flex-row gap-4 items-start">
                <img
                  src={pixQrDataUrl}
                  alt="QR Code do checkout InfinityPay"
                  className="h-[220px] w-[220px] rounded-lg border border-card-border bg-white p-2"
                />
                <div className="min-w-0 space-y-2">
                  <p className="text-sm font-medium text-foreground">
                    QR Code (checkout InfinityPay)
                  </p>
                  <p className="text-xs text-muted-foreground break-all">{pixCheckoutUrl}</p>
                  <div className="flex flex-wrap gap-2">
                    <Button
                      type="button"
                      variant="outline"
                      onClick={() => navigator.clipboard.writeText(pixCheckoutUrl)}
                    >
                      Copiar link
                    </Button>
                    <Button
                      type="button"
                      variant="secondary"
                      onClick={() => window.open(pixCheckoutUrl, "_blank", "noopener,noreferrer")}
                    >
                      Abrir checkout
                    </Button>
                    <Button
                      type="button"
                      variant="outline"
                      onClick={handleRefreshStatus}
                      disabled={refreshingStatus}
                    >
                      {refreshingStatus ? "Consultando..." : "Revalidar status"}
                    </Button>
                  </div>
                </div>
              </div>
            </div>
          ) : showPendingCharge ? (
            <div className="rounded-xl border border-card-border bg-muted/10 p-4 space-y-2">
              <p className="text-sm text-muted-foreground">
                Cobrança InfinityPay pendente (pedido {latestCharge.orderNsu.slice(0, 12)}…)
              </p>
              <div className="flex flex-wrap gap-2">
                <Button
                  type="button"
                  variant="outline"
                  onClick={() =>
                    window.open(latestCharge.checkoutUrl, "_blank", "noopener,noreferrer")
                  }
                >
                  Abrir checkout
                </Button>
                <Button
                  type="button"
                  variant="secondary"
                  onClick={handleRefreshStatus}
                  disabled={refreshingStatus}
                >
                  {refreshingStatus ? "Consultando..." : "Revalidar status"}
                </Button>
              </div>
            </div>
          ) : (
            <p className="text-sm text-muted-foreground">
              Gere o Pix para enviar o link de pagamento ao cliente. O valor cai na sua conta
              InfinityPay conectada.
            </p>
          )}
        </div>

        <DialogFooter>
          <Button variant="outline" onClick={() => handleOpenChange(false)}>
            Fechar
          </Button>
          {!pixCheckoutUrl && !showPendingCharge ? (
            <Button type="button" onClick={handleCreatePix} disabled={creatingPix}>
              {creatingPix ? "Gerando Pix..." : "Gerar Pix"}
            </Button>
          ) : checkoutUrl ? (
            <Button
              type="button"
              variant="secondary"
              onClick={handleRefreshStatus}
              disabled={refreshingStatus}
            >
              {refreshingStatus ? "Consultando..." : "Revalidar status"}
            </Button>
          ) : null}
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
