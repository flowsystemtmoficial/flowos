# ImobGrowth: roteiro de teste do PIX (produção, valor baixo)

Objetivo: provar o ciclo **fatura → PIX → webhook do Mercado Pago → baixa** com um tenant separado do `assisalmeida`.
O pagamento é real (R$ 1,00) e feito por você. A conferência do lado do servidor é só leitura.

## Como o fluxo funciona (resumo do código)
- O corretor abre **Plano** no app → `imob:getMyInvoices` / `createMyPix` → `getOrCreatePix` (`servidor/src/imobgrowth/billing.js`).
- Exige `monthly_fee > 0` e e-mail do tenant. Sem trial, a 1ª fatura vence hoje e já é pagável (janela de 10 dias antes do vencimento).
- O PIX sai de uma das contas `MP_TOKEN_1..3` em rodízio (a conta fica gravada em `ig_invoices.mp_account`). O PIX vale 24 h no Mercado Pago; acima de 12 h o app gera outro.
- O pagamento volta em `POST /webhook/mercadopago` → `settleImobPayment` → fatura `paid`, tenant `em_dia`, `started_at` preenchido.
- Defesa: valor aprovado menor que a fatura vira `amount_mismatch` e **não** baixa.

## Antes de começar (confira)
1. **Webhook no painel do Mercado Pago.** O código não envia `notification_url` ao criar o pagamento (`createPixPayment`), então a URL `https://api.fgaos.com.br/webhook/mercadopago` precisa estar cadastrada em **cada** conta/aplicação MP (1, 2 e 3), com o evento "Pagamentos". Não consigo ver isso daqui.
2. **E-mail do tenant de teste diferente do e-mail das contas MP.** O Mercado Pago pode recusar pagador igual ao dono da conta que recebe (não testei). Use um e-mail seu de outro domínio ou um alias.
3. **Pague pelo app do seu banco**, não por uma das contas MP que recebem (o Mercado Pago costuma barrar pagar a si mesmo).

## Passo a passo
1. **Triforce › ImobGrowth › Clientes › Novo cliente**
   - Nome: `Teste PIX` · slug: `teste-pix`
   - E-mail: o do item 2 acima · WhatsApp e dono: preencha qualquer valor
   - Plano (nome livre): `Teste` · **Mensalidade: 1,00** · dia de vencimento: o de hoje · sem trial
   - Deixe **plano do catálogo** em branco (não depende do catálogo publicado).
   - Crie o login do cliente na própria tela (papel `imobgrowth_admin`).
2. **App do corretor** (web em `imobgrowth.fgaos.com.br/app` ou o APK): entre com o login do `teste-pix` › **Plano**.
3. Toque em gerar PIX. Deve mostrar QR + copia-e-cola de **R$ 1,00**, referência do mês atual.
4. Pague pelo banco.
5. Volte ao app: a fatura deve aparecer como paga em alguns segundos.

## Conferência (eu rodo, só leitura)
```sql
-- fatura e baixa
SELECT i.reference_month, i.amount, i.status, i.mp_account, i.paid_at, i.pix_created_at
FROM ig_invoices i JOIN ig_tenants t ON t.id = i.tenant_id WHERE t.slug = 'teste-pix';

-- efeito no tenant
SELECT slug, payment_status, started_at, monthly_fee FROM ig_tenants WHERE slug = 'teste-pix';
```
Esperado: `status = paid`, `paid_at` preenchido, `payment_status = em_dia`, `started_at = hoje`.

## Se der errado
| Sintoma | Causa provável |
|---|---|
| "Seu plano ainda não tem valor definido" | `monthly_fee` ficou 0 |
| "Cadastre um e-mail no perfil" | tenant sem e-mail |
| Erro `Payer email forbidden` do MP | e-mail do pagador igual ao dono da conta MP |
| PIX gerado, pagou, fatura continua `pending` | webhook não cadastrado na conta MP indicada em `mp_account`; ver `vps_get_logs` por `[Webhook MP]` |
| `amount_mismatch` nos logs | valor pago menor que a fatura |
| "Cobrança por PIX indisponível" | `createPix` não injetado / sem tokens MP no `.env` |

## Depois do teste
- O R$ 1,00 pago aparece como receita nos **KPIs** do ImobGrowth (soma `ig_invoices` pagas). Para não poluir: suspenda o tenant (`status = suspended`) e anote, ou apague a fatura e o tenant com um procedimento seu.
- Estorne o PIX no Mercado Pago se quiser recuperar o valor.
- Nunca reutilize `teste-pix` como cliente real.
