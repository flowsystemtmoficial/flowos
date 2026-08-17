import { v } from "convex/values";
import { paginationOptsValidator } from "convex/server";
import { mutation, query, internalMutation, action } from "./_generated/server";
import type { MutationCtx } from "./_generated/server";
import type { Id } from "./_generated/dataModel";
import { internal } from "./_generated/api";
import { getUserId } from "./utils";
import {
  incrementUnreadNotificationCount,
  resetUnreadNotificationCount,
} from "./lib/notificationCounts";
import { getCalendarDateISO, normalizeCalendarDateIso } from "./lib/calendarDate";
import {
  formatReferenceMonthLabel,
  getBillingRemindersEnabled,
  getLateActiveStudentsForCt,
  getPendingActiveStudentsForCt,
  userHasRegisteredPushToken,
} from "./lib/billingReminders";
import {
  ensureMonthlyPaymentsForCt,
  ensurePartnershipMonthlyPaymentsForCt,
} from "./lib/ensureMonthlyPayments";
import { getCurrentReferenceMonth } from "./lib/referenceMonth";

const DEFAULT_NEW_STUDENT_SIGNUP_ENABLED = true;
const DEFAULT_NEW_STORE_ORDERS_ENABLED = true;

type NotificationType = "info" | "alert" | "urgent";

async function notifyCtAdmins(
  ctx: MutationCtx,
  ctId: Id<"cts">,
  args: {
    title: string;
    message: string;
    link: string;
    type: NotificationType;
  },
): Promise<void> {
  const ctUsers = await ctx.db
    .query("users")
    .withIndex("by_ct", (q) => q.eq("ctId", ctId))
    .collect();

  const admins = ctUsers.filter((u) => u.role === "admin");
  if (admins.length === 0) return;

  const createdAt = Date.now();

  for (const admin of admins) {
    await ctx.db.insert("notifications", {
      userId: admin._id,
      title: args.title,
      message: args.message,
      type: args.type,
      status: "unread",
      link: args.link,
      createdAt,
    });
    await incrementUnreadNotificationCount(ctx, admin._id);
  }

  await ctx.scheduler.runAfter(0, internal.pushNotifications.sendPushToUsers, {
    userIds: admins.map((admin) => admin._id),
    title: args.title,
    message: args.message,
    link: args.link,
  });
}

async function notifyUserWithPush(
  ctx: MutationCtx,
  userId: Id<"users">,
  args: {
    title: string;
    message: string;
    link?: string;
    type: NotificationType;
  },
): Promise<void> {
  const createdAt = Date.now();

  await ctx.db.insert("notifications", {
    userId,
    title: args.title,
    message: args.message,
    type: args.type,
    status: "unread",
    link: args.link,
    createdAt,
  });
  await incrementUnreadNotificationCount(ctx, userId);

  await ctx.scheduler.runAfter(0, internal.pushNotifications.sendPushToUsers, {
    userIds: [userId],
    title: args.title,
    message: args.message,
    link: args.link,
  });
}

export const get = query({
  args: {
    token: v.string(),
    paginationOpts: paginationOptsValidator,
  },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);

    return await ctx.db
      .query("notifications")
      .withIndex("by_user", (q) => q.eq("userId", user._id))
      .order("desc")
      .paginate(args.paginationOpts);
  },
});

export const list = query({
  args: {
    token: v.string(),
  },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);

    return await ctx.db
      .query("notifications")
      .withIndex("by_user", (q) => q.eq("userId", user._id))
      .order("desc")
      .collect();
  },
});

export const getUnreadCount = query({
  args: { token: v.string() },
  returns: v.number(),
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);

    if (user.unreadNotificationCount !== undefined) {
      return user.unreadNotificationCount;
    }

    const unread = await ctx.db
      .query("notifications")
      .withIndex("by_user_status", (q) => q.eq("userId", user._id).eq("status", "unread"))
      .collect();

    return unread.length;
  },
});

export const create = internalMutation({
  args: {
    userId: v.id("users"),
    title: v.string(),
    message: v.string(),
    type: v.union(v.literal("info"), v.literal("alert"), v.literal("urgent")),
    link: v.optional(v.string()),
  },
  handler: async (ctx, args) => {
    const id = await ctx.db.insert("notifications", {
      ...args,
      status: "unread",
      createdAt: Date.now(),
    });
    await incrementUnreadNotificationCount(ctx, args.userId);
    return id;
  },
});

export const markAsRead = mutation({
  args: {
    token: v.string(),
    id: v.id("notifications"),
  },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    const notification = await ctx.db.get(args.id);

    if (!notification || notification.userId !== user._id) {
      throw new Error("Notificação não encontrada ou não autorizada");
    }

    await ctx.db.patch(args.id, { status: "read" });
    if (notification.status === "unread") {
      await incrementUnreadNotificationCount(ctx, user._id, -1);
    }
  },
});

export const markAllAsRead = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);

    const unread = await ctx.db
      .query("notifications")
      .withIndex("by_user_status", (q) => q.eq("userId", user._id).eq("status", "unread"))
      .collect();

    for (const notification of unread) {
      await ctx.db.patch(notification._id, { status: "read" });
    }

    await resetUnreadNotificationCount(ctx, user._id);
  },
});

