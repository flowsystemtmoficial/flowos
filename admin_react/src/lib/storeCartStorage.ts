import type { StoreCart } from "@/components/store/PublicStoreCatalog";

export function storeCartStorageKey(ctId: string) {
  return `fightflow_store_cart_${ctId}`;
}

export function loadStoreCart(ctId: string): StoreCart {
  if (typeof window === "undefined") return {};
  try {
    const raw = localStorage.getItem(storeCartStorageKey(ctId));
    if (!raw) return {};
    const parsed = JSON.parse(raw) as StoreCart;
    if (parsed && typeof parsed === "object") return parsed;
  } catch {
    // ignore corrupt storage
  }
  return {};
}

export function saveStoreCart(ctId: string, cart: StoreCart) {
  if (typeof window === "undefined") return;
  if (Object.keys(cart).length === 0) {
    localStorage.removeItem(storeCartStorageKey(ctId));
    return;
  }
  localStorage.setItem(storeCartStorageKey(ctId), JSON.stringify(cart));
}

export function getStoreCartItemCount(cart: StoreCart): number {
  return Object.values(cart).reduce((sum, item) => sum + item.qty, 0);
}

export function getStoreCartTotalCents(cart: StoreCart): number {
  return Object.entries(cart).reduce((sum, [, item]) => sum + item.qty * item.priceCents, 0);
}

export function clampQtyToStock(qty: number, stockQty: number | undefined): number {
  if (stockQty == null) return qty;
  const stock = Number(stockQty);
  if (!Number.isFinite(stock) || stock <= 0) return 0;
  return Math.min(Math.max(0, Math.floor(qty)), stock);
}

/** Atualiza preços do carrinho local conforme catálogo do servidor. */
export function syncStoreCartPrices(
  cart: StoreCart,
  products: ReadonlyArray<{ _id: string; priceCents: number }>,
): StoreCart {
  const priceById = new Map(products.map((p) => [p._id, p.priceCents]));
  const next: StoreCart = {};
  let changed = false;

  for (const [productId, item] of Object.entries(cart)) {
    const serverPrice = priceById.get(productId);
    if (serverPrice === undefined) {
      changed = true;
      continue;
    }
    if (item.priceCents !== serverPrice) changed = true;
    next[productId] = { qty: item.qty, priceCents: serverPrice };
  }

  if (!changed && Object.keys(next).length === Object.keys(cart).length) {
    return cart;
  }
  return next;
}

export function addProductToStoreCart(
  ctId: string,
  productId: string,
  priceCents: number,
  qtyToAdd = 1,
  stockQty?: number,
): StoreCart {
  const cart = loadStoreCart(ctId);
  const currentQty = cart[productId]?.qty ?? 0;
  const nextQty = clampQtyToStock(currentQty + qtyToAdd, stockQty);
  const next: StoreCart = { ...cart };
  if (nextQty <= 0) {
    delete next[productId];
  } else {
    next[productId] = { qty: nextQty, priceCents };
  }
  saveStoreCart(ctId, next);
  return next;
}
