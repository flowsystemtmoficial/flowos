import { useMemo, useState } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { Plus, Search } from "lucide-react";
import { ProductImageGallery } from "@/components/store/ProductImageGallery";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Skeleton } from "@/components/ui/skeleton";
import { useStoreCart } from "@/hooks/use-store-cart";
import { formatCurrency } from "@/lib/utils";

type StudentStoreCatalogProps = {
  ctId: Id<"unidades">;
};

export function StudentStoreCatalog({ ctId }: StudentStoreCatalogProps) {
  const products = useQuery(api.store.listPublicProducts, { ctId });
  const { cart, setCart } = useStoreCart();
  const [search, setSearch] = useState("");

  const filteredProducts = useMemo(() => {
    if (!products) return [];
    const term = search.trim().toLowerCase();
    if (!term) return products;
    return products.filter((p) => p.name.toLowerCase().includes(term));
  }, [products, search]);

  const increment = (productId: string, priceCents: number, stock: number) => {
    const currentQty = cart[productId]?.qty ?? 0;
    if (Number.isFinite(stock) && currentQty >= stock) return;
    setCart((prev) => ({
      ...prev,
      [productId]: { qty: currentQty + 1, priceCents },
    }));
  };

  if (products === undefined) {
    return (
      <div className="space-y-4">
        <Skeleton className="h-10 rounded-xl" />
        <div className="grid grid-cols-2 gap-3">
          {Array.from({ length: 6 }).map((_, i) => (
            <Skeleton key={i} className="h-48 rounded-xl" />
          ))}
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-4">
      <div className="relative">
        <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-muted-foreground" />
        <Input
          value={search}
          onChange={(e) => setSearch(e.target.value)}
          placeholder="Buscar"
          className="pl-9 rounded-xl bg-muted/40 border-border"
        />
      </div>

      {filteredProducts.length === 0 ? (
        <div className="rounded-xl border border-dashed border-border bg-muted/20 p-8 text-center">
          <p className="font-medium text-foreground">
            {products.length === 0
              ? "Ainda não há produtos disponíveis."
              : "Nenhum produto encontrado para sua busca."}
          </p>
        </div>
      ) : (
        <div className="grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-4">
          {filteredProducts.map((p) => {
            const stock = Number(p.stockQty ?? 0);
            const outOfStock = !Number.isFinite(stock) || stock <= 0;
            const qty = cart[p._id]?.qty ?? 0;
            const atLimit = Number.isFinite(stock) && qty >= stock;

            return (
              <div
                key={p._id}
                className="flex flex-col gap-2 rounded-xl border border-border bg-card p-2"
              >
                <ProductImageGallery
                  name={p.name}
                  imageUrls={p.imageUrls}
                  imageUrl={p.imageUrl}
                  aspectClass="aspect-square"
                  showThumbnails={false}
                  compactControls
                  className="rounded-lg overflow-hidden"
                />

                <p className="text-xs font-medium text-foreground line-clamp-2 min-h-[2rem]">
                  {p.name}
                </p>

                <div className="mt-auto flex items-center justify-between gap-1">
                  <p className="text-sm font-bold text-destructive tabular-nums">
                    {formatCurrency(p.priceCents / 100)}
                  </p>
                  <Button
                    type="button"
                    size="icon"
                    className="h-7 w-7 shrink-0 rounded-md bg-destructive hover:bg-destructive/90 text-destructive-foreground"
                    disabled={outOfStock || atLimit}
                    aria-label={`Adicionar ${p.name} ao carrinho`}
                    onClick={() => increment(p._id, p.priceCents, stock)}
                  >
                    <Plus className="h-4 w-4" />
                  </Button>
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}
