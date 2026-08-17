import { useState } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { AlertCircle, CheckCircle2, Loader2 } from "lucide-react";
import { Link } from "wouter";
import { PublicStoreProofUpload } from "@/components/store/PublicStoreProofUpload";
import { Button } from "@/components/ui/button";
import { Skeleton } from "@/components/ui/skeleton";
import { useToast } from "@/hooks/use-toast";
import { getPublicStoreOrderPixPath } from "@/lib/storeLinks";
import { formatCurrency } from "@/lib/utils";

type PublicStorePixProofProps = {
  ctId: Id<"unidades">;
  orderId: Id<"storeOrders">;
  guestEmail: string;
};

export function PublicStorePixProof({ ctId, orderId, guestEmail }: PublicStorePixProofProps) {
  const { toast } = useToast();
  const order = useQuery(api.store.getPublicOrder, {
    orderId,
    ctId,
    guestEmail,
  });
  const submitProof = useMutation(api.store.submitStoreOrderPixProof);

  const [proofStorageId, setProofStorageId] = useState("");
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [submitted, setSubmitted] = useState(false);

  const totalAmount = order ? order.totalAmountCents / 100 : 0;
  const isPaid = order?.status === "paid" || order?.payment?.status === "paid";
  const hasProof = Boolean(order?.payment?.paymentProofStorageId) || submitted;

  const pixHref = getPublicStoreOrderPixPath(orderId, guestEmail);

  const handleSubmit = async () => {
    if (!proofStorageId || !order?.paymentId) return;

    setIsSubmitting(true);
    try {
      await submitProof({
        ctId,
        orderId,
        paymentId: order.paymentId,
        guestEmail,
        paymentProofStorageId: proofStorageId as Id<"_storage">,
      });
      toast({
        title: "Comprovante enviado",
        description: "Sua compra será confirmada pela recepção em breve.",
      });
      setSubmitted(true);
    } catch (err: unknown) {
      toast({
        variant: "destructive",
        title: "Não foi possível enviar o comprovante",
        description: err instanceof Error ? err.message : "Tente novamente.",
      });
    } finally {
      setIsSubmitting(false);
    }
  };

  if (order === undefined) {
    return (
      <div className="space-y-4">
        <Skeleton className="h-24 rounded-xl" />
        <Skeleton className="h-48 rounded-xl" />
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

  if (hasProof) {
    return (
      <div className="flex flex-col items-center gap-4 py-8 text-center">
        <CheckCircle2 className="h-14 w-14 text-emerald-500" />
        <div className="space-y-2 max-w-sm">
          <p className="font-bold text-foreground">Comprovante enviado!</p>
          <p className="text-sm text-muted-foreground leading-relaxed">
            Recebemos o comprovante do Pix de{" "}
            <strong className="text-foreground">{formatCurrency(totalAmount)}</strong>. A recepção
            vai confirmar o pagamento em breve.
          </p>
        </div>
        <Link href="/loja">
          <Button className="mt-2">Continuar comprando</Button>
        </Link>
      </div>
    );
  }

  return (
    <div className="space-y-6">
      <div className="rounded-xl border border-border bg-card p-4">
        <div className="flex items-center justify-between">
          <span className="text-sm text-muted-foreground">Total do pedido</span>
          <span className="text-xl font-black tabular-nums text-foreground">
            {formatCurrency(totalAmount)}
          </span>
        </div>
      </div>

      <div className="space-y-4">
        <p className="text-sm text-muted-foreground leading-relaxed">
          Envie o comprovante do Pix de{" "}
          <strong className="text-foreground">{formatCurrency(totalAmount)}</strong>.
        </p>

        <PublicStoreProofUpload
          ctId={ctId}
          orderId={orderId}
          guestEmail={guestEmail}
          value={proofStorageId}
          onChange={setProofStorageId}
          className="min-h-[120px]"
        />

        <Button
          type="button"
          className="w-full"
          disabled={!proofStorageId || isSubmitting}
          onClick={() => void handleSubmit()}
        >
          {isSubmitting ? (
            <>
              <Loader2 className="mr-2 h-4 w-4 animate-spin" />
              Enviando…
            </>
          ) : (
            "Enviar comprovante"
          )}
        </Button>

        <Link href={pixHref}>
          <Button variant="outline" className="w-full">
            Voltar ao Pix
          </Button>
        </Link>
      </div>
    </div>
  );
}