export const clearAll = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);

    const notifications = await ctx.db
      .query("notifications")
      .withIndex("by_user", (q) => q.eq("userId", user._id))
      .collect();

    for (const notification of notifications) {
      await ctx.db.delete(notification._id);
    }
  },
});

/**
 * Notifica todos os admins do CT sobre um novo aluno cadastrado.
 * Disparada em fluxos de auto-cadastro (convite/subdomínio).
 */
const approvalTypeValidator = v.union(v.literal("cash"), v.literal("pending"));

export const notifyAdminsOfNewStudent = internalMutation({
  args: {
    ctId: v.id("cts"),
    studentId: v.id("members"),
    studentName: v.string(),
    source: v.union(v.literal("invite"), v.literal("domain")),
    approvalType: v.optional(approvalTypeValidator),
  },
  handler: async (ctx, args) => {
    const onboarding = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .unique();

    const newStudentSignupEnabled =
      onboarding?.notificationPrefs?.newStudentSignup ?? DEFAULT_NEW_STUDENT_SIGNUP_ENABLED;

    if (!newStudentSignupEnabled) {
      return;
    }

    const ctUsers = await ctx.db
      .query("users")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .collect();

    const admins = ctUsers.filter((u) => u.role === "admin");
    if (admins.length === 0) return;

    const sourceLabel = args.source === "invite" ? "via link de convite" : "pelo site da academia";

    const message =
      args.approvalType === "cash"
        ? `${args.studentName} se matriculou ${sourceLabel} e aguarda confirmação do pagamento em dinheiro.`
        : args.approvalType === "pending"
          ? `${args.studentName} se matriculou ${sourceLabel} com pagamento pendente.`
          : args.source === "invite"
            ? `${args.studentName} concluiu a matrícula via link de convite.`
            : `${args.studentName} se matriculou pelo site da academia.`;

    const title = args.approvalType ? "Novo aluno — pagamento pendente" : "Novo aluno cadastrado";
    const notificationType = args.approvalType ? ("alert" as const) : ("info" as const);
    const link = args.approvalType
      ? `/membros/${args.studentId}?acao=aprovar-pagamento`
      : `/membros/${args.studentId}`;
    const action = args.approvalType
      ? {
          type: "approve_payment" as const,
          studentId: args.studentId,
          approvalType: args.approvalType,
        }
      : undefined;
    const createdAt = Date.now();

    for (const admin of admins) {
      await ctx.db.insert("notifications", {
        userId: admin._id,
        title,
        message,
        type: notificationType,
        status: "unread",
        link,
        action,
        createdAt,
      });
    }

    await ctx.scheduler.runAfter(0, internal.pushNotifications.sendPushToUsers, {
      userIds: admins.map((admin) => admin._id),
      title,
      message,
      link,
      ...(args.approvalType
        ? {
            actionId: "approve_payment" as const,
            studentId: args.studentId,
            approvalType: args.approvalType,
          }
        : {}),
    });
  },
});

/** Notifica admins quando um novo pedido é criado na loja. */
export const notifyAdminsOfNewStoreOrder = internalMutation({
  args: {
    ctId: v.id("cts"),
    orderId: v.id("storeOrders"),
    buyerName: v.string(),
    totalAmountCents: v.number(),
    cashPending: v.boolean(),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const onboarding = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .unique();

    const newStoreOrdersEnabled =
      onboarding?.notificationPrefs?.newStoreOrders ?? DEFAULT_NEW_STORE_ORDERS_ENABLED;

    if (!newStoreOrdersEnabled) {
      return null;
    }

    const formattedAmount = (args.totalAmountCents / 100).toLocaleString("pt-BR", {
      style: "currency",
      currency: "BRL",
    });

    const message = args.cashPending
      ? `${args.buyerName} fez um pedido de ${formattedAmount} aguardando confirmação de pagamento em dinheiro.`
      : `${args.buyerName} fez um pedido de ${formattedAmount} na loja.`;

    const title = args.cashPending ? "Novo pedido — pagamento em dinheiro" : "Novo pedido na loja";
    const notificationType = args.cashPending ? ("alert" as const) : ("info" as const);
    const link = `/loja/pedidos/${args.orderId}`;

    await notifyCtAdmins(ctx, args.ctId, {
      title,
      message,
      link,
      type: notificationType,
    });

    return null;
  },
});

