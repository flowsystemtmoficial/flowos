"use node";

import { v } from "convex/values";
import { internalAction } from "./_generated/server";
import { internal } from "./_generated/api";
import { cert, getApps, initializeApp } from "firebase-admin/app";
import { getMessaging } from "firebase-admin/messaging";
import type { Id } from "./_generated/dataModel";
import { loadFcmServiceAccount } from "./lib/fcmCredentials";

function getMessagingClient() {
  if (getApps().length === 0) {
    const serviceAccount = loadFcmServiceAccount();
    initializeApp({
      credential: cert(serviceAccount),
    });
  }

  return getMessaging();
}

const INVALID_TOKEN_CODES = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
]);

export const deliverPush = internalAction({
  args: {
    userIds: v.array(v.id("users")),
    title: v.string(),
    message: v.string(),
    link: v.optional(v.string()),
    actionId: v.optional(v.literal("approve_payment")),
    studentId: v.optional(v.id("members")),
    approvalType: v.optional(v.union(v.literal("cash"), v.literal("pending"))),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const deviceRows = await ctx.runQuery(internal.pushNotifications.getTokensForUsers, {
      userIds: args.userIds,
    });

    if (deviceRows.length === 0) {
      console.log("[Push] Nenhum token registrado para os usuários alvo.");
      return null;
    }

    let messaging;
    try {
      messaging = getMessagingClient();
    } catch (error) {
      console.error("[Push] Falha ao inicializar Firebase Admin:", error);
      return null;
    }

    const invalidTokenIds: Id<"pushDeviceTokens">[] = [];

    const dataPayload: Record<string, string> = {
      title: args.title,
      body: args.message,
      ...(args.link ? { link: args.link } : {}),
      ...(args.actionId ? { actionId: args.actionId } : {}),
      ...(args.studentId ? { studentId: args.studentId } : {}),
      ...(args.approvalType ? { approvalType: args.approvalType } : {}),
    };

    const hasCustomAction = args.actionId === "approve_payment";

    for (const device of deviceRows) {
      try {
        if (hasCustomAction && device.platform === "android") {
          await messaging.send({
            token: device.token,
            data: dataPayload,
            android: {
              priority: "high",
            },
          });
        } else {
          await messaging.send({
            token: device.token,
            notification: {
              title: args.title,
              body: args.message,
            },
            data: dataPayload,
            android: {
              priority: "high",
              notification: {
                channelId: "fightflow_default",
                sound: "default",
              },
            },
          });
        }
      } catch (error: unknown) {
        const code =
          typeof error === "object" &&
          error !== null &&
          "code" in error &&
          typeof (error as { code?: string }).code === "string"
            ? (error as { code: string }).code
            : undefined;

        console.error("[Push] Falha ao enviar para token:", device.token.slice(0, 12), code, error);

        if (code && INVALID_TOKEN_CODES.has(code)) {
          invalidTokenIds.push(device._id);
        }
      }
    }

    for (const tokenId of invalidTokenIds) {
      try {
        await ctx.runMutation(internal.pushNotifications.removeDeviceTokenById, {
          tokenId,
        });
      } catch (err) {
        console.error("[Push] Erro ao remover token inválido:", tokenId, err);
      }
    }

    return null;
  },
});
