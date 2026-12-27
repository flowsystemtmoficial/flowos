// Produto do pedido no servidor. No navegador use `P` (product.ts).
import { headers } from "next/headers";
import { isProductId, productFromHost, PRODUCTS, type GestaoProduct } from "./product";

export const PRODUCT_HEADER = "x-gestao-produto";

export async function serverProduct(): Promise<GestaoProduct> {
  const h = await headers();
  const set = h.get(PRODUCT_HEADER);
  if (isProductId(set)) return PRODUCTS[set];
  return PRODUCTS[productFromHost(h.get("x-forwarded-host") || h.get("host") || "")];
}
