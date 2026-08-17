import { ArrowLeft, CheckCircle2, Loader2, ShoppingBag } from "lucide-react";
import { Button } from "@/components/ui/button";
import { StoreAudienceScreen } from "@/components/portal/StoreAudienceScreen";
import { PublicStoreCatalog } from "@/components/store/PublicStoreCatalog";
import { formatCurrency } from "@/lib/utils";
import type { PortalStoreFlow } from "../hooks/usePortalStoreFlow";
import type { PortalContextData } from "../portalTypes";

type ChatStoreWidgetProps = {
  primaryColor: string;
  portal: PortalContextData;
  storeFlow: PortalStoreFlow;
  onBackToMenu?: () => void;
};

export function ChatStoreWidget({
  primaryColor,
  portal,
  storeFlow,
  onBackToMenu,
}: ChatStoreWidgetProps) {
  const {
    step,
    buyerMode,
    cart,
    checkout,
    cashOrderTotal,
    isGeneratingPix,
    setBuyerMode,
    setCart,
    setStep,
    handleOrderCreated,
    resetStore,
  } = storeFlow;

  if (step === "audience") {
    return (
      <StoreAudienceScreen
        primaryColor={primaryColor}
        onStudent={() => {
          setBuyerMode("student");
          setStep("buyer");
        }}
        onClient={() => {
          setBuyerMode("external");
          setStep("buyer");
        }}
      />
    );
  }

  if (step === "payment") {
    return (
      <div className="space-y-4">
        {storeFlow.paymentMethod === "cash" && cashOrderTotal != null ? (
          <div className="flex flex-col items-center gap-3 py-2 text-center">
            <CheckCircle2 className="h-12 w-12 text-emerald-500" />
            <p className="text-sm text-muted-foreground">
              Pedido registrado — {formatCurrency(cashOrderTotal)}. Pague na recepção.
            </p>
          </div>
        ) : checkout ? (
          <div className="rounded-xl border border-dashed border-white/15 p-4 text-center text-sm text-muted-foreground">
            Pagamentos temporariamente indisponíveis
          </div>
        ) : null}
        <Button
          type="button"
          variant="outline"
          className="w-full rounded-xl"
          onClick={() => {
            resetStore();
          }}
        >
          <ArrowLeft className="mr-2 h-4 w-4" />
          Novo pedido
        </Button>
        {onBackToMenu && (
          <Button type="button" variant="ghost" size="sm" className="w-full" onClick={onBackToMenu}>
            Voltar ao menu
          </Button>
        )}
      </div>
    );
  }

  const isCheckoutStep = step === "buyer" || step === "paymentSetup";

  return (
    <div className="space-y-3">
      {isGeneratingPix && (
        <div className="flex items-center justify-center gap-2 rounded-xl border border-white/10 py-2 text-xs text-muted-foreground">
          <Loader2 className="h-4 w-4 animate-spin" style={{ color: primaryColor }} />
          Gerando Pix…
        </div>
      )}
      {step === "products" && (
        <div className="flex items-center gap-2 text-[10px] font-bold uppercase tracking-[0.2em] text-muted-foreground">
          <ShoppingBag className="h-3.5 w-3.5" style={{ color: primaryColor }} />
          Catálogo
        </div>
      )}
      <PublicStoreCatalog
        ctId={portal.ctId}
        layout="portal"
        primaryColor={primaryColor}
        cart={cart}
        onCartChange={setCart}
        initialBuyerMode={buyerMode ?? "external"}
        showBuyerModeTabs={false}
        showTabs={false}
        activeTab={isCheckoutStep ? "checkout" : "products"}
        onActiveTabChange={(next) => {
          if (next === "checkout" && step === "products") return;
          setStep(next === "checkout" ? "buyer" : "products");
        }}
        onFinalizeCart={() => setStep("audience")}
        checkoutPhase={step === "buyer" ? "buyer" : step === "paymentSetup" ? "payment" : "full"}
        onBuyerValidated={() => setStep("paymentSetup")}
        onOrderCreated={handleOrderCreated}
        checkoutDisabled={isGeneratingPix}
      />
      {step !== "products" && (
        <Button
          type="button"
          variant="ghost"
          size="sm"
          className="w-full"
          onClick={() => {
            if (step === "buyer") setStep("audience");
            else if (step === "paymentSetup") setStep("buyer");
            else setStep("products");
          }}
        >
          Voltar
        </Button>
      )}
    </div>
  );
}
