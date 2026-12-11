import crypto from 'crypto';

const INFINITYPAY_API_BASE = process.env.INFINITYPAY_API_BASE || 'https://api.infinitepay.io/v2';

// NOTA: a integração real da InfinityPay precisa ser validada com credenciais de
// sandbox/produção — a estrutura abaixo segue o mesmo padrão de fetch direto (sem SDK)
// usado em mercadopago.js, mas os endpoints/payloads exatos devem ser conferidos na
// documentação oficial da InfinityPay antes de ir para produção.

/**
 * Cria uma cobrança (Pix ou cartão) na InfinityPay para uma parcela.
 */
export const createInfinityPayCharge = async ({ apiKey, handle, amountCents, description, externalReference, captureMethod }) => {
  if (!apiKey) {
    throw new Error('Conta InfinityPay não configurada (apiKey ausente).');
  }

  const idempotencyKey = crypto.randomUUID();

  const response = await fetch(`${INFINITYPAY_API_BASE}/checkout/links`, {
    method: 'POST',
    headers: {
      'Authorization': `Bearer ${apiKey}`,
      'Content-Type': 'application/json',
      'X-Idempotency-Key': idempotencyKey,
    },
    body: JSON.stringify({
      handle,
      amount: amountCents,
      description,
      external_reference: externalReference,
      capture_method: captureMethod || 'pix',
    }),
  });

  if (!response.ok) {
    const errBody = await response.text();
    throw new Error(`Erro na API da InfinityPay: ${response.status} - ${errBody}`);
  }

  return response.json();
};

/**
 * Consulta o status de uma cobrança na InfinityPay.
 */
export const getInfinityPayChargeStatus = async ({ apiKey, invoiceSlug }) => {
  if (!apiKey || !invoiceSlug) return null;

  const response = await fetch(`${INFINITYPAY_API_BASE}/checkout/links/${invoiceSlug}`, {
    headers: { 'Authorization': `Bearer ${apiKey}` },
  });

  if (!response.ok) return null;
  return response.json();
};

/**
 * Valida a assinatura/token de um webhook recebido da InfinityPay.
 */
export const isValidInfinityPayWebhook = (req) => {
  const expectedToken = process.env.INFINITYPAY_WEBHOOK_TOKEN;
  if (!expectedToken) return false;
  const receivedToken = req.headers['x-infinitypay-token'] || req.query?.token;
  return receivedToken === expectedToken;
};

export const handleInfinityPayWebhook = async (req) => {
  if (!isValidInfinityPayWebhook(req)) {
    const err = new Error('Token de webhook inválido.');
    err.statusCode = 401;
    throw err;
  }
  return req.body;
};
