export const MENSALIDADES_ROUTES = {
  base: "/mensalidades",
  pixPayment: (paymentId: string) => `/mensalidades/pix/${paymentId}`,
  proof: (paymentId: string) => `/mensalidades/pix/${paymentId}/comprovante`,
} as const;

export function isMensalidadesPixPath(path: string): boolean {
  const pathname = path.split("?")[0]?.split("#")[0] ?? path;
  return /^\/mensalidades\/pix\/[^/]+$/.test(pathname);
}

export function isMensalidadesProofPath(path: string): boolean {
  const pathname = path.split("?")[0]?.split("#")[0] ?? path;
  return /^\/mensalidades\/pix\/[^/]+\/comprovante$/.test(pathname);
}
