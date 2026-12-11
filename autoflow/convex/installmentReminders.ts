import { v } from "convex/values";
import { action, internalAction, internalMutation, internalQuery } from "./_generated/server";
import { internal } from "./_generated/api";
import type { Id } from "./_generated/dataModel";
import { validateCTAccessAction } from "./utils";
import {
  buildInstallmentChargeEmailHtml,
  buildInstallmentChargeMessage,
  formatDueDatePtBr,
  formatInstallmentLabel,
} from "./lib/installmentCollectionMessage";
import { buildWaMeUrl, todayIsoBrazil } from "./lib/whatsappLink";
import { PLATFORM_NAME } from "./lib/platform";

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

const dueReminderCandidateValidator = v.object({
  installmentId: v.id("vehicleInstallments"),
  ctId: v.id("cts"),
  clientId: v.id("clients"),
  vehicleId: v.id("vehicles"),
  installmentNumber: v.number(),
  expectedAmount: v.number(),
  dueDate: v.string(),
  clientName: v.string(),
  clientEmail: v.optional(v.string()),
  clientPhone: v.optional(v.string()),
  vehicleName: v.string(),
});

export const listDueForReminders = internalQuery({
  args: { today: v.string() },
  returns: v.array(dueReminderCandidateValidator),
  handler: async (ctx, args) => {
    const installments = await ctx.db
      .query("vehicleInstallments")
      .withIndex("by_dueDate", (q) => q.eq("dueDate", args.today))
      .collect();

    const results: Array<{
      installmentId: Id<"vehicleInstallments">;
      ctId: Id<"cts">;
      clientId: Id<"clients">;
      vehicleId: Id<"vehicles">;
      installmentNumber: number;
      expectedAmount: number;
      dueDate: string;
      clientName: string;
      clientEmail?: string;
      clientPhone?: string;
      vehicleName: string;
    }> = [];

    for (const installment of installments) {
      if (installment.status === "paid" || installment.status === "cancelled") {
        continue;
      }
      if (installment.dueReminderSentFor === args.today) {
        continue;
      }

      const account = await ctx.db
        .query("infinityPayAccounts")
        .withIndex("by_ct", (q) => q.eq("ctId", installment.agencyId))
        .unique();
      if (!account || account.status !== "connected") {
        continue;
      }
      if (account.dueRemindersEnabled === false) {
        continue;
      }

      const client = await ctx.db.get(installment.clientId);
      if (!client) continue;

      const vehicle = await ctx.db.get(installment.vehicleId);

      results.push({
        installmentId: installment._id,
        ctId: installment.agencyId,
        clientId: installment.clientId,
        vehicleId: installment.vehicleId,
        installmentNumber: installment.installmentNumber,
        expectedAmount: installment.expectedAmount,
        dueDate: installment.dueDate,
        clientName: client.name,
        clientEmail: client.email,
        clientPhone: client.phone,
        vehicleName: vehicle?.name ?? "Veículo",
      });
    }

    return results;
  },
});

export const markDueReminderSent = internalMutation({
  args: {
    installmentId: v.id("vehicleInstallments"),
    dueDate: v.string(),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    await ctx.db.patch(args.installmentId, {
      dueReminderSentFor: args.dueDate,
      updatedAt: Date.now(),
    });
    return null;
  },
});

export const notifyAgencyAdmins = internalMutation({
  args: {
    ctId: v.id("cts"),
    title: v.string(),
    message: v.string(),
    link: v.string(),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const admins = await ctx.db
      .query("users")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .collect();

    const now = Date.now();
    for (const user of admins) {
      if (user.role !== "admin") continue;
      await ctx.db.insert("notifications", {
        userId: user._id,
        title: args.title,
        message: args.message,
        type: "alert",
        status: "unread",
        link: args.link,
        createdAt: now,
      });
    }
    return null;
  },
});

