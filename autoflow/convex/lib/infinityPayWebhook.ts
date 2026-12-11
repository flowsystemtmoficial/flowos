export type InfinityPayWebhookPayload = {
  invoice_slug: string;
  amount: number;
  paid_amount: number;
  installments: number;
  capture_method: "credit_card" | "pix";
  transaction_nsu: string;
  order_nsu: string;
  receipt_url: string;
  items: Array<{
    quantity: number;
    price: number;
    description: string;
  }>;
};

export function parseInfinityPayWebhookPayload(
  value: unknown,
): InfinityPayWebhookPayload | null {
  if (!value || typeof value !== "object") return null;

  const obj = value as Record<string, unknown>;
  const captureMethod = obj.capture_method;
  if (captureMethod !== "pix" && captureMethod !== "credit_card") {
    return null;
  }

  if (
    typeof obj.invoice_slug !== "string" ||
    typeof obj.transaction_nsu !== "string" ||
    typeof obj.order_nsu !== "string" ||
    typeof obj.receipt_url !== "string" ||
    typeof obj.amount !== "number" ||
    typeof obj.paid_amount !== "number" ||
    typeof obj.installments !== "number" ||
    !Array.isArray(obj.items)
  ) {
    return null;
  }

  const items: InfinityPayWebhookPayload["items"] = [];
  for (const item of obj.items) {
    if (
      !item ||
      typeof item !== "object" ||
      typeof (item as { quantity?: unknown }).quantity !== "number" ||
      typeof (item as { price?: unknown }).price !== "number" ||
      typeof (item as { description?: unknown }).description !== "string"
    ) {
      return null;
    }
    items.push({
      quantity: (item as { quantity: number }).quantity,
      price: (item as { price: number }).price,
      description: (item as { description: string }).description,
    });
  }

  return {
    invoice_slug: obj.invoice_slug,
    amount: obj.amount,
    paid_amount: obj.paid_amount,
    installments: obj.installments,
    capture_method: captureMethod,
    transaction_nsu: obj.transaction_nsu,
    order_nsu: obj.order_nsu,
    receipt_url: obj.receipt_url,
    items,
  };
}