/** Notifica o instrutor da turma quando um aluno é matriculado nela. */
export const notifyInstructorOfClassEnrollment = internalMutation({
  args: {
    ctId: v.id("cts"),
    categoryId: v.id("categories"),
    studentId: v.id("members"),
    source: v.union(v.literal("invite"), v.literal("domain"), v.literal("self_enroll")),
    approvalType: v.optional(approvalTypeValidator),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    const onboarding = await ctx.db
      .query("ctOnboarding")
      .withIndex("by_ct", (q) => q.eq("ctId", args.ctId))
      .unique();

    const newStudentSignupEnabled =
      onboarding?.notificationPrefs?.newStudentSignup ?? DEFAULT_NEW_STUDENT_SIGNUP_ENABLED;

    if (!newStudentSignupEnabled) {
      return null;
    }

    const category = await ctx.db.get(args.categoryId);
    if (!category || category.ctId !== args.ctId) {
      return null;
    }

    const instructorRef = category.instructorMemberId ?? category.instructorId;
    if (!instructorRef) {
      return null;
    }

    const instructor = await ctx.db.get(instructorRef);
    if (!instructor?.userId) {
      return null;
    }

    const student = await ctx.db.get(args.studentId);
    if (!student) {
      return null;
    }

    const className = category.name;
    const studentName = student.name;

    const sourceSuffix =
      args.source === "invite"
        ? " via link de convite"
        : args.source === "domain"
          ? " pelo site da academia"
          : "";

    const message =
      args.approvalType === "cash"
        ? `${studentName} se matriculou na turma ${className}${sourceSuffix} e aguarda confirmação do pagamento em dinheiro.`
        : args.approvalType === "pending"
          ? `${studentName} se matriculou na turma ${className}${sourceSuffix} com pagamento pendente.`
          : args.source === "invite"
            ? `${studentName} se matriculou na turma ${className} via link de convite.`
            : args.source === "domain"
              ? `${studentName} se matriculou na turma ${className} pelo site da academia.`
              : `${studentName} se matriculou na turma ${className}.`;

    const title = args.approvalType ? "Novo aluno — pagamento pendente" : "Novo aluno cadastrado";
    const notificationType = args.approvalType ? ("alert" as const) : ("info" as const);
    const link = "/minhas-turmas-instrutor";

    await notifyUserWithPush(ctx, instructor.userId, {
      title,
      message,
      link,
      type: notificationType,
    });

    return null;
  },
});

/** Notifica admins quando um aluno fica inadimplente (por competência). */
export const notifyAdminsOfLateStudent = internalMutation({
  args: {
    ctId: v.id("cts"),
    studentId: v.id("members"),
    studentName: v.string(),
    referenceMonth: v.string(),
  },
  handler: async (ctx, args) => {
    const monthLabel = formatReferenceMonthLabel(args.referenceMonth);

    await notifyCtAdmins(ctx, args.ctId, {
      title: "Aluno inadimplente",
      message: `${args.studentName} está com mensalidade de ${monthLabel} em atraso.`,
      link: `/membros/${args.studentId}`,
      type: "alert",
    });
  },
});

/** Resumo diário de inadimplentes para admins do CT. */
export const notifyAdminsOfBillingSummary = internalMutation({
  args: {
    ctId: v.id("cts"),
    lateCount: v.number(),
    totalLateAmount: v.number(),
  },
  handler: async (ctx, args) => {
    const alunoLabel = args.lateCount === 1 ? "aluno" : "alunos";
    const formattedAmount = args.totalLateAmount.toLocaleString("pt-BR", {
      style: "currency",
      currency: "BRL",
    });

    await notifyCtAdmins(ctx, args.ctId, {
      title: "Alunos inadimplentes",
      message: `Você tem ${args.lateCount} ${alunoLabel} com mensalidade atrasada (${formattedAmount} em aberto).`,
      link: "/financeiro/inadimplentes",
      type: "alert",
    });
  },
});

function sanitizePhoneForVzaps(phone: string): string | null {
  let digits = phone.replace(/\D/g, "");
  if (!digits) return null;

  // Se já tiver DDI 55
  if (digits.startsWith("55") && digits.length === 13) {
    const ddd = parseInt(digits.slice(2, 4));
    // DDDs de SP (11-19), RJ (21, 22, 24), ES (27, 28) mantêm o 9. Outros removem.
    const keepNine = (ddd >= 11 && ddd <= 19) || ddd === 21 || ddd === 22 || ddd === 24 || ddd === 27 || ddd === 28;
    if (!keepNine) {
      // Remove o 9 (posição index 4)
      digits = digits.slice(0, 4) + digits.slice(5);
    }
  } else if (!digits.startsWith("55")) {
    if (digits.length === 11) {
      const ddd = parseInt(digits.slice(0, 2));
      const keepNine = (ddd >= 11 && ddd <= 19) || ddd === 21 || ddd === 22 || ddd === 24 || ddd === 27 || ddd === 28;
      if (!keepNine) {
        // Remove o 9 (posição index 2)
        digits = digits.slice(0, 2) + digits.slice(3);
      }
      digits = "55" + digits;
    } else if (digits.length === 10) {
      digits = "55" + digits;
    }
  }

  return digits;
}

/**
 * Cron diário: lembretes de inadimplência (push + in-app + WhatsApp VZaps).
 * Respeita notificationPrefs.billingReminders por CT.
 */
