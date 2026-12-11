export const INFINITYPAY_SIGNUP_URL =
  "https://buy.infinitepay.io/cadastro/onboarding/checkout-integrado/celular";

export const INFINITYPAY_DOCS_URL = "https://www.infinitepay.io/checkout";

export const INFINITYPAY_MIN_PRICE_REAIS = 1;

export const INFINITYPAY_SETUP_STEPS = [
  { id: "account", short: "Conta", title: "Criar conta" },
  { id: "pix", short: "Chave Pix", title: "Chave Pix" },
  { id: "handle", short: "InfiniteTag", title: "Conectar InfiniteTag" },
  { id: "done", short: "Pronto", title: "Configuração concluída" },
] as const;