export const prepareWhatsAppCharge = action({
  args: {
    token: v.string(),
    installmentId: v.id("vehicleInstallments"),
  },
  returns: v.object({ waUrl: v.string() }),
  handler: async (ctx, args): Promise<{ waUrl: string }> => {
    const ctId = await validateCTAccessAction(ctx, args.token);

    const installment: InstallmentForCheckout | null = await ctx.runQuery(
      internal.infinityPayInternal.getInstallmentForCt,
      { ctId, installmentId: args.installmentId },
    );
    if (!installment) {
      throw new Error("Parcela não encontrada.");
    }

    const client: ClientForCheckout | null = await ctx.runQuery(
      internal.infinityPayInternal.getClientForCt,
      {
        ctId,
        clientId: installment.clientId,
      },
    );
    if (!client?.phone?.trim()) {
      throw new Error("Cadastre o telefone do cliente para cobrar no WhatsApp.");
    }

    const vehicle = await ctx.runQuery(internal.installmentReminders.getVehicleForCt, {
      ctId,
      vehicleId: installment.vehicleId,
    });

    const checkout: EnsureCheckoutResult = await ctx.runAction(
      internal.installmentCheckoutInternal.ensureCheckoutForInstallment,
      { ctId, installmentId: args.installmentId },
    );

    const message = buildInstallmentChargeMessage({
      clientName: client.name,
      installmentLabel: formatInstallmentLabel(installment.installmentNumber),
      amountBrl: installment.expectedAmount,
      dueDateFormatted: formatDueDatePtBr(installment.dueDate),
      checkoutUrl: checkout.checkoutUrl,
      vehicleName: vehicle?.name,
    });

    return { waUrl: buildWaMeUrl(client.phone, message) };
  },
});

export const getVehicleForCt = internalQuery({
  args: { ctId: v.id("cts"), vehicleId: v.id("vehicles") },
  returns: v.union(v.object({ name: v.string() }), v.null()),
  handler: async (ctx, args) => {
    const vehicle = await ctx.db.get(args.vehicleId);
    if (!vehicle || vehicle.agencyId !== args.ctId) return null;
    return { name: vehicle.name };
  },
});

export const sendDueInstallmentReminders = internalAction({
  args: {},
  returns: v.object({ processed: v.number() }),
  handler: async (ctx) => {
    const today = todayIsoBrazil();
    const dueItems = await ctx.runQuery(internal.installmentReminders.listDueForReminders, {
      today,
    });

    let processed = 0;

    for (const item of dueItems) {
      try {
        const checkout = await ctx.runAction(
          internal.installmentCheckoutInternal.ensureCheckoutForInstallment,
          { ctId: item.ctId, installmentId: item.installmentId },
        );

        const messageInput = {
          clientName: item.clientName,
          installmentLabel: formatInstallmentLabel(item.installmentNumber),
          amountBrl: item.expectedAmount,
          dueDateFormatted: formatDueDatePtBr(item.dueDate),
          checkoutUrl: checkout.checkoutUrl,
          vehicleName: item.vehicleName,
        };

        if (item.clientEmail?.trim()) {
          const html = buildInstallmentChargeEmailHtml(messageInput);
          const text = buildInstallmentChargeMessage(messageInput);
          await ctx.runAction(internal.emails.sendEmail, {
            to: item.clientEmail.trim(),
            subject: `${formatInstallmentLabel(item.installmentNumber)} vence hoje — ${PLATFORM_NAME}`,
            html,
            text,
            identifier: "installment_due_reminder",
            tags: [{ name: "type", value: "installment_due" }],
          });
        }

        await ctx.runMutation(internal.installmentReminders.notifyAgencyAdmins, {
          ctId: item.ctId,
          title: "Parcela vence hoje",
          message: `${formatInstallmentLabel(item.installmentNumber)} de ${item.clientName} (${formatDueDatePtBr(item.dueDate)}). Use Cobrar no WhatsApp se o cliente não pagar por e-mail.`,
          link: `/veiculo/${item.vehicleId}`,
        });

        await ctx.runMutation(internal.installmentReminders.markDueReminderSent, {
          installmentId: item.installmentId,
          dueDate: item.dueDate,
        });

        processed += 1;
      } catch (error) {
        console.error("Falha ao enviar lembrete de parcela:", {
          installmentId: item.installmentId,
          error: error instanceof Error ? error.message : String(error),
        });
      }
    }

    return { processed };
  },
});