export const sendBillingReminders = internalMutation({
  args: {},
  returns: v.object({
    ctsProcessed: v.number(),
    individualSent: v.number(),
    pendingSent: v.number(),
    summariesSent: v.number(),
  }),
  handler: async (ctx) => {
    const todayIso = getCalendarDateISO();
    const referenceMonth = getCurrentReferenceMonth();
    const now = Date.now();

    const cts = await ctx.db
      .query("cts")
      .withIndex("by_status", (q) => q.eq("status", "active"))
      .collect();

    let ctsProcessed = 0;
    let individualSent = 0;
    let pendingSent = 0;
    let summariesSent = 0;
    let vzapsDelayMs = 0;

    for (const ct of cts) {
      await ensurePartnershipMonthlyPaymentsForCt(ctx, ct._id, referenceMonth);

      const onboarding = await ctx.db
        .query("ctOnboarding")
        .withIndex("by_ct", (q) => q.eq("ctId", ct._id))
        .unique();

      if (!getBillingRemindersEnabled(onboarding)) {
        continue;
      }

      ctsProcessed++;
      await ensureMonthlyPaymentsForCt(ctx, ct._id, referenceMonth);

      const pendingStudents = await getPendingActiveStudentsForCt(ctx, ct._id, referenceMonth);

      for (const { student, pendingPayment } of pendingStudents) {
        // Envia apenas se hoje for o dia do vencimento da fatura
        if (normalizeCalendarDateIso(pendingPayment.dueDate) !== todayIso) {
          continue;
        }

        const existingPendingLog = await ctx.db
          .query("billingReminderLogs")
          .withIndex("by_student_month_kind_date", (q) =>
            q
              .eq("studentId", student._id)
              .eq("referenceMonth", pendingPayment.referenceMonth)
              .eq("kind", "student_pending")
              .eq("sentDate", todayIso),
          )
          .first();

        if (existingPendingLog) continue;

        let sentPush = false;
        let shouldSendWhatsapp = false;
        let whatsappMessage = "";
        let whatsappPhone = "";

        // 1. Enviar Push Notification se usuário ativo
        if (student.userId) {
          const hasPushToken = await userHasRegisteredPushToken(ctx, student.userId);
          if (hasPushToken) {
            const monthLabel = formatReferenceMonthLabel(pendingPayment.referenceMonth);

            await notifyUserWithPush(ctx, student.userId, {
              title: "Mensalidade pendente",
              message: `Sua mensalidade de ${monthLabel} está pendente. Acesse o app para pagar.`,
              link: "/mensalidades",
              type: "alert",
            });
            sentPush = true;
          }
        }

        // 2. Enviar WhatsApp via VZaps se ativado no CT
        if (ct.vzapsEnabled && student.phone) {
          const formattedPhone = sanitizePhoneForVzaps(student.phone);
          if (formattedPhone) {
            const monthLabel = formatReferenceMonthLabel(pendingPayment.referenceMonth);
            const defaultMsg = `Olá, ${student.name}! Sua mensalidade de ${monthLabel} está pendente no ${ct.name}. Acesse o aplicativo do FightFlow para efetuar o pagamento.`;
            const template = ct.vzapsPendingMessageTemplate?.trim();
            const message = template
              ? template
                  .replace(/\{nome\}/gi, student.name)
                  .replace(/\{mes\}/gi, monthLabel)
                  .replace(/\{ct\}/gi, ct.name)
              : defaultMsg;

            shouldSendWhatsapp = true;
            whatsappMessage = message;
            whatsappPhone = formattedPhone;
          }
        }

        // Registra o log apenas se algum envio ocorreu
        if (sentPush || shouldSendWhatsapp) {
          const logId = await ctx.db.insert("billingReminderLogs", {
            ctId: ct._id,
            kind: "student_pending",
            studentId: student._id,
            memberId: student._id,
            referenceMonth: pendingPayment.referenceMonth,
            sentDate: todayIso,
            createdAt: now,
            studentName: student.name,
            phone: student.phone ?? undefined,
            whatsappSent: false, // Só marcado como true após o envio bem-sucedido na action
          });

          if (shouldSendWhatsapp) {
            await ctx.scheduler.runAfter(vzapsDelayMs, internal.vzapsActions.deliverWhatsapp, {
              ctId: ct._id,
              phone: whatsappPhone,
              message: whatsappMessage,
              paymentId: pendingPayment._id,
              logId: logId,
            });
            vzapsDelayMs += 20000; // Increased delay to 20 seconds
          }

          pendingSent++;
        }
      }

      const lateStudents = await getLateActiveStudentsForCt(ctx, ct._id);

      for (const { student, latePayment } of lateStudents) {
        const existingLog = await ctx.db
          .query("billingReminderLogs")
          .withIndex("by_student_month_kind_date", (q) =>
            q
              .eq("studentId", student._id)
              .eq("referenceMonth", latePayment.referenceMonth)
              .eq("kind", "student_late")
              .eq("sentDate", todayIso),
          )
          .first();

        if (existingLog) continue;

        await notifyCtAdmins(ctx, ct._id, {
          title: "Aluno inadimplente",
          message: `${student.name} está com mensalidade de ${formatReferenceMonthLabel(latePayment.referenceMonth)} em atraso.`,
          link: `/membros/${student._id}`,
          type: "alert",
        });

        let sentPush = false;
        let shouldSendWhatsapp = false;
        let whatsappMessage = "";
        let whatsappPhone = "";

        // 1. Enviar Push Notification se usuário ativo
        if (student.userId) {
          await notifyUserWithPush(ctx, student.userId, {
            title: "Mensalidade em atraso",
            message: `Sua mensalidade de ${formatReferenceMonthLabel(latePayment.referenceMonth)} está em atraso.`,
            link: "/mensalidades",
            type: "alert",
          });
          sentPush = true;
        }

        // 2. Enviar WhatsApp via VZaps se ativado no CT
        if (ct.vzapsEnabled && student.phone) {
          const formattedPhone = sanitizePhoneForVzaps(student.phone);
          if (formattedPhone) {
            const monthLabel = formatReferenceMonthLabel(latePayment.referenceMonth);
            const defaultMsg = `Atenção, ${student.name}! Sua mensalidade de ${monthLabel} está em atraso no ${ct.name}. Por favor, acerte sua pendência pelo aplicativo ou procure a recepção.`;
            const template = ct.vzapsLateMessageTemplate?.trim();
            const message = template
              ? template
                  .replace(/\{nome\}/gi, student.name)
                  .replace(/\{mes\}/gi, monthLabel)
                  .replace(/\{ct\}/gi, ct.name)
              : defaultMsg;

            shouldSendWhatsapp = true;
            whatsappMessage = message;
            whatsappPhone = formattedPhone;
          }
        }

        const logId = await ctx.db.insert("billingReminderLogs", {
          ctId: ct._id,
          kind: "student_late",
          studentId: student._id,
          memberId: student._id,
          referenceMonth: latePayment.referenceMonth,
          sentDate: todayIso,
          createdAt: now,
          studentName: student.name,
          phone: student.phone ?? undefined,
          whatsappSent: false, // Só marcado como true após o envio bem-sucedido na action
        });

        if (shouldSendWhatsapp) {
          await ctx.scheduler.runAfter(vzapsDelayMs, internal.vzapsActions.deliverWhatsapp, {
            ctId: ct._id,
            phone: whatsappPhone,
            message: whatsappMessage,
            paymentId: latePayment._id,
            logId: logId,
          });
          vzapsDelayMs += 20000; // Increased delay to 20 seconds
        }

        individualSent++;
      }

      if (lateStudents.length === 0) continue;

      const existingSummary = await ctx.db
        .query("billingReminderLogs")
        .withIndex("by_ct_summary_date", (q) =>
          q.eq("ctId", ct._id).eq("kind", "daily_summary").eq("sentDate", todayIso),
        )
        .first();

      if (existingSummary) continue;

      const totalLateAmount = lateStudents.reduce(
        (acc, entry) => acc + entry.latePayment.expectedAmount,
        0,
      );

      const alunoLabel = lateStudents.length === 1 ? "aluno" : "alunos";
      const formattedAmount = totalLateAmount.toLocaleString("pt-BR", {
        style: "currency",
        currency: "BRL",
      });

      await notifyCtAdmins(ctx, ct._id, {
        title: "Alunos inadimplentes",
        message: `Você tem ${lateStudents.length} ${alunoLabel} com mensalidade atrasada (${formattedAmount} em aberto).`,
        link: "/financeiro/inadimplentes",
        type: "alert",
      });

      await ctx.db.insert("billingReminderLogs", {
        ctId: ct._id,
        kind: "daily_summary",
        sentDate: todayIso,
        createdAt: now,
      });

      summariesSent++;
    }

    return { ctsProcessed, individualSent, pendingSent, summariesSent };
  },
});

