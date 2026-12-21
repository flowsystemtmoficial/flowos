// Checkout Integrado da InfinityPay: cada revenda informa a InfiniteTag (handle)
// e o dinheiro cai direto na conta dela. A API pública não usa chave.
import crypto from 'crypto';

const LINKS_URL = 'https://api.checkout.infinitepay.io/links';
const CHECK_URL = 'https://api.checkout.infinitepay.io/payment_check';
export const MIN_PRICE_CENTS = 100;

export const normalizeHandle = (handle) => String(handle || '').replace(/^[$@]/, '').toLowerCase().trim();

export function formatPhone(phone) {
  const digits = String(phone || '').replace(/\D/g, '');
  if (digits.length < 10) return undefined;
  return digits.length <= 11 ? `+55${digits}` : `+${digits}`;
}

export function webhookUrl() {
  const token = process.env.INFINITYPAY_WEBHOOK_TOKEN;
  if (!token) return undefined;
  const base = (process.env.PUBLIC_API_URL || 'https://api.fgaos.com.br').replace(/\/$/, '');
  return `${base}/api/webhooks/infinitypay?token=${encodeURIComponent(token)}`;
}

async function post(url, body) {
  const response = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  if (!response.ok) {
    const err = new Error(`Erro na InfinityPay (${response.status}): ${(await response.text()).slice(0, 300)}`);
    err.statusCode = 502;
    throw err;
  }
  return response.json();
}

export async function createCheckoutLink({ handle, orderNsu, amountCents, description, customer }) {
  const appUrl = process.env.AUTOFLOW_APP_URL?.replace(/\/$/, '');
  const json = await post(LINKS_URL, {
    handle: normalizeHandle(handle),
    order_nsu: orderNsu,
    webhook_url: webhookUrl(),
    redirect_url: appUrl ? `${appUrl}/` : undefined,
    customer,
    items: [{ quantity: 1, price: amountCents, description }],
  });
  if (typeof json?.url !== 'string') throw new Error('Resposta inválida da InfinityPay.');
  return json.url;
}

// Valida o handle criando um link mínimo de R$ 1,00.
export async function verifyHandle(handle) {
  await createCheckoutLink({
    handle,
    orderNsu: `verify_${crypto.randomUUID()}`,
    amountCents: MIN_PRICE_CENTS,
    description: 'Verificação AutoFlow',
  });
}

export async function checkPayment({ handle, orderNsu, transactionNsu, slug }) {
  const json = await post(CHECK_URL, {
    handle: normalizeHandle(handle),
    order_nsu: orderNsu,
    transaction_nsu: transactionNsu || undefined,
    slug: slug || undefined,
  });
  return {
    paid: json?.paid === true,
    paidAmountCents: typeof json?.paid_amount === 'number' ? json.paid_amount : null,
    captureMethod: json?.capture_method === 'credit_card' ? 'credit_card' : 'pix',
  };
}
