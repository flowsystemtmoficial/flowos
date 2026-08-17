import type { Id } from "@convex/_generated/dataModel";

export const STORE_ROUTES = {
  base: "/loja",
  hub: "/loja/produtos",
  produtos: "/loja/produtos",
  produtoNovo: "/loja/produtos/novo",
  produto: (id: Id<"storeProducts"> | string) => `/loja/produtos/${id}`,
  pedidos: "/loja/pedidos",
  pedidosSection: "/loja/produtos#pedidos",
  pedido: (id: Id<"storeOrders"> | string) => `/loja/pedidos/${id}`,
} as const;

export function isStorePath(path: string): boolean {
  const base = path.split("?")[0] ?? path;
  if (base === STORE_ROUTES.base) return true;
  if (base.startsWith(`${STORE_ROUTES.base}/`)) {
    // Rotas públicas não são admin hub
    if (base.startsWith("/loja/produto/")) return false;
    if (base.startsWith("/loja/pedido/")) return false;
    if (base.startsWith("/loja/finalizar")) return false;
    return true;
  }
  return false;
}

export function isAdminStorePath(path: string): boolean {
  return isStorePath(path);
}

export function isStoreHubPath(path: string): boolean {
  return isAdminStorePath(path);
}

export function isAdminStoreSubPagePath(path: string): boolean {
  const pathname = path.split("?")[0]?.split("#")[0] ?? path;
  const isProductEdit =
    pathname === STORE_ROUTES.produtoNovo ||
    (pathname.startsWith(`${STORE_ROUTES.produtos}/`) &&
      pathname !== STORE_ROUTES.produtos &&
      pathname !== `${STORE_ROUTES.produtos}/`);
  const isOrderDetail =
    pathname.startsWith(`${STORE_ROUTES.pedidos}/`) &&
    pathname !== STORE_ROUTES.pedidos &&
    pathname !== `${STORE_ROUTES.pedidos}/`;
  return isProductEdit || isOrderDetail;
}

export const STUDENT_STORE_ROUTES = {
  catalog: "/minha-loja",
  cart: "/minha-loja/carrinho",
  payment: (orderId: string) => `/minha-loja/pagamento/${orderId}`,
  proof: (orderId: string) => `/minha-loja/pagamento/${orderId}/comprovante`,
} as const;

export function isStudentStorePath(path: string): boolean {
  const pathname = path.split("?")[0]?.split("#")[0] ?? path;
  return (
    pathname === STUDENT_STORE_ROUTES.catalog ||
    pathname === `${STUDENT_STORE_ROUTES.catalog}/` ||
    pathname.startsWith(`${STUDENT_STORE_ROUTES.catalog}/`)
  );
}