export const notifyInstructorOfClassAssignment = internalMutation({
  args: {
    instructorUserId: v.id("users"),
    className: v.string(),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    await notifyUserWithPush(ctx, args.instructorUserId, {
      title: "Nova turma atribuída",
      message: `Você foi designado para a turma ${args.className}.`,
      link: "/minhas-turmas-instrutor",
      type: "info",
    });
    return null;
  },
});

export const notifyStudentOfEnrollment = internalMutation({
  args: {
    studentUserId: v.id("users"),
    ctName: v.string(),
  },
  returns: v.null(),
  handler: async (ctx, args) => {
    await notifyUserWithPush(ctx, args.studentUserId, {
      title: "Matrícula confirmada",
      message: `Bem-vindo à ${args.ctName}! Acompanhe turmas e mensalidades no app.`,
      link: "/minhas-turmas",
      type: "info",
    });
    return null;
  },
});

export const markWhatsappAsSent = internalMutation({
  args: {
    logId: v.id("billingReminderLogs"),
  },
  handler: async (ctx, args) => {
    await ctx.db.patch(args.logId, {
      whatsappSent: true,
    });
  },
});

/**
 * Retorna os logs de lembrete de cobrança do CT do usuário autenticado.
 * Usado na tela de Automação WhatsApp para exibir histórico de envios.
 */
export const listBillingReminderLogs = query({
  args: {
    token: v.string(),
    limit: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    if (!user.ctId) return [];

    const limit = args.limit ?? 100;

    const logs = await ctx.db
      .query("billingReminderLogs")
      .withIndex("by_ct_created", (q) => q.eq("ctId", user.ctId!))
      .order("desc")
      .take(limit);

    return logs.map((log) => ({
      _id: log._id,
      kind: log.kind,
      studentName: log.studentName,
      phone: log.phone,
      referenceMonth: log.referenceMonth,
      sentDate: log.sentDate,
      createdAt: log.createdAt,
      whatsappSent: log.whatsappSent ?? false,
      // Link wa.me para abertura direta do WhatsApp com o número do aluno
      whatsappLink: log.phone
        ? `https://wa.me/${log.phone.replace(/\D/g, "")}`
        : undefined,
    }));
  },
});

