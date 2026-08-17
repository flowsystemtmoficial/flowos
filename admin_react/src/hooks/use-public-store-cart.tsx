import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from "react";
import type { StoreCart } from "@/components/store/PublicStoreCatalog";
import {
  getStoreCartItemCount,
  getStoreCartTotalCents,
  loadStoreCart,
  saveStoreCart,
} from "@/lib/storeCartStorage";

type PublicStoreCartContextValue = {
  ctId: string;
  cart: StoreCart;
  setCart: (updater: StoreCart | ((prev: StoreCart) => StoreCart)) => void;
  itemCount: number;
  totalCents: number;
  clearCart: () => void;
};

const PublicStoreCartContext = createContext<PublicStoreCartContextValue | null>(null);

export function PublicStoreCartProvider({ ctId, children }: { ctId: string; children: ReactNode }) {
  const [cart, setCartState] = useState<StoreCart>(() => loadStoreCart(ctId));

  useEffect(() => {
    setCartState(loadStoreCart(ctId));
  }, [ctId]);

  const setCart = useCallback(
    (updater: StoreCart | ((prev: StoreCart) => StoreCart)) => {
      setCartState((prev) => {
        const next = typeof updater === "function" ? updater(prev) : updater;
        saveStoreCart(ctId, next);
        return next;
      });
    },
    [ctId],
  );

  const clearCart = useCallback(() => {
    setCart({});
  }, [setCart]);

  const itemCount = useMemo(() => getStoreCartItemCount(cart), [cart]);
  const totalCents = useMemo(() => getStoreCartTotalCents(cart), [cart]);

  const value = useMemo(
    () => ({ ctId, cart, setCart, itemCount, totalCents, clearCart }),
    [ctId, cart, setCart, itemCount, totalCents, clearCart],
  );

  return (
    <PublicStoreCartContext.Provider value={value}>{children}</PublicStoreCartContext.Provider>
  );
}

export function usePublicStoreCart() {
  const ctx = useContext(PublicStoreCartContext);
  if (!ctx) {
    throw new Error("usePublicStoreCart deve ser usado dentro de PublicStoreCartProvider");
  }
  return ctx;
}

export function usePublicStoreCartOptional() {
  return useContext(PublicStoreCartContext);
}
