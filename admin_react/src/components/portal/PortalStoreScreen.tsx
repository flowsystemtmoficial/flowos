import { useCallback, useEffect, useState } from "react";
import { useAction } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { motion } from "framer-motion";
import { ArrowLeft, CheckCircle2, Loader2, ShoppingBag } from "lucide-react";
import { PortalScreenCard } from "@/components/portal/PortalChrome";
import { StoreAudienceScreen } from "@/components/portal/StoreAudienceScreen";
type PixCheckoutData = any;
import {
  PublicStoreCatalog,
  type StoreCart,
  type StoreOrderCreatedResult,
} from "@/components/store/PublicStoreCatalog";
import type { StoreBuyerMode } from "@/components/store/StoreCheckoutBuyer";
import { Button } from "@/components/ui/button";
import { formatCurrency } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";

type PortalStoreStep = "products" | "audience" | "buyer" | "paymentSetup" | "payment";
type PaymentStep = "pix" | "cashDone";

type PortalStoreScreenProps = {
  ctId: Id<"unidades">;
  primaryColor: string;
  onGoHome: () => void;
  onRegisterBackHandler?: (handler: () => boolean) => void;
  portalPixConfirmProps: {
    confirmedRedirectTo: string;
    onPaymentConfirmed?: () => void;
    onConfirmedNavigate?: () => void;
    confirmedSubtitle?: string;
  };
};