export const sendTestNotification = mutation({
  args: {
    token: v.string(),
    type: v.union(v.literal("info"), v.literal("alert"), v.literal("urgent")),
    title: v.string(),
    message: v.string(),
  },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    return await ctx.db.insert("notifications", {
      userId: user._id,
      title: args.title,
      message: args.message,
      type: args.type,
      status: "unread",
      createdAt: Date.now(),
    });
  },
});

/**
 * Prévia das cobranças manuais pendentes e em atraso para o CT do usuário.
 * Retorna contagens de alunos elegíveis e notificados hoje.
 */
export const getManualBillingRemindersPreview = query({
  args: { token: v.string() },
  returns: v.object({
    lateCount: v.number(),
    pendingCount: v.number(),
    alreadySentTodayCount: v.number(),
    vzapsEnabled: v.boolean(),
  }),
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    if (!user.ctId) {
      return { lateCount: 0, pendingCount: 0, alreadySentTodayCount: 0, vzapsEnabled: false };
    }
    const ct = await ctx.db.get(user.ctId);
    if (!ct) {
      return { lateCount: 0, pendingCount: 0, alreadySentTodayCount: 0, vzapsEnabled: false };
    }
    const todayIso = getCalendarDateISO();
    const referenceMonth = getCurrentReferenceMonth();

    const pendingStudents = await getPendingActiveStudentsForCt(ctx, ct._id, referenceMonth);
    const pendingDueToday = pendingStudents.filter(
      (p) => normalizeCalendarDateIso(p.pendingPayment.dueDate) === todayIso,
    );
    const lateStudents = await getLateActiveStudentsForCt(ctx, ct._id);

    let alreadySentTodayCount = 0;
    for (const { student, pendingPayment } of pendingDueToday) {
      const existing = await ctx.db
        .query("billingReminderLogs")
        .withIndex("by_student_month_kind_date", (q) =>
          q
            .eq("studentId", student._id)
            .eq("referenceMonth", pendingPayment.referenceMonth)
            .eq("kind", "student_pending")
            .eq("sentDate", todayIso),
        )
        .filter((q) => q.eq(q.field("whatsappSent"), true))
        .first();
      if (existing) alreadySentTodayCount++;
    }
    for (const { student, latePayment } of lateStudents) {
      const existing = await ctx.db
        .query("billingReminderLogs")
        .withIndex("by_student_month_kind_date", (q) =>
          q
            .eq("studentId", student._id)
            .eq("referenceMonth", latePayment.referenceMonth)
            .eq("kind", "student_late")
            .eq("sentDate", todayIso),
        )
        .filter((q) => q.eq(q.field("whatsappSent"), true))
        .first();
      if (existing) alreadySentTodayCount++;
    }

    return {
      lateCount: lateStudents.length,
      pendingCount: pendingDueToday.length,
      alreadySentTodayCount,
      vzapsEnabled: ct.vzapsEnabled ?? false,
    };
  },
});

/**
 * Dispara manualmente lembretes de cobrança (push + WhatsApp VZaps)
 * para alunos pendentes (vencimento hoje) e atrasados do CT do usuário.
 */
