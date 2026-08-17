import { useEffect, useMemo, useState } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { ArrowRight, Minus, Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Skeleton } from "@/components/ui/skeleton";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { ProductImageGallery } from "@/components/store/ProductImageGallery";
import { PublicStoreCheckout } from "@/components/store/PublicStoreCheckout";
import { formatCurrency, cn } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";
import { useStoreCartOptional } from "@/hooks/use-store-cart";
import { usePublicStoreCartOptional } from "@/hooks/use-public-store-cart";
import { clampQtyToStock, syncStoreCartPrices } from "@/lib/storeCartStorage";
import type { StoreBuyerMode } from "@/components/store/StoreCheckoutBuyer";

type CartLine = {
  productId: string;
  qty: number;
  priceCents: number;
};

export type StoreCartItem = {
  qty: number;
  priceCents: number;
};

export type StoreCart = Record<string, StoreCartItem>;

type CatalogTab = "products" | "checkout";

export type StoreOrderCreatedResult = {
  orderId: Id<"storeOrders">;
  paymentId: Id<"payments">;
  totalAmountCents: number;
  expectedAmount: number;
  paymentMethod: "pix" | "cash";
  guestEmail: string;
  guestName: string;
  guestPhone: string;
};

export type PublicStoreCatalogProps = {
  ctId: Id<"unidades">;
  layout: "portal" | "landing";
  primaryColor?: string;
  initialBuyerMode?: StoreBuyerMode;
  showBuyerModeTabs?: boolean;
  showTabs?: boolean;
  activeTab?: CatalogTab;
  onActiveTabChange?: (tab: CatalogTab) => void;
  onOrderCreated: (result: StoreOrderCreatedResult) => void | Promise<void>;
  checkoutDisabled?: boolean;
  onFinalizeCart?: () => void;
  /** Portal: split checkout into buyer identity then payment. Landing uses "full". */
  checkoutPhase?: "full" | "buyer" | "payment";
  onBuyerValidated?: () => void;
  cart?: StoreCart;
  onCartChange?: (cart: StoreCart) => void;
  initialBuyer?: {
    name: string;
    email: string;
    phone: string;
    mode?: StoreBuyerMode;
  };
};