export function PortalStoreScreen({
  ctId,
  primaryColor,
  onGoHome,
  onRegisterBackHandler,
  portalPixConfirmProps,
}: PortalStoreScreenProps) {
  const { toast } = useToast();
  const generatePix = useAction(api.store.generatePixForOrder);

  const [portalStep, setPortalStep] = useState<PortalStoreStep>("products");
  const [buyerMode, setBuyerMode] = useState<StoreBuyerMode | null>(null);
  const [paymentStep, setPaymentStep] = useState<PaymentStep | null>(null);
  const [storeCheckout, setStoreCheckout] = useState<PixCheckoutData | null>(null);
  const [isGeneratingPix, setIsGeneratingPix] = useState(false);
  const [cashOrderTotal, setCashOrderTotal] = useState<number | null>(null);
  const [cart, setCart] = useState<StoreCart>({});

  const handleOrderCreated = async (result: StoreOrderCreatedResult) => {
    if (result.paymentMethod === "cash") {
      setCashOrderTotal(result.expectedAmount);
      setPaymentStep("cashDone");
      setPortalStep("payment");
      return;
    }

    setIsGeneratingPix(true);
    try {
      const pix = await generatePix({
        orderId: result.orderId,
        guestEmail: result.guestEmail,
      });

      setStoreCheckout({
        ctId,
        paymentId: result.paymentId,
        amount: result.expectedAmount,
        studentName: result.guestName,
        studentEmail: result.guestEmail,
        studentPhone: result.guestPhone,
        pixQrCode: pix.qr_code as string | undefined,
        hasStaticPix: Boolean(pix.qr_code),
      });
      setPaymentStep("pix");
      setPortalStep("payment");
    } catch (err: unknown) {
      const message = err instanceof Error ? err.message : "Tente novamente.";
      toast({
        variant: "destructive",
        title: "Não foi possível gerar o Pix",
        description: message,
      });
    } finally {
      setIsGeneratingPix(false);
    }
  };

  const goBackToShopping = () => {
    setStoreCheckout(null);
    setCashOrderTotal(null);
    setPaymentStep(null);
    setBuyerMode(null);
    setCart({});
    setPortalStep("products");
  };

  const handleInternalBack = useCallback((): boolean => {
    if (portalStep === "payment") {
      goBackToShopping();
      return true;
    }
    if (portalStep === "paymentSetup") {
      setPortalStep("buyer");
      return true;
    }
    if (portalStep === "buyer") {
      setBuyerMode(null);
      setPortalStep("audience");
      return true;
    }
    if (portalStep === "audience") {
      setPortalStep("products");
      return true;
    }
    return false;
  }, [portalStep]);

  useEffect(() => {
    onRegisterBackHandler?.(handleInternalBack);
  }, [handleInternalBack, onRegisterBackHandler]);

  const handleFinalizeCart = () => {
    setPortalStep("audience");
  };

  const handleStudentAudience = () => {
    setBuyerMode("student");
    setPortalStep("buyer");
  };

  const handleClientAudience = () => {
    setBuyerMode("external");
    setPortalStep("buyer");
  };

  const handleBuyerValidated = () => {
    setPortalStep("paymentSetup");
  };

  const catalogHidden = portalStep === "audience" || portalStep === "payment";
  const isCheckoutStep = portalStep === "buyer" || portalStep === "paymentSetup";

  const screenTitle =
    portalStep === "buyer"
      ? buyerMode === "external"
        ? "Seus dados"
        : "Encontre sua matrícula"
      : portalStep === "paymentSetup"
        ? "Forma de pagamento"
        : "Loja do Unidade";

  const screenDescription =
    portalStep === "buyer"
      ? buyerMode === "external"
        ? "Informe nome, e-mail e telefone para retirada na academia."
        : "Digite seu nome exatamente como está no cadastro."
      : portalStep === "paymentSetup"
        ? "Escolha Pix ou dinheiro e confirme o pedido."
        : "Escolha os produtos e avance para finalizar.";

  return (
    <motion.div
      key="store"
      initial={{ opacity: 0, y: 12 }}
      animate={{ opacity: 1, y: 0 }}
      exit={{ opacity: 0, y: -8 }}
    >
      {portalStep === "audience" && (
        <StoreAudienceScreen
          primaryColor={primaryColor}
          onStudent={handleStudentAudience}
          onClient={handleClientAudience}
        />
      )}

      {portalStep === "payment" && (
        <PortalScreenCard
          primaryColor={primaryColor}
          title={paymentStep === "cashDone" ? "Pagamento" : "Pagamento Pix"}
          description={
            paymentStep === "cashDone"
              ? "Pagamento em dinheiro na recepção."
              : "Escaneie o QR Code ou copie o código abaixo."
          }
        >
          <div className="mt-4">
            {paymentStep === "pix" && storeCheckout ? (
              <div className="space-y-4">
                <Button
                  type="button"
                  variant="outline"
                  className="w-full rounded-2xl font-bold"
                  onClick={goBackToShopping}
                >
                  <ArrowLeft className="mr-2 h-4 w-4" />
                  Voltar ao catálogo
                </Button>

                <div className="p-4 text-center">
                  <p className="text-muted-foreground">Pagamentos temporariamente indisponíveis</p>
                </div>
              </div>
            ) : paymentStep === "cashDone" ? (
              <div className="flex flex-col items-center gap-4 py-4 text-center">
                <CheckCircle2 className="h-14 w-14 text-emerald-500" />
                <p className="text-sm text-muted-foreground leading-relaxed max-w-xs">
                  Seu pedido foi registrado
                  {cashOrderTotal != null ? (
                    <>
                      {" "}
                      no valor de{" "}
                      <strong className="text-foreground">{formatCurrency(cashOrderTotal)}</strong>
                    </>
                  ) : null}
                  . Dirija-se à recepção para pagar e retirar os itens.
                </p>
                <p className="text-xs text-muted-foreground">
                  O pedido fica <strong>pendente</strong> até a academia confirmar o pagamento.
                </p>
                <Button
                  type="button"
                  className="mt-2 h-12 w-full rounded-2xl font-bold"
                  style={{ backgroundColor: primaryColor }}
                  onClick={onGoHome}
                >
                  Voltar ao início
                </Button>
              </div>
            ) : (
              <div className="rounded-2xl border border-white/10 bg-background/40 p-5 text-sm text-muted-foreground">
                Finalize o pedido para liberar o pagamento.
              </div>
            )}
          </div>
        </PortalScreenCard>
      )}

      <div hidden={catalogHidden}>
        <PortalScreenCard
          primaryColor={primaryColor}
          title={screenTitle}
          description={screenDescription}
        >
          <div className="mt-4">
            {isGeneratingPix && (
              <div className="mb-4 flex items-center justify-center gap-2 rounded-xl border border-white/10 bg-background/40 py-3 text-sm text-muted-foreground">
                <Loader2 className="h-4 w-4 animate-spin" style={{ color: primaryColor }} />
                Gerando Pix…
              </div>
            )}
            {portalStep === "products" && (
              <div className="mb-4 flex items-center gap-2 text-[10px] font-bold uppercase tracking-[0.2em] text-muted-foreground">
                <ShoppingBag className="h-3.5 w-3.5" style={{ color: primaryColor }} />
                Catálogo
              </div>
            )}
            <PublicStoreCatalog
              ctId={ctId}
              layout="portal"
              primaryColor={primaryColor}
              cart={cart}
              onCartChange={setCart}
              initialBuyerMode={buyerMode ?? "student"}
              showBuyerModeTabs={false}
              showTabs={false}
              activeTab={isCheckoutStep ? "checkout" : "products"}
              onActiveTabChange={(next) => {
                if (next === "checkout" && portalStep === "products") return;
                setPortalStep(next === "checkout" ? "buyer" : "products");
              }}
              onFinalizeCart={handleFinalizeCart}
              checkoutPhase={
                portalStep === "buyer"
                  ? "buyer"
                  : portalStep === "paymentSetup"
                    ? "payment"
                    : "full"
              }
              onBuyerValidated={handleBuyerValidated}
              onOrderCreated={handleOrderCreated}
              checkoutDisabled={isGeneratingPix}
            />
          </div>
        </PortalScreenCard>
      </div>
    </motion.div>
  );
}
