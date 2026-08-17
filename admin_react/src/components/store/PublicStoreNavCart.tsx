import { useMemo, useState } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { ArrowRight, Minus, Plus, ShoppingCart } from "lucide-react";
import { Link } from "wouter";
import { Button } from "@/components/ui/button";
import {
  Sheet,
  SheetContent,
  SheetDescription,
  SheetHeader,
  SheetTitle,
  SheetTrigger,
} from "@/components/ui/sheet";
import { usePublicStoreCartOptional } from "@/hooks/use-public-store-cart";
import { clampQtyToStock } from "@/lib/storeCartStorage";
import { cn, formatCurrency } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";

type PublicStoreNavCartProps = {
  ctId: Id<"unidades">;
  primaryColor?: string;
  finalizeHref?: string;
  className?: string;
};

export function PublicStoreNavCart({
  ctId,
  primaryColor = "#f97316",
  finalizeHref = "/loja/finalizar",
  className,
}: PublicStoreNavCartProps) {
  const { toast } = useToast();
  const storeCart = usePublicStoreCartOptional();
  const [open, setOpen] = useState(false);

  const products = useQuery(api.store.listPublicProducts, { ctId });

  const cart = storeCart?.cart ?? {};
  const setCart = storeCart?.setCart;
  const itemCount = storeCart?.itemCount ?? 0;
  const totalCents = storeCart?.totalCents ?? 0;

  const cartLines = useMemo(() => {
    return Object.entries(cart)
      .filter(([, entry]) => entry.qty > 0)
      .map(([productId, entry]) => ({ productId, ...entry }));
  }, [cart]);

  const productById = useMemo(() => {
    const map = new Map<string, NonNullable<typeof products>[number]>();
    for (const p of products ?? []) map.set(p._id, p);
    return map;
  }, [products]);

  const showStockLimitToast = (stock: number) => {
    toast({
      variant: "destructive",
      title: "Estoque insuficiente",
      description:
        stock === 1 ? "Só há 1 unidade disponível." : `Só há ${stock} unidades disponíveis.`,
    });
  };

  const updateQty = (productId: string, qty: number, priceCents: number, stockQty?: number) => {
    if (!setCart) return;
    const clamped = clampQtyToStock(qty, stockQty);
    setCart((prev) => {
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
    updateQty(productId, currentQty + 1, priceCents, stockQty);
  };

  const decrement = (productId: string, priceCents: number, stockQty?: number) => {
    const currentQty = cart[productId]?.qty ?? 0;
    updateQty(productId, currentQty - 1, priceCents, stockQty);
  };

  return (
    <Sheet open={open} onOpenChange={setOpen}>
      <SheetTrigger asChild>
        <Button
          variant="ghost"
          size="icon"
          className={cn(
            "relative text-foreground hover:text-foreground hover:bg-accent/60",
            className,
          )}
          aria-label={
            itemCount > 0 ? `Carrinho, ${itemCount} item${itemCount !== 1 ? "s" : ""}` : "Carrinho"
          }
        >
          <ShoppingCart className="w-5 h-5" strokeWidth={1.75} />
          {itemCount > 0 && (
            <span
              className={cn(
                "absolute -top-0.5 -right-0.5 min-w-[16px] h-4 px-1 rounded-full",
                "bg-destructive text-[10px] font-bold text-destructive-foreground",
                "flex items-center justify-center",
              )}
            >
              {itemCount > 9 ? "9+" : itemCount}
            </span>
          )}
        </Button>
      </SheetTrigger>

      <SheetContent side="right" className="flex w-full flex-col sm:max-w-md">
        <SheetHeader>
          <SheetTitle>Seu carrinho</SheetTitle>
          <SheetDescription>
            {itemCount > 0
              ? `${itemCount} item${itemCount !== 1 ? "s" : ""} no carrinho`
              : "Nenhum item adicionado ainda"}
          </SheetDescription>
        </SheetHeader>

        <div className="flex min-h-0 flex-1 flex-col gap-4 py-4">
          {cartLines.length === 0 ? (
            <div className="flex flex-1 flex-col items-center justify-center rounded-xl border border-dashed border-border bg-muted/20 px-6 py-10 text-center">
              <ShoppingCart className="h-10 w-10 text-muted-foreground/40 mb-3" />
              <p className="font-medium text-foreground">Seu carrinho está vazio</p>
              <p className="mt-1 text-sm text-muted-foreground">
                Adicione produtos na loja para continuar.
              </p>
            </div>
          ) : (
            <ul className="min-h-0 flex-1 space-y-3 overflow-y-auto pr-1">
              {cartLines.map((line) => {
                const product = productById.get(line.productId);
                const stockQty = product?.stockQty;
                const atLimit =
                  stockQty != null &&
                  Number.isFinite(Number(stockQty)) &&
                  line.qty >= Number(stockQty);

                return (
                  <li
                    key={line.productId}
                    className="rounded-xl border border-border bg-card p-3 space-y-2"
                  >
                    <div className="flex items-start justify-between gap-3">
                      <div className="min-w-0">
                        <p className="font-bold text-sm truncate">{product?.name ?? "Produto"}</p>
                        <p className="text-xs text-muted-foreground tabular-nums">
                          {formatCurrency(line.priceCents / 100)} × {line.qty}
                        </p>
                      </div>
                      <p className="shrink-0 font-black text-sm tabular-nums">
                        {formatCurrency((line.priceCents * line.qty) / 100)}
                      </p>
                    </div>

                    <div className="inline-flex items-center gap-2 rounded-lg border border-border bg-muted/30 px-2 py-1">
                      <Button
                        type="button"
                        variant="ghost"
                        size="sm"
                        className="h-7 w-7 p-0"
                        aria-label="Diminuir quantidade"
                        onClick={() => decrement(line.productId, line.priceCents, stockQty)}
                      >
                        <Minus className="h-3.5 w-3.5" />
                      </Button>
                      <span className="w-5 text-center text-sm font-bold tabular-nums">
                        {line.qty}
                      </span>
                      <Button
                        type="button"
                        variant="ghost"
                        size="sm"
                        className="h-7 w-7 p-0"
                        aria-label="Aumentar quantidade"
                        disabled={atLimit}
                        onClick={() => increment(line.productId, line.priceCents, stockQty)}
                      >
                        <Plus className="h-3.5 w-3.5" />
                      </Button>
                    </div>
                  </li>
                );
              })}
            </ul>
          )}

          <div className="shrink-0 space-y-3 border-t border-border pt-4">
            <div className="flex items-center justify-between">
              <span className="text-sm text-muted-foreground">Total</span>
              <span className="text-lg font-black tabular-nums">
                {formatCurrency(totalCents / 100)}
              </span>
            </div>

            <Link href={finalizeHref}>
              <Button
                type="button"
                className="h-12 w-full rounded-xl text-base font-black"
                style={{ backgroundColor: primaryColor }}
                disabled={totalCents <= 0}
                onClick={() => setOpen(false)}
              >
                Finalizar pedido
                <ArrowRight className="ml-2 h-5 w-5" />
              </Button>
            </Link>

            <p className="text-xs text-muted-foreground leading-relaxed text-center">
              Você vai confirmar dados e forma de pagamento na próxima etapa.
            </p>
          </div>
        </div>
      </SheetContent>
    </Sheet>
  );
}