export function PublicStoreCatalog({
  ctId,
  layout,
  primaryColor = "#f97316",
  initialBuyerMode = "student",
  showBuyerModeTabs = true,
  showTabs = true,
  activeTab,
  onActiveTabChange,
  onOrderCreated,
  checkoutDisabled = false,
  onFinalizeCart,
  checkoutPhase = "full",
  onBuyerValidated,
  cart: controlledCart,
  onCartChange,
  initialBuyer,
}: PublicStoreCatalogProps) {
  const { toast } = useToast();
  const products = useQuery(api.store.listPublicProducts, { ctId });
  const globalStoreCart = useStoreCartOptional();
  const publicStoreCart = usePublicStoreCartOptional();

  const usePublicCart =
    controlledCart === undefined && onCartChange === undefined && publicStoreCart?.ctId === ctId;

  const useGlobalCart =
    controlledCart === undefined &&
    onCartChange === undefined &&
    !usePublicCart &&
    globalStoreCart?.ctId === ctId;

  const [internalCart, setInternalCart] = useState<StoreCart>({});
  const cart =
    controlledCart ??
    (usePublicCart ? publicStoreCart!.cart : useGlobalCart ? globalStoreCart!.cart : internalCart);

  const updateCart = (updater: StoreCart | ((prev: StoreCart) => StoreCart)) => {
    if (onCartChange) {
      const next = typeof updater === "function" ? updater(cart) : updater;
      onCartChange(next);
      return;
    }
    if (usePublicCart) {
      publicStoreCart!.setCart(updater);
      return;
    }
    if (useGlobalCart) {
      globalStoreCart!.setCart(updater);
      return;
    }
    setInternalCart(updater);
  };
  const [uncontrolledTab, setUncontrolledTab] = useState<CatalogTab>("products");

  const cartLines = useMemo(() => {
    const list: CartLine[] = [];
    for (const [productId, entry] of Object.entries(cart)) {
      if (entry.qty > 0) {
        list.push({ productId, qty: entry.qty, priceCents: entry.priceCents });
      }
    }
    return list;
  }, [cart]);

  const totalCents = useMemo(() => {
    return cartLines.reduce((acc, line) => acc + line.priceCents * line.qty, 0);
  }, [cartLines]);

  useEffect(() => {
    if (!products?.length) return;
    updateCart((prev) => {
      const priceSynced = syncStoreCartPrices(prev, products);
      let next = priceSynced;
      let changed = priceSynced !== prev;
      for (const [productId, entry] of Object.entries(priceSynced)) {
        const product = products.find((p) => p._id === productId);
        if (!product) {
          changed = true;
          delete next[productId];
          continue;
        }
        const clamped = clampQtyToStock(entry.qty, product.stockQty);
        if (clamped !== entry.qty) {
          changed = true;
          if (clamped <= 0) delete next[productId];
          else next[productId] = { ...entry, qty: clamped };
        }
      }
      return changed ? next : prev;
    });
  }, [products, updateCart]);

  const showStockLimitToast = (stock: number) => {
    toast({
      variant: "destructive",
      title: "Estoque insuficiente",
      description:
        stock === 1 ? "Só há 1 unidade disponível." : `Só há ${stock} unidades disponíveis.`,
    });
  };

  const setQty = (productId: string, qty: number, priceCents: number, stockQty?: number) => {
    const clamped = clampQtyToStock(qty, stockQty);
    updateCart((prev) => {
      const next = { ...prev };
      if (clamped <= 0) delete next[productId];
      else next[productId] = { qty: clamped, priceCents };
      return next;
    });
  };

  const increment = (productId: string, priceCents: number, stockQty?: number) => {
    const currentQty = cart[productId]?.qty ?? 0;
    if (stockQty != null) {
      const stock = Number(stockQty);
      if (Number.isFinite(stock) && stock > 0 && currentQty >= stock) {
        showStockLimitToast(stock);
        return;
      }
    }
    updateCart((prev) => {
      const prevQty = prev[productId]?.qty ?? 0;
      if (stockQty != null) {
        const stock = Number(stockQty);
        if (Number.isFinite(stock) && stock > 0 && prevQty >= stock) {
          return prev;
        }
      }
      const nextQty = clampQtyToStock(prevQty + 1, stockQty);
      if (nextQty <= 0) {
        const next = { ...prev };
        delete next[productId];
        return next;
      }
      return { ...prev, [productId]: { qty: nextQty, priceCents } };
    });
  };

  const decrement = (productId: string, priceCents: number, stockQty?: number) => {
    const currentQty = cart[productId]?.qty ?? 0;
    setQty(productId, currentQty - 1, priceCents, stockQty);
  };

  const tab = activeTab ?? uncontrolledTab;
  const setTab = (next: CatalogTab) => {
    onActiveTabChange?.(next);
    if (!activeTab) setUncontrolledTab(next);
  };

  const goToCheckoutTab = () => {
    if (totalCents <= 0) {
      toast({
        variant: "destructive",
        title: "Carrinho vazio",
        description: "Adicione pelo menos 1 item para finalizar o pedido.",
      });
      return;
    }
    if (onFinalizeCart) {
      onFinalizeCart();
      return;
    }
    setTab("checkout");
  };

  if (products === undefined && tab === "products" && cartLines.length === 0) {
    return (
      <div className="space-y-4">
        {Array.from({ length: layout === "portal" ? 3 : 8 }).map((_, i) => (
          <Skeleton
            key={i}
            className={cn("rounded-xl", layout === "portal" ? "h-24 rounded-2xl" : "h-44")}
          />
        ))}
        <Skeleton className="h-48 rounded-2xl" />
      </div>
    );
  }

  const productGridClass =
    layout === "portal"
      ? "grid grid-cols-1 gap-3"
      : "grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 gap-3";

  const productCardClass =
    layout === "portal"
      ? "rounded-2xl border border-white/10 bg-background/40 p-4 flex flex-col gap-3"
      : "rounded-xl border border-white/10 bg-background/40 p-3 flex flex-col gap-2";

  const wrapperClass = "space-y-6";

  const productsSection = (
    <div className="space-y-3">
      <h2 className="text-sm font-black uppercase tracking-widest text-muted-foreground">
        Produtos disponíveis
      </h2>

      {products == null || products.length === 0 ? (
        <div className="rounded-2xl border border-dashed border-white/15 bg-background/20 p-8 text-center">
          <p className="font-bold">
            {products == null ? "Carregando produtos…" : "Ainda não há produtos cadastrados."}
          </p>
          {products != null && (
            <p className="text-sm text-muted-foreground mt-2">Volte em breve.</p>
          )}
        </div>
      ) : (
        <div className={productGridClass}>
          {products?.map((p) => {
            const qty = cart[p._id]?.qty ?? 0;
            const stock = Number(p.stockQty ?? 0);
            const outOfStock = !Number.isFinite(stock) || stock <= 0;
            const atLimit = Number.isFinite(stock) && qty >= stock;
            return (
              <div key={p._id} className={productCardClass}>
                <ProductImageGallery
                  name={p.name}
                  imageUrls={p.imageUrls}
                  imageUrl={p.imageUrl}
                  aspectClass={layout === "portal" ? "aspect-[4/3]" : "aspect-square"}
                  showThumbnails={false}
                  compactControls
                />

                <div className="flex items-start justify-between gap-2">
                  <div className="min-w-0">
                    <p
                      className={cn(
                        "font-bold truncate",
                        layout === "landing" && "text-sm leading-snug",
                      )}
                    >
                      {p.name}
                    </p>
                    {p.description && (
                      <p
                        className={cn(
                          "text-xs text-muted-foreground mt-0.5 line-clamp-2",
                          layout === "landing" && "line-clamp-1",
                        )}
                      >
                        {p.description}
                      </p>
                    )}
                    {layout === "portal" && (
                      <p className="text-xs text-muted-foreground mt-1">
                        {outOfStock ? "Indisponível" : `Disponível: ${stock}`}
                      </p>
                    )}
                  </div>
                  <p
                    className={cn(
                      "font-black tabular-nums shrink-0",
                      layout === "landing" ? "text-sm" : undefined,
                    )}
                  >
                    {formatCurrency(p.priceCents / 100)}
                  </p>
                </div>

                <div className="mt-auto flex items-center justify-between gap-1.5">
                  <div
                    className={cn(
                      "inline-flex items-center gap-1 rounded-lg border border-white/10 bg-background/30 px-1.5 py-0.5",
                      layout === "portal" && "gap-2 rounded-xl px-2 py-1",
                    )}
                  >
                    <Button
                      type="button"
                      variant="ghost"
                      size="sm"
                      aria-label="Diminuir quantidade"
                      onClick={() => decrement(p._id, p.priceCents, p.stockQty)}
                      disabled={qty <= 0}
                      className={cn("h-7 w-7 p-0", layout === "portal" && "h-8 w-8")}
                    >
                      <Minus className={cn("h-3.5 w-3.5", layout === "portal" && "h-4 w-4")} />
                    </Button>
                    <span
                      className={cn(
                        "w-5 text-center text-xs font-bold tabular-nums",
                        layout === "portal" && "w-6 text-sm",
                      )}
                    >
                      {qty}
                    </span>
                    <Button
                      type="button"
                      variant="ghost"
                      size="sm"
                      aria-label="Aumentar quantidade"
                      onClick={() => increment(p._id, p.priceCents, p.stockQty)}
                      disabled={outOfStock || atLimit}
                      className={cn("h-7 w-7 p-0", layout === "portal" && "h-8 w-8")}
                    >
                      <Plus className={cn("h-3.5 w-3.5", layout === "portal" && "h-4 w-4")} />
                    </Button>
                  </div>

                  <Button
                    type="button"
                    variant={qty > 0 ? "default" : "outline"}
                    className={cn(
                      "rounded-lg text-xs shrink-0",
                      layout === "portal" ? "rounded-xl text-xs sm:text-sm" : "h-8 px-2.5",
                    )}
                    disabled={outOfStock}
                    onClick={() =>
                      qty > 0
                        ? setQty(p._id, 0, p.priceCents, p.stockQty)
                        : increment(p._id, p.priceCents, p.stockQty)
                    }
                  >
                    {qty > 0 ? "Remover" : "Adicionar"}
                  </Button>
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );

  const checkoutSection = (
    <PublicStoreCheckout
      ctId={ctId}
      cart={cart}
      buyerMode={initialBuyerMode}
      layout={layout}
      primaryColor={primaryColor}
      onOrderCreated={onOrderCreated}
      checkoutDisabled={checkoutDisabled}
      checkoutPhase={checkoutPhase}
      onBuyerValidated={onBuyerValidated}
      showBuyerModeTabs={showBuyerModeTabs}
      showSectionTitle={layout !== "portal"}
      initialBuyer={initialBuyer}
    />
  );

  const productsCtaSection = (
    <div className="space-y-4">
      <div className="rounded-2xl border border-white/10 bg-background/40 p-5 space-y-4">
        <h2 className="text-sm font-black uppercase tracking-widest text-muted-foreground">
          Seu carrinho
        </h2>

        <div className="flex items-center justify-between rounded-xl border border-white/10 bg-background/30 p-3">
          <span className="text-sm text-muted-foreground">Total</span>
          <span
            className="text-lg font-black tabular-nums"
            style={layout === "portal" ? { color: primaryColor } : undefined}
          >
            {formatCurrency(totalCents / 100)}
          </span>
        </div>

        <Button
          type="button"
          className={cn(
            "h-12 w-full rounded-2xl text-base font-black",
            layout === "portal" && "shadow-lg",
          )}
          style={layout === "portal" ? { backgroundColor: primaryColor } : undefined}
          disabled={checkoutDisabled || totalCents <= 0}
          onClick={goToCheckoutTab}
        >
          Finalizar pedido
          <ArrowRight className="ml-2 h-5 w-5" />
        </Button>

        <p className="text-xs text-muted-foreground leading-relaxed">
          Você vai confirmar dados e forma de pagamento na próxima etapa.
        </p>
      </div>
    </div>
  );

  const productsContent =
    layout === "landing" ? (
      productsSection
    ) : (
      <div className={wrapperClass}>
        {productsSection}
        {productsCtaSection}
      </div>
    );

  const checkoutContent = <div className="space-y-4">{checkoutSection}</div>;

  if (!showTabs) {
    return tab === "checkout" ? checkoutContent : productsContent;
  }

  return (
    <Tabs value={tab} onValueChange={(v) => setTab(v as CatalogTab)}>
      <TabsList className="w-full">
        <TabsTrigger value="products" className="flex-1">
          Produtos
        </TabsTrigger>
        <TabsTrigger value="checkout" className="flex-1" disabled={totalCents <= 0}>
          Finalizar pedido
        </TabsTrigger>
      </TabsList>

      <TabsContent value="products" className="mt-4">
        {productsContent}
      </TabsContent>

      <TabsContent value="checkout" className="mt-4">
        {checkoutContent}
      </TabsContent>
    </Tabs>
  );
}
