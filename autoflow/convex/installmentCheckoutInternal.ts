import { v } from "convex/values";
import { internalAction } from "./_generated/server";
import { internal } from "./_generated/api";
import type { Id } from "./_generated/dataModel";
import { generateSecureToken } from "./cryptoUtils";
import { createInfinityPayCheckoutLink } from "./lib/infinityPayApi";
import {
  buildInfinityPayCustomer,
  buildInfinityPayWebhookUrl,
  INFINITYPAY_MIN_PRICE_CENTS,
  requireAppUrl,
} from "./lib/infinityPayConfig";

type InstallmentForCheckout = {
  _id: Id<"vehicleInstallments">;
  saleId: Id<"vehicleSales">;
  agencyId: Id<"cts">;
  clientId: Id<"clients">;
  installmentNumber: number;
  expectedAmount: number;
  dueDate: string;
  vehicleId: Id<"vehicles">;
  status: "pending" | "paid" | "late" | "cancelled";
};

type PaymentChargeSummary = {
  _id: Id<"paymentCharges">;
  orderNsu: string;
  amount: number;
  status: "created" | "pending" | "paid" | "expired" | "canceled" | "failed";
  providerInvoiceSlug?: string;
  providerTransactionNsu?: string;
  checkoutUrl: string;
  paidAt?: number;
};

type ClientForCheckout = {
  name: string;
  email?: string;
  phone?: string;
};

type EnsureCheckoutResult = {
  paymentChargeId: Id<"paymentCharges">;
  checkoutUrl: string;
  orderNsu: string;
};

const ensureCheckoutResultValidator = v.object({
  paymentChargeId: v.id("paymentCharges"),
  checkoutUrl: v.string(),
  orderNsu: v.string(),
});

export const ensureCheckoutForInstallment = internalAction({
  args: {
    ctId: v.id("cts"),
    installmentId: v.id("vehicleInstallments"),
    redirectUrl: v.optional(v.string()),
    expiresInMinutes: v.optional(v.number()),
  },
  returns: ensureCheckoutResultValidator,
  handler: async (ctx, args): Promise<EnsureCheckoutResult> => {
    const account = await ctx.runQuery(internal.infinityPayInternal.getAccountByCt, {
      ctId: args.ctId,
    });
    if (!account) {
      throw new Error("InfinityPay não conectado para este CT.");
    }

    const installment: InstallmentForCheckout | null = await ctx.runQuery(
      internal.infinityPayInternal.getInstallmentForCt,
      { ctId: args.ctId, installmentId: args.installmentId },
    );
    if (!installment) {
      throw new Error("Parcela não encontrada.");
    }
    if (installment.status === "paid") {
      throw new Error("Esta parcela já foi paga.");
    }
    if (installment.status === "cancelled") {
      throw new Error("Esta parcela foi cancelada.");
    }

    const existingCharge: PaymentChargeSummary | null = await ctx.runQuery(
      internal.infinityPayInternal.getLatestChargeForInstallment,
      { installmentId: args.installmentId },
    );
    if (
      existingCharge &&
      (existingCharge.status === "created" || existingCharge.status === "pending")
    ) {
      return {
        paymentChargeId: existingCharge._id,
        checkoutUrl: existingCharge.checkoutUrl,
        orderNsu: existingCharge.orderNsu,
      };
    }

    const appUrl = requireAppUrl();
    const orderNsu = `af_${generateSecureToken()}`;
    const redirectUrl = args.redirectUrl ?? `${appUrl}/pagamento/obrigado`;

    const amountCents = Math.round(installment.expectedAmount * 100);
    if (!Number.isFinite(amountCents) || amountCents <= 0) {
      throw new Error("Valor inválido para cobrança.");
    }
    if (amountCents < INFINITYPAY_MIN_PRICE_CENTS) {
      throw new Error(
        `Valor mínimo para cobrança InfinityPay é R$ ${(INFINITYPAY_MIN_PRICE_CENTS / 100).toFixed(2).replace(".", ",")}.`,
      );
    }

    const client: ClientForCheckout | null = await ctx.runQuery(
      internal.infinityPayInternal.getClientForCt,
      {
        ctId: args.ctId,
        clientId: installment.clientId,
      },
    );
    const customer = client
      ? buildInfinityPayCustomer({
          name: client.name,
          email: client.email,
          phone: client.phone,
        })
      : undefined;

    const checkoutUrl = await createInfinityPayCheckoutLink({
      handle: account.handle,
      orderNsu,
      redirectUrl,
      webhookUrl: buildInfinityPayWebhookUrl(),
      customer,
      items: [
        {
          quantity: 1,
          price: amountCents,
          description: `Parcela ${installment.installmentNumber}`,
        },
      ],
    });

    const paymentChargeId: Id<"paymentCharges"> = await ctx.runMutation(
      internal.infinityPayInternal.createPaymentCharge,
      {
        ctId: args.ctId,
        installmentId: args.installmentId,
        orderNsu,
        checkoutUrl,
        amountCents,
        expiresInMinutes: args.expiresInMinutes,
      },
    );

    return { paymentChargeId, checkoutUrl, orderNsu };
  },
});
