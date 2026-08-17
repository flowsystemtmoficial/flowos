import { useState } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { AlertCircle, CheckCircle2, Loader2 } from "lucide-react";
import { Link } from "wouter";
import { ImageUpload } from "@/components/admin/ImageUpload";
import { Button } from "@/components/ui/button";
import { Skeleton } from "@/components/ui/skeleton";
import { useToast } from "@/hooks/use-toast";
import { MENSALIDADES_ROUTES } from "@/lib/mensalidadesRoutes";
import { formatCurrency } from "@/lib/utils";

type MensalidadePixProofProps = {
  token: string;
  paymentId: Id<"payments">;
};

export function MensalidadePixProof({ token, paymentId }: MensalidadePixProofProps) {
  const { toast } = useToast();
  const payment = useQuery(api.payments.getPaymentConfirmationDetails, {
    id: paymentId,
    token,
  });
  const submitProof = useMutation(api.payments.submitMensalidadePixProof);

  const [proofStorageId, setProofStorageId] = useState("");
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [submitted, setSubmitted] = useState(false);

  const totalAmount = payment?.expectedAmount ?? 0;
  const isPaid = payment?.status === "paid";
  const hasProof = Boolean(payment?.paymentProofStorageId) || submitted;

  const handleSubmit = async () => {
    if (!proofStorageId) return;

    setIsSubmitting(true);
    try {
      await submitProof({
        token,
        paymentId,
        paymentProofStorageId: proofStorageId as Id<"_storage">,
      });
      toast({
        title: "Comprovante enviado",
        description: "Seu pagamento será confirmado pela academia em breve.",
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

  if (payment === undefined) {
    return (
      <div className="space-y-4">
        <Skeleton className="h-24 rounded-xl" />
        <Skeleton className="h-48 rounded-xl" />
        <Skeleton className="h-12 rounded-xl" />
      </div>
    );
  }

  if (payment === null) {
    return (
      <div className="rounded-xl border border-dashed border-border bg-muted/20 p-8 text-center space-y-4">
        <AlertCircle className="h-10 w-10 text-muted-foreground mx-auto" />
        <p className="font-medium text-foreground">Pagamento não encontrado.</p>
        <Link href={MENSALIDADES_ROUTES.base}>
          <Button>Voltar para mensalidades</Button>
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
            Seu pagamento no valor de{" "}
            <strong className="text-foreground">{formatCurrency(totalAmount)}</strong> já está
            confirmado.
          </p>
        </div>
        <Link href={MENSALIDADES_ROUTES.base}>
          <Button className="mt-2">Voltar para mensalidades</Button>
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
            <strong className="text-foreground">{formatCurrency(totalAmount)}</strong>. A academia
            vai confirmar o pagamento em breve.
          </p>
        </div>
        <Link href={MENSALIDADES_ROUTES.base}>
          <Button className="mt-2">Voltar para mensalidades</Button>
        </Link>
      </div>
    );
  }

  return (
    <div className="space-y-6">
      <div className="rounded-xl border border-border bg-card p-4">
        <div className="flex items-center justify-between">
          <span className="text-sm text-muted-foreground">Valor do pagamento</span>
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

        <ImageUpload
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
      </div>
    </div>
  );
}
