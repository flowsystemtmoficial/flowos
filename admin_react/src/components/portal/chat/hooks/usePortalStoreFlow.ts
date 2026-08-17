import { useCallback, useState } from "react";
import { useAction } from "convex/react";
import { api } from "@convex/_generated/api";
import { useToast } from "@/hooks/use-toast";
import { useStoreCartOptional } from "@/hooks/use-store-cart";
import type { StoreCart, StoreOrderCreatedResult } from "@/components/store/PublicStoreCatalog";
import type { StoreBuyerMode } from "@/components/store/StoreCheckoutBuyer";
import type { PixCheckoutData, PortalContextData } from "../portalTypes";

export type PortalStoreStep = "products" | "audience" | "buyer" | "paymentSetup" | "payment";

export function usePortalStoreFlow(portal: PortalContextData) {
  const { toast } = useToast();
  const generatePix = useAction(api.store.generatePixForOrder);
  const globalStoreCart = useStoreCartOptional();
  const useGlobalCart = globalStoreCart?.ctId === portal.ctId;

  const [step, setStep] = useState<PortalStoreStep>("products");
  const [buyerMode, setBuyerMode] = useState<StoreBuyerMode | null>(null);
  const [paymentMethod, setPaymentMethod] = useState<"pix" | "cash" | null>(null);
  const [localCart, setLocalCart] = useState<StoreCart>({});
  const cart = useGlobalCart ? globalStoreCart.cart : localCart;
  const setCart = useGlobalCart ? globalStoreCart.setCart : setLocalCart;
  const [checkout, setCheckout] = useState<PixCheckoutData | null>(null);
  const [cashOrderTotal, setCashOrderTotal] = useState<number | null>(null);
  const [isGeneratingPix, setIsGeneratingPix] = useState(false);

  const handleOrderCreated = useCallback(
    async (result: StoreOrderCreatedResult) => {
      if (result.paymentMethod === "cash") {
        setCashOrderTotal(result.expectedAmount);
        setPaymentMethod("cash");
        setStep("payment");
        return;
      }

      setIsGeneratingPix(true);
      try {
        const pix = await generatePix({
          orderId: result.orderId,
          guestEmail: result.guestEmail,
        });
        setCheckout({
          ctId: portal.ctId,
          paymentId: result.paymentId,
          amount: result.expectedAmount,
          studentName: result.guestName,
          studentEmail: result.guestEmail,
          studentPhone: result.guestPhone,
          pixQrCode: pix.qr_code as string | undefined,
          hasStaticPix: Boolean(pix.qr_code),
        });
        setPaymentMethod("pix");
        setStep("payment");
      } catch (err: unknown) {
        toast({
          variant: "destructive",
          title: "Não foi possível gerar o Pix",
          description: err instanceof Error ? err.message : "Tente novamente.",
        });
      } finally {
        setIsGeneratingPix(false);
      }
    },
    [generatePix, portal, toast],
  );

  const resetStore = useCallback(() => {
    setStep("products");
    setBuyerMode(null);
    setPaymentMethod(null);
    if (useGlobalCart) {
      globalStoreCart.clearCart();
    } else {
      setLocalCart({});
    }
    setCheckout(null);
    setCashOrderTotal(null);
  }, [useGlobalCart, globalStoreCart]);

  const goToStep = useCallback((next: PortalStoreStep) => setStep(next), []);

  return {
    step,
    buyerMode,
    paymentMethod,
    cart,
    checkout,
    cashOrderTotal,
    isGeneratingPix,
    setBuyerMode,
    setPaymentMethod,
    setCart,
    setStep: goToStep,
    handleOrderCreated,
    resetStore,
  };
}

export type PortalStoreFlow = ReturnType<typeof usePortalStoreFlow>;
