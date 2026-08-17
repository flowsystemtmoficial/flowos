import { useEffect, useRef } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { AlertCircle, CheckCircle2, Loader2, QrCode } from "lucide-react";
import { Link } from "wouter";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { Button } from "@/components/ui/button";
import { Skeleton } from "@/components/ui/skeleton";
import { StaticPlanPixPanel } from "@/components/StaticPlanPixPanel";
import { getPublicStoreOrderProofPath } from "@/lib/storeLinks";
import { formatCurrency } from "@/lib/utils";

type PublicStorePixPaymentProps = {
  ctId: Id<"unidades">;
  orderId: Id<"storeOrders">;
  guestEmail: string;
  primaryColor?: string;
};

export function PublicStorePixPayment({
  ctId,
  orderId,
  guestEmail,
  primaryColor,
}: PublicStorePixPaymentProps) {
  const order = useQuery(api.store.getPublicOrder, {
    orderId,
    ctId,
    guestEmail,
  });
  const markPix = useMutation(api.store.markPublicStoreOrderPix);
  const markedPixRef = useRef(false);

  const totalAmount = order ? order.totalAmountCents / 100 : 0;

  const pixPreview = useQuery(
    api.store.getStorePixPreview,
    order && order.status !== "paid" && order.payment?.status !== "paid"
      ? { ctId, amount: totalAmount }
      : "skip",
  );

  const isPaid = order?.status === "paid" || order?.payment?.status === "paid";

  useEffect(() => {
    if (!order || isPaid || markedPixRef.current || !guestEmail.trim()) return;
    markedPixRef.current = true;
    void markPix({ orderId, guestEmail }).catch(() => {
      markedPixRef.current = false;
    });
  }, [order, isPaid, markPix, orderId, guestEmail]);

  const proofHref = getPublicStoreOrderProofPath(orderId, guestEmail);

  if (order === undefined) {
    return (
      <div className="space-y-4">
        <Skeleton className="h-24 rounded-xl" />
        <Skeleton className="h-64 rounded-xl" />
        <Skeleton className="h-12 rounded-xl" />
      </div>
    );
  }

  if (order === null) {
    return (
      <div className="rounded-xl border border-dashed border-border bg-muted/20 p-8 text-center space-y-4">
        <AlertCircle className="h-10 w-10 text-muted-foreground mx-auto" />
        <p className="font-medium text-foreground">Pedido não encontrado.</p>
        <Link href="/loja">
          <Button>Voltar para loja</Button>
        </Link>
      </div>
    );
  }

  if (isPaid) {
    return (
      <div className="flex flex-col items-center gap-4 py-8 text-center">
        <CheckCircle2 className="h-14 w-14 text-emerald-500" />
        <div className="space-y-2 max-w-sm">
          <p className="font-bold text-foreground">Pagamento confirmado!</p>
          <p className="text-sm text-muted-foreground leading-relaxed">
            Seu pedido no valor de{" "}
            <strong className="text-foreground">{formatCurrency(totalAmount)}</strong> já está pago.
            Você pode retirar os itens na recepção da academia.
          </p>
        </div>
        <Link href="/loja">
          <Button className="mt-2">Continuar comprando</Button>
        </Link>
      </div>
    );
  }

  const pixCode = pixPreview?.pixQrCode?.trim() ?? "";
  const pixError = pixPreview?.pixError;
  const pixLoading = pixPreview === undefined;
  const pixReady = Boolean(pixCode && !pixError);

  return (
    <div className="space-y-6">
      <div className="rounded-xl border border-border bg-card p-4 space-y-3">
        <div className="flex items-center justify-between">
          <span className="text-sm text-muted-foreground">Total do pedido</span>
          <span
            className="text-xl font-black tabular-nums text-foreground"
            style={primaryColor ? { color: primaryColor } : undefined}
          >
            {formatCurrency(totalAmount)}
          </span>
        </div>

        <div className="space-y-2 border-t border-border pt-3">
          {order.items.map((item) => (
            <div key={item._id} className="flex items-start justify-between gap-3 text-sm">
              <p className="min-w-0 truncate">
                {item.product?.name ?? "Produto"}{" "}
                <span className="text-muted-foreground">× {item.qty}</span>
              </p>
              <p className="shrink-0 font-medium tabular-nums">
                {formatCurrency(item.subtotalCents / 100)}
              </p>
            </div>
          ))}
        </div>
      </div>

      <div className="space-y-4">
        <div className="flex items-center gap-2">
          <QrCode className="h-5 w-5 text-blue-500" />
          <h2 className="text-sm font-bold">Pagamento via Pix</h2>
        </div>
        <p className="text-sm text-muted-foreground leading-relaxed">
          Escaneie o QR Code ou copie o código Pix abaixo para concluir o pagamento.
        </p>

        {pixLoading ? (
          <div className="flex items-center justify-center gap-2 py-8 text-sm text-muted-foreground">
            <Loader2 className="h-4 w-4 animate-spin" />
            Gerando Pix…
          </div>
        ) : pixError || !pixReady ? (
          <Alert variant="destructive">
            <AlertTitle>Pix indisponível</AlertTitle>
            <AlertDescription>
              {pixError ?? "Não foi possível gerar o Pix. Fale com a recepção da academia."}
            </AlertDescription>
          </Alert>
        ) : (
          <>
            <StaticPlanPixPanel pix={{ pixCopiaECola: pixCode }} amountMismatchMessage={null} />
            <Link href={proofHref}>
              <Button className="w-full">Confirmar pagamento</Button>
            </Link>
          </>
        )}

        <p className="text-xs text-muted-foreground leading-relaxed">
          O pedido fica <strong>pendente</strong> até a academia confirmar o pagamento. Após pagar,
          envie o comprovante ou dirija-se à recepção para retirar os itens.
        </p>
      </div>

      <Link href="/loja">
        <Button variant="outline" className="w-full">
          Continuar comprando
        </Button>
      </Link>
    </div>
  );
}
