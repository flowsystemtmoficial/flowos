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
import { useAuth } from "@/hooks/use-auth";
import { useStudentMe } from "@/hooks/use-student-me";
import { getStoreCartItemCount, loadStoreCart, saveStoreCart } from "@/lib/storeCartStorage";

export { getStoreCartItemCount };

type StoreCartContextValue = {
  ctId: string | null;
  cart: StoreCart;
  setCart: (updater: StoreCart | ((prev: StoreCart) => StoreCart)) => void;
  itemCount: number;
  clearCart: () => void;
};

const StoreCartContext = createContext<StoreCartContextValue | null>(null);

function StoreCartScope({ ctId, children }: { ctId: string; children: ReactNode }) {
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

  const value = useMemo(
    () => ({ ctId, cart, setCart, itemCount, clearCart }),
    [ctId, cart, setCart, itemCount, clearCart],
  );

  return <StoreCartContext.Provider value={value}>{children}</StoreCartContext.Provider>;
}

export function StoreCartProvider({ children }: { children: ReactNode }) {
  const { user, token } = useAuth();
  const studentMe = useStudentMe(token);

  const ctId = useMemo(() => {
    if (user?.role === "admin" && user.ctId) return user.ctId;
    if (user?.role === "user") {
      return studentMe?.ctId ?? studentMe?.unidade?._id ?? null;
    }
    return null;
  }, [user?.role, user?.ctId, studentMe?.ctId, studentMe?.unidade?._id]);

  if (!ctId) {
    return (
      <StoreCartContext.Provider
        value={{
          ctId: null,
          cart: {},
          setCart: () => {},
          itemCount: 0,
          clearCart: () => {},
        }}
      >
        {children}
      </StoreCartContext.Provider>
    );
  }

  return <StoreCartScope ctId={ctId}>{children}</StoreCartScope>;
}

export function useStoreCart() {
  const ctx = useContext(StoreCartContext);
  if (!ctx) {
    throw new Error("useStoreCart deve ser usado dentro de StoreCartProvider");
  }
  return ctx;
}

export function useStoreCartOptional() {
  return useContext(StoreCartContext);
}
