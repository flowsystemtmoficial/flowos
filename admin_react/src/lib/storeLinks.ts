import type { Id } from "@convex/_generated/dataModel";
import type { MyCT } from "@/hooks/use-ct-context";

function stripProtocol(domainOrUrl: string): string {
  return domainOrUrl.trim().replace(/^https?:\/\//, "");
}

export function getPublicStoreBaseUrl(myCT: MyCT | null | undefined): string {
  const rawCustom = myCT?.customDomain?.trim() ?? "";
  if (rawCustom) return `https://${stripProtocol(rawCustom)}`;

  const subdomain = myCT?.subdomain?.trim() ?? "";
  if (subdomain) return `https://${subdomain}.fightflowtm.com.br`;

  return window.location.origin;
}

export function getPublicStoreUrl(myCT: MyCT | null | undefined): string {
  return `${getPublicStoreBaseUrl(myCT)}/loja`;
}

export function getPublicStoreProductUrl(
  myCT: MyCT | null | undefined,
  productId: Id<"storeProducts"> | string,
): string {
  return `${getPublicStoreBaseUrl(myCT)}/loja/produto/${productId}`;
}

export function getPublicStoreFinalizeUrl(myCT: MyCT | null | undefined): string {
  return `${getPublicStoreBaseUrl(myCT)}/loja/finalizar`;
}

export function getPublicStoreFinalizeAlunoUrl(myCT: MyCT | null | undefined): string {
  return `${getPublicStoreBaseUrl(myCT)}/loja/finalizar/aluno`;
}

export function getPublicStoreFinalizeClienteUrl(myCT: MyCT | null | undefined): string {
  return `${getPublicStoreBaseUrl(myCT)}/loja/finalizar/cliente`;
}

export function getPublicStoreOrderPixPath(
  orderId: Id<"storeOrders"> | string,
  email: string,
): string {
  return `/loja/pedido/${orderId}/pix?email=${encodeURIComponent(email)}`;
}

export function getPublicStoreOrderProofPath(
  orderId: Id<"storeOrders"> | string,
  email: string,
): string {
  return `/loja/pedido/${orderId}/comprovante?email=${encodeURIComponent(email)}`;
}

export function getPublicStoreOrderPath(
  orderId: Id<"storeOrders"> | string,
  email: string,
): string {
  return `/loja/pedido/${orderId}?email=${encodeURIComponent(email)}`;
}

export function getPublicStoreOrderPixUrl(
  myCT: MyCT | null | undefined,
  orderId: Id<"storeOrders"> | string,
  email: string,
): string {
  return `${getPublicStoreBaseUrl(myCT)}${getPublicStoreOrderPixPath(orderId, email)}`;
}

export function getPublicStoreOrderProofUrl(
  myCT: MyCT | null | undefined,
  orderId: Id<"storeOrders"> | string,
  email: string,
): string {
  return `${getPublicStoreBaseUrl(myCT)}${getPublicStoreOrderProofPath(orderId, email)}`;
}

export function getPublicStoreOrderUrl(
  myCT: MyCT | null | undefined,
  orderId: Id<"storeOrders"> | string,
  email: string,
): string {
  return `${getPublicStoreBaseUrl(myCT)}${getPublicStoreOrderPath(orderId, email)}`;
}
