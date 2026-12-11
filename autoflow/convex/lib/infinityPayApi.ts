import {
  INFINITYPAY_LINKS_URL,
  INFINITYPAY_PAYMENT_CHECK_URL,
  buildInfinityPayWebhookUrl,
  INFINITYPAY_MIN_PRICE_CENTS,
  normalizeHandle,
  requireAppUrl,
  type InfinityPayCustomer,
} from "./infinityPayConfig";
import { generateSecureToken } from "../cryptoUtils";

export type CreateLinkItem = {
  quantity: number;
  price: number;
  description: string;
};

export type CreateLinkParams = {
  handle: string;
  orderNsu: string;
  items: CreateLinkItem[];
  redirectUrl?: string;
  webhookUrl?: string;
  customer?: InfinityPayCustomer;
};

export type PaymentCheckParams = {
  handle: string;
  orderNsu: string;
  transactionNsu?: string;
  slug?: string;
};

export type PaymentCheckResult = {
  success: boolean;
  paid: boolean;
  amount?: number;
  paidAmount?: number;
  captureMethod?: "pix" | "credit_card";
  transactionNsu?: string;
  receiptUrl?: string;
};

export async function createInfinityPayCheckoutLink(
  params: CreateLinkParams,
): Promise<string> {
  const appUrl = requireAppUrl();
  const body: Record<string, unknown> = {
    handle: normalizeHandle(params.handle),
    redirect_url: params.redirectUrl ?? `${appUrl}/pagamento/obrigado`,
    webhook_url: params.webhookUrl ?? buildInfinityPayWebhookUrl(),
    order_nsu: params.orderNsu,
    items: params.items,
  };
  if (params.customer) {
    body.customer = params.customer;
  }

  const response = await fetch(INFINITYPAY_LINKS_URL, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });

  if (!response.ok) {
    const text = await response.text();
    throw new Error(
      `Falha ao criar link InfinityPay (${response.status}): ${text}`,
    );
  }

  const json: unknown = await response.json();
  if (
    !json ||
    typeof json !== "object" ||
    !("url" in json) ||
    typeof (json as { url?: unknown }).url !== "string"
  ) {
    throw new Error("Resposta inválida da InfinityPay (campo url ausente).");
  }

  return (json as { url: string }).url;
}

/** Valida se o handle existe tentando criar um link mínimo (R$ 1,00). */
export async function verifyInfinityPayHandle(handle: string): Promise<void> {
  const normalized = normalizeHandle(handle);
  if (!normalized) {
    throw new Error("Handle inválido.");
  }

  const orderNsu = `verify_${generateSecureToken()}`;
  await createInfinityPayCheckoutLink({
    handle: normalized,
    orderNsu,
    items: [
      {
        quantity: 1,
        price: INFINITYPAY_MIN_PRICE_CENTS,
        description: "Verificação AutoFlow",
      },
    ],
    webhookUrl: buildInfinityPayWebhookUrl(),
  });
}

export async function checkInfinityPayPayment(
  params: PaymentCheckParams,
): Promise<PaymentCheckResult> {
  const body: Record<string, string> = {
    handle: normalizeHandle(params.handle),
    order_nsu: params.orderNsu,
  };
  if (params.transactionNsu) {
    body.transaction_nsu = params.transactionNsu;
  }
  if (params.slug) {
    body.slug = params.slug;
  }

  const response = await fetch(INFINITYPAY_PAYMENT_CHECK_URL, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });

  if (!response.ok) {
    const text = await response.text();
    throw new Error(
      `Falha ao consultar pagamento InfinityPay (${response.status}): ${text}`,
    );
  }

  const json: unknown = await response.json();
  if (!json || typeof json !== "object") {
    throw new Error("Resposta inválida da InfinityPay (payment_check).");
  }

  const record = json as Record<string, unknown>;
  const paid = record.paid === true;
  const success = record.success === true || paid;
  const captureRaw = record.capture_method;
  const captureMethod =
    captureRaw === "pix" || captureRaw === "credit_card"
      ? captureRaw
      : undefined;

  return {
    success,
    paid,
    amount: typeof record.amount === "number" ? record.amount : undefined,
    paidAmount:
      typeof record.paid_amount === "number" ? record.paid_amount : undefined,
    captureMethod,
    transactionNsu:
      typeof record.transaction_nsu === "string"
        ? record.transaction_nsu
        : undefined,
    receiptUrl:
      typeof record.receipt_url === "string" ? record.receipt_url : undefined,
  };
}