export const triggerManualBillingReminders = mutation({
  args: {
    token: v.string(),
    forceResend: v.optional(v.boolean()),
  },
  returns: v.object({
    success: v.boolean(),
    processedCount: v.number(),
    lateSent: v.number(),
    pendingSent: v.number(),
    skippedAlreadySent: v.number(),
  }),
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    if (!user.ctId) {
      throw new Error("Usuário não está vinculado a um CT.");
    }

    const ct = await ctx.db.get(user.ctId);
    if (!ct) {
      throw new Error("CT não encontrado.");
    }

    const todayIso = getCalendarDateISO();
    const referenceMonth = getCurrentReferenceMonth();
    const now = Date.now();

    await ensurePartnershipMonthlyPaymentsForCt(ctx, ct._id, referenceMonth);
    await ensureMonthlyPaymentsForCt(ctx, ct._id, referenceMonth);

    let lateSent = 0;
    let pendingSent = 0;
    let skippedAlreadySent = 0;
    let vzapsDelayMs = 0;

    // 1. Processar alunos pendentes (vencendo hoje)
    const pendingStudents = await getPendingActiveStudentsForCt(ctx, ct._id, referenceMonth);
    for (const { student, pendingPayment } of pendingStudents) {
      if (normalizeCalendarDateIso(pendingPayment.dueDate) !== todayIso) {
        continue;
      }

      const existingPendingLog = await ctx.db
        .query("billingReminderLogs")
        .withIndex("by_student_month_kind_date", (q) =>
          q
            .eq("studentId", student._id)
            .eq("referenceMonth", pendingPayment.referenceMonth)
            .eq("kind", "student_pending")
            .eq("sentDate", todayIso),
        )
        .filter((q) => q.eq(q.field("whatsappSent"), true))
        .first();

      if (existingPendingLog && !args.forceResend) {
        skippedAlreadySent++;
        continue;
      }

      let sentPush = false;
      let shouldSendWhatsapp = false;
      let whatsappMessage = "";
      let whatsappPhone = "";

      if (student.userId) {
        const hasPushToken = await userHasRegisteredPushToken(ctx, student.userId);
        if (hasPushToken) {
          const monthLabel = formatReferenceMonthLabel(pendingPayment.referenceMonth);
          await notifyUserWithPush(ctx, student.userId, {
            title: "Mensalidade pendente",
            message: `Sua mensalidade de ${monthLabel} está pendente. Acesse o app para pagar.`,
            link: "/mensalidades",
            type: "alert",
          });
          sentPush = true;
        }
      }

      if (ct.vzapsEnabled && student.phone) {
        const formattedPhone = sanitizePhoneForVzaps(student.phone);
        if (formattedPhone) {
          const monthLabel = formatReferenceMonthLabel(pendingPayment.referenceMonth);
          const defaultMsg = `Olá, ${student.name}! Sua mensalidade de ${monthLabel} está pendente no ${ct.name}. Acesse o aplicativo do FightFlow para efetuar o pagamento.`;
          const template = ct.vzapsPendingMessageTemplate?.trim();
          const message = template
            ? template
                .replace(/\{nome\}/gi, student.name)
                .replace(/\{mes\}/gi, monthLabel)
                .replace(/\{ct\}/gi, ct.name)
            : defaultMsg;

          shouldSendWhatsapp = true;
          whatsappMessage = message;
          whatsappPhone = formattedPhone;
        }
      }

      if (sentPush || shouldSendWhatsapp) {
        const logId = await ctx.db.insert("billingReminderLogs", {
          ctId: ct._id,
          kind: "student_pending",
          studentId: student._id,
          memberId: student._id,
          referenceMonth: pendingPayment.referenceMonth,
          sentDate: todayIso,
          createdAt: now,
          studentName: student.name,
          phone: student.phone ?? undefined,
          whatsappSent: false,
        });

        if (shouldSendWhatsapp) {
          await ctx.scheduler.runAfter(vzapsDelayMs, internal.vzapsActions.deliverWhatsapp, {
            ctId: ct._id,
            phone: whatsappPhone,
            message: whatsappMessage,
            paymentId: pendingPayment._id,
            logId: logId,
          });
          vzapsDelayMs += 60000; // Increased delay to 60 seconds (1 minute)
        }

        pendingSent++;
      }
    }

    // 2. Processar alunos em atraso
    const lateStudents = await getLateActiveStudentsForCt(ctx, ct._id);
    for (const { student, latePayment } of lateStudents) {
      const existingLog = await ctx.db
        .query("billingReminderLogs")
        .withIndex("by_student_month_kind_date", (q) =>
          q
            .eq("studentId", student._id)
            .eq("referenceMonth", latePayment.referenceMonth)
            .eq("kind", "student_late")
            .eq("sentDate", todayIso),
        )
        .filter((q) => q.eq(q.field("whatsappSent"), true))
        .first();

      if (existingLog && !args.forceResend) {
        skippedAlreadySent++;
        continue;
      }

      let sentPush = false;
      let shouldSendWhatsapp = false;
      let whatsappMessage = "";
      let whatsappPhone = "";

      if (student.userId) {
        await notifyUserWithPush(ctx, student.userId, {
          title: "Mensalidade em atraso",
          message: `Sua mensalidade de ${formatReferenceMonthLabel(latePayment.referenceMonth)} está em atraso.`,
          link: "/mensalidades",
          type: "alert",
        });
        sentPush = true;
      }

      if (ct.vzapsEnabled && student.phone) {
        const formattedPhone = sanitizePhoneForVzaps(student.phone);
        if (formattedPhone) {
          const monthLabel = formatReferenceMonthLabel(latePayment.referenceMonth);
          const defaultMsg = `Atenção, ${student.name}! Sua mensalidade de ${monthLabel} está em atraso no ${ct.name}. Por favor, acerte sua pendência pelo aplicativo ou procure a recepção.`;
          const template = ct.vzapsLateMessageTemplate?.trim();
          const message = template
            ? template
                .replace(/\{nome\}/gi, student.name)
                .replace(/\{mes\}/gi, monthLabel)
                .replace(/\{ct\}/gi, ct.name)
            : defaultMsg;

          shouldSendWhatsapp = true;
          whatsappMessage = message;
          whatsappPhone = formattedPhone;
        }
      }

      const logId = await ctx.db.insert("billingReminderLogs", {
        ctId: ct._id,
        kind: "student_late",
        studentId: student._id,
        memberId: student._id,
        referenceMonth: latePayment.referenceMonth,
        sentDate: todayIso,
        createdAt: now,
        studentName: student.name,
        phone: student.phone ?? undefined,
        whatsappSent: false,
      });

      if (shouldSendWhatsapp) {
        await ctx.scheduler.runAfter(vzapsDelayMs, internal.vzapsActions.deliverWhatsapp, {
          ctId: ct._id,
          phone: whatsappPhone,
          message: whatsappMessage,
          paymentId: latePayment._id,
          logId: logId,
        });
        vzapsDelayMs += 60000; // Increased delay to 60 seconds (1 minute)
      }

      lateSent++;
    }

    return {
      success: true,
      processedCount: pendingSent + lateSent,
      lateSent,
      pendingSent,
      skippedAlreadySent,
    };
  },
});

