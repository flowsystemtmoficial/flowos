import { useMemo, useState } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { Loader2, Package } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Alert, AlertDescription } from "@/components/ui/alert";
import { ImageUpload } from "@/components/admin/ImageUpload";
import {
  StaticPlanPixPanel,
  buildStaticPlanPixMismatchMessage,
} from "@/components/StaticPlanPixPanel";
import { useToast } from "@/hooks/use-toast";
import { cn, formatCurrency } from "@/lib/utils";
import type { PortalContextData, PortalDraft } from "../portalTypes";

type BandageOfferStep = "preview" | "pix" | "proof";

type ChatBandageOfferWidgetProps = {
  portal: PortalContextData;
  draft: PortalDraft;
  subdomain: string;
  isCustom: boolean;
  primaryColor: string;
  onSkip: () => void;
  onComplete: () => void;
};

export function ChatBandageOfferWidget({
  portal,
  draft,
  subdomain,
  isCustom,
  primaryColor,
  onSkip,
  onComplete,
}: ChatBandageOfferWidgetProps) {
  const { toast } = useToast();
  const product = portal.onboardingBandage;
  const amountReais = (product?.productPriceCents ?? 0) / 100;

  const [step, setStep] = useState<BandageOfferStep>("preview");
  const [orderId, setOrderId] = useState<Id<"storeOrders"> | null>(null);
  const [paymentId, setPaymentId] = useState<Id<"payments"> | null>(null);
  const [proofStorageId, setProofStorageId] = useState("");
  const [isCreatingOrder, setIsCreatingOrder] = useState(false);
  const [isSubmittingProof, setIsSubmittingProof] = useState(false);

  const createOrder = useMutation(api.store.createOrder);
  const submitProof = useMutation(api.store.submitStoreOrderPixProof);

  const pixPreview = useQuery(
    api.studentPublicPayments.previewAmountPix,
    step === "pix" && amountReais > 0 ? { subdomain, isCustom, amount: amountReais } : "skip",
  );

  const pixPanelData = useMemo(() => {
    if (!pixPreview?.hasStaticPix || !pixPreview.pixQrCode) return null;
    return {
      pixCopiaECola: pixPreview.pixQrCode,
      pixKey: pixPreview.pixKey,
      pixRecipientName: pixPreview.pixRecipientName,
      pixRecipientCpf: pixPreview.pixRecipientCpf,
      pixBank: pixPreview.pixBank,
      pixIdentifier: pixPreview.pixIdentifier,
    };
  }, [pixPreview]);

  const amountMismatchMessage = useMemo(() => {
    if (!pixPreview?.hasStaticPix) return null;
    return buildStaticPlanPixMismatchMessage(amountReais, amountReais, pixPreview.isDynamicPix);
  }, [pixPreview, amountReais]);

  const handleBuyNow = async () => {
    if (!product?.productId) return;

    const name = draft.regName.trim();
    const email = draft.regEmail.trim();
    const phone = draft.regPhone.trim();
    if (!name || !email || !phone) {
      toast({
        variant: "destructive",
        title: "Dados incompletos",
        description: "Não foi possível usar os dados da matrícula. Fale com a recepção.",
      });
      return;
    }

    setIsCreatingOrder(true);
    try {
      const result = await createOrder({
        ctId: portal.ctId,
        guest: { name, email, phone },
        ...(draft.regStudentId ? { buyerStudentId: draft.regStudentId as Id<"members"> } : {}),
        items: [{ productId: product.productId, qty: 1 }],
      });
      setOrderId(result.orderId);
      setPaymentId(result.paymentId);
      setStep("pix");
    } catch (err: unknown) {
      toast({
        variant: "destructive",
        title: "Não foi possível reservar a bandagem",
        description: err instanceof Error ? err.message : "Tente novamente.",
      });
    } finally {
      setIsCreatingOrder(false);
    }
  };

  const handleSubmitProof = async () => {
    if (!orderId || !paymentId || !proofStorageId) return;

    setIsSubmittingProof(true);
    try {
      await submitProof({
        ctId: portal.ctId,
        orderId,
        paymentId,
        guestEmail: draft.regEmail.trim(),
        paymentProofStorageId: proofStorageId as Id<"_storage">,
      });
      toast({
        title: "Comprovante enviado",
        description: "Sua compra será confirmada pela recepção em breve.",
      });
      onComplete();
    } catch (err: unknown) {
      toast({
        variant: "destructive",
        title: "Não foi possível enviar o comprovante",
        description: err instanceof Error ? err.message : "Tente novamente.",
      });
    } finally {
      setIsSubmittingProof(false);
    }
  };

  if (!product?.productId || product.productPriceCents == null) {
    return (
      <div className="space-y-3">
        <p className="text-sm text-muted-foreground text-center">
          Produto indisponível no momento.
        </p>
        <Button type="button" variant="ghost" size="sm" className="w-full" onClick={onSkip}>
          Continuar
        </Button>
      </div>
    );
  }

  if (step === "preview") {
    return (
      <div className="space-y-4">
        <div className="overflow-hidden rounded-xl border border-white/10 bg-background/30">
          {product.productImageUrl ? (
            <img
              src={product.productImageUrl}
              alt={product.productName ?? "Bandagem"}
              className="aspect-[4/3] w-full object-cover"
            />
          ) : (
            <div className="flex aspect-[4/3] items-center justify-center bg-muted/20">
              <Package className="h-12 w-12 text-muted-foreground/50" />
            </div>
          )}
          <div className="space-y-1 p-4">
            <p className="text-sm font-semibold text-foreground">
              {product.productName ?? "Bandagem"}
            </p>
            <p className="text-lg font-bold" style={{ color: primaryColor }}>
              {formatCurrency(amountReais)}
            </p>
          </div>
        </div>

        <div className="flex flex-col gap-2">
          <Button
            type="button"
            className="w-full rounded-xl"
            style={{ backgroundColor: primaryColor }}
            disabled={isCreatingOrder}
            onClick={() => void handleBuyNow()}
          >
            {isCreatingOrder ? (
              <>
                <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                Preparando pagamento…
              </>
            ) : (
              "Comprar agora"
            )}
          </Button>
          <Button
            type="button"
            variant="ghost"
            size="sm"
            className="w-full text-muted-foreground"
            onClick={onSkip}
          >
            Pular por agora
          </Button>
        </div>
      </div>
    );
  }

  if (step === "pix") {
    return (
      <div className="space-y-4">
        <div className="rounded-xl border border-white/10 bg-background/30 p-3 text-center">
          <p className="text-xs text-muted-foreground">Valor da bandagem</p>
          <p className="text-xl font-bold" style={{ color: primaryColor }}>
            {formatCurrency(amountReais)}
          </p>
        </div>

        {pixPreview === undefined ? (
          <div className="flex justify-center py-6">
            <Loader2 className="h-6 w-6 animate-spin" style={{ color: primaryColor }} />
          </div>
        ) : pixPreview.pixError || !pixPanelData ? (
          <div className="space-y-3">
            <Alert variant="destructive" className="border-red-500/20">
              <AlertDescription className="text-xs">
                {pixPreview.pixError ??
                  "Pix indisponível no momento. Fale com a recepção da academia."}
              </AlertDescription>
            </Alert>
            <Button type="button" variant="ghost" size="sm" className="w-full" onClick={onSkip}>
              Pular por agora
            </Button>
          </div>
        ) : (
          <>
            <StaticPlanPixPanel
              pix={pixPanelData}
              primaryColor={primaryColor}
              amountMismatchMessage={amountMismatchMessage}
              compact
            />
            <Button
              type="button"
              className="w-full rounded-xl"
              style={{ backgroundColor: primaryColor }}
              onClick={() => setStep("proof")}
            >
              Já fiz o pagamento
            </Button>
            <Button
              type="button"
              variant="ghost"
              size="sm"
              className="w-full text-muted-foreground"
              onClick={onSkip}
            >
              Pular por agora
            </Button>
          </>
        )}
      </div>
    );
  }

  return (
    <div className="space-y-4">
      <p className="text-sm text-muted-foreground">
        Envie o comprovante do Pix de{" "}
        <strong className="text-foreground">{formatCurrency(amountReais)}</strong>.
      </p>
      <ImageUpload
        value={proofStorageId}
        onChange={setProofStorageId}
        className={cn("min-h-[120px]")}
      />
      <Button
        type="button"
        className="w-full rounded-xl"
        style={{ backgroundColor: primaryColor }}
        disabled={!proofStorageId || isSubmittingProof}
        onClick={() => void handleSubmitProof()}
      >
        {isSubmittingProof ? (
          <>
            <Loader2 className="mr-2 h-4 w-4 animate-spin" />
            Enviando…
          </>
        ) : (
          "Enviar comprovante"
        )}
      </Button>
      <Button
        type="button"
        variant="ghost"
        size="sm"
        className="w-full text-muted-foreground"
        onClick={onSkip}
      >
        Pular por agora
      </Button>
    </div>
  );
}
