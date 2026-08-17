import { useCallback, useEffect, useState } from "react";
import { usePublicCtByDomain } from "@/hooks/use-public-ct-by-domain";
import { usePublicStoreCartOptional } from "@/hooks/use-public-store-cart";
import { useLocation } from "wouter";
import type { StoreCart, StoreOrderCreatedResult } from "@/components/store/PublicStoreCatalog";
import {
  getStoreCartItemCount,
  getStoreCartTotalCents,
  loadStoreCart,
  saveStoreCart,
} from "@/lib/storeCartStorage";
import { getPublicStoreOrderPath, getPublicStoreOrderPixPath } from "@/lib/storeLinks";
import { useToast } from "@/hooks/use-toast";
import { formatCurrency } from "@/lib/utils";

interface UseLojaPublicFinalizeOptions {
  subdomain?: string;
  customDomain?: string;
  requireCart?: boolean;
}

export function useLojaPublicFinalize({
  subdomain,
  customDomain,
  requireCart = true,
}: UseLojaPublicFinalizeOptions) {
  const { toast } = useToast();
  const [, setLocation] = useLocation();
  const publicCart = usePublicStoreCartOptional();
  const [localCart, setLocalCartState] = useState<StoreCart>({});
  const [cartLoaded, setCartLoaded] = useState(false);

  const unidade = usePublicCtByDomain(subdomain, customDomain);

  useEffect(() => {
    if (publicCart || !unidade?._id || !unidade.storeEnabled) return;
    setLocalCartState(loadStoreCart(unidade._id));
    setCartLoaded(true);
  }, [publicCart, unidade?._id, unidade?.storeEnabled]);

  useEffect(() => {
    if (publicCart) setCartLoaded(true);
  }, [publicCart]);

  const cart = publicCart?.cart ?? localCart;
  const itemCount = publicCart?.itemCount ?? getStoreCartItemCount(cart);
  const totalCents = publicCart?.totalCents ?? getStoreCartTotalCents(cart);
  const totalLabel = formatCurrency(totalCents / 100);
  const primaryColor = unidade?.primaryColor?.trim() || "#f97316";

  useEffect(() => {
    if (!requireCart || !cartLoaded || !unidade?._id || !unidade.storeEnabled) return;
    if (itemCount <= 0) {
      toast({
        title: "Carrinho vazio",
        description: "Adicione produtos na loja antes de finalizar.",
      });
      setLocation("/loja");
    }
  }, [requireCart, cartLoaded, unidade?._id, unidade?.storeEnabled, itemCount, setLocation, toast]);

  const setCart = useCallback(
    (updater: StoreCart | ((prev: StoreCart) => StoreCart)) => {
      if (publicCart) {
        publicCart.setCart(updater);
        return;
      }
      setLocalCartState((prev) => {
        const next = typeof updater === "function" ? updater(prev) : updater;
        if (unidade?._id) saveStoreCart(unidade._id, next);
        return next;
      });
    },
    [publicCart, unidade?._id],
  );

  const handleOrderCreated = useCallback(
    (result: StoreOrderCreatedResult) => {
      setCart({});
      if (result.paymentMethod === "pix") {
        setLocation(getPublicStoreOrderPixPath(result.orderId, result.guestEmail));
        return;
      }
      setLocation(getPublicStoreOrderPath(result.orderId, result.guestEmail));
    },
    [setLocation, setCart],
  );

  const cartReady = cartLoaded && itemCount > 0;

  return {
    unidade,
    cart,
    setCart,
    cartLoaded,
    cartReady,
    itemCount,
    totalCents,
    totalLabel,
    primaryColor,
    handleOrderCreated,
  };
}