/**
 * Retorna todos os alunos pendentes (vencendo hoje) e atrasados para controle manual.
 */
export const getManualBillingStudents = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    if (!user.ctId) return [];
    const ct = await ctx.db.get(user.ctId);
    if (!ct) return [];

    const todayIso = getCalendarDateISO();
    const referenceMonth = getCurrentReferenceMonth();

    const pendingStudents = await getPendingActiveStudentsForCt(ctx, ct._id, referenceMonth);
    const pendingDueToday = pendingStudents.filter(
      (p) => normalizeCalendarDateIso(p.pendingPayment.dueDate) === todayIso,
    );
    const lateStudents = await getLateActiveStudentsForCt(ctx, ct._id);

    const result = [];

    // Pendentes com vencimento hoje
    for (const { student, pendingPayment } of pendingDueToday) {
      const existing = await ctx.db
        .query("billingReminderLogs")
        .withIndex("by_student_month_kind_date", (q) =>
          q
            .eq("studentId", student._id)
            .eq("referenceMonth", pendingPayment.referenceMonth)
            .eq("kind", "student_pending")
            .eq("sentDate", todayIso),
        )
        .filter((q) => q.eq(q.field("whatsappSent"), true))
        .first();

      result.push({
        studentId: student._id,
        name: student.name,
        phone: student.phone ?? "",
        kind: "student_pending" as const,
        referenceMonth: pendingPayment.referenceMonth,
        paymentId: pendingPayment._id,
        sentToday: !!existing,
        dueDate: pendingPayment.dueDate,
      });
    }

    // Atrasados
    for (const { student, latePayment } of lateStudents) {
      const existing = await ctx.db
        .query("billingReminderLogs")
        .withIndex("by_student_month_kind_date", (q) =>
          q
            .eq("studentId", student._id)
            .eq("referenceMonth", latePayment.referenceMonth)
            .eq("kind", "student_late")
            .eq("sentDate", todayIso),
        )
        .filter((q) => q.eq(q.field("whatsappSent"), true))
        .first();

      result.push({
        studentId: student._id,
        name: student.name,
        phone: student.phone ?? "",
        kind: "student_late" as const,
        referenceMonth: latePayment.referenceMonth,
        paymentId: latePayment._id,
        sentToday: !!existing,
      });
    }

    // Ordenar por nome
    result.sort((a, b) => a.name.localeCompare(b.name));
    return result;
  },
});

/**
 * Marca manualmente o envio do lembrete de cobrança para um aluno.
 */
export const markStudentAsSentManually = mutation({
  args: {
    token: v.string(),
    studentId: v.id("members"),
    referenceMonth: v.string(),
    kind: v.union(v.literal("student_late"), v.literal("student_pending")),
  },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    if (!user.ctId) {
      throw new Error("Não autorizado.");
    }
    const student = await ctx.db.get(args.studentId);
    if (!student) {
      throw new Error("Aluno não encontrado.");
    }

    const todayIso = getCalendarDateISO();
    const now = Date.now();

    // Verifica se já existe log para hoje
    const existing = await ctx.db
      .query("billingReminderLogs")
      .withIndex("by_student_month_kind_date", (q) =>
        q
          .eq("studentId", args.studentId)
          .eq("referenceMonth", args.referenceMonth)
          .eq("kind", args.kind)
          .eq("sentDate", todayIso),
      )
      .first();

    if (!existing) {
      await ctx.db.insert("billingReminderLogs", {
        ctId: user.ctId,
        kind: args.kind,
        studentId: args.studentId,
        memberId: args.studentId,
        referenceMonth: args.referenceMonth,
        sentDate: todayIso,
        createdAt: now,
        studentName: student.name,
        phone: student.phone ?? undefined,
        whatsappSent: true,
      });
    } else {
      await ctx.db.patch(existing._id, {
        whatsappSent: true,
      });
    }
  },
});

export const sendTelegramNotification = action({
  args: { message: v.string() },
  handler: async (ctx, args) => {
    // Configurar no painel do Convex (Settings -> Environment Variables)
    // TELEGRAM_BOT_TOKEN e TELEGRAM_CHAT_ID
    const telegramToken = process.env.TELEGRAM_BOT_TOKEN;
    const telegramChatId = process.env.TELEGRAM_CHAT_ID;

    if (!telegramToken || !telegramChatId) {
      console.error("Missing TELEGRAM_BOT_TOKEN or TELEGRAM_CHAT_ID environment variable.");
      return { success: false, error: "Missing configuration" };
    }

    try {
      const response = await fetch(`https://api.telegram.org/bot${telegramToken}/sendMessage`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          chat_id: telegramChatId,
          text: args.message,
          parse_mode: "HTML",
        }),
      });

      if (!response.ok) {
        const errorText = await response.text();
        console.error("Failed to send telegram notification:", errorText);
        return { success: false, error: "Telegram API error" };
      }

      return { success: true };
    } catch (e: any) {
      console.error("Error sending telegram notification:", e);
      return { success: false, error: e.message };
    }
  },
});
