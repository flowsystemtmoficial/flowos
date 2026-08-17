import type { Doc } from "../_generated/dataModel";
import type { PaymentDisplayStatus } from "./paymentDisplayStatus";

/** Escolhe o pacote de diárias “ativo” (pendente mais recente ou último pago). */
export function resolvePrimaryDailyPack(daily: Doc<"payments">[]) {
  const withPack = daily.filter((p) => p.packId);
  if (withPack.length > 0) {
    const groups = new Map<string, Doc<"payments">[]>();
    for (const payment of withPack) {
      const id = payment.packId!;
      const list = groups.get(id) ?? [];
      list.push(payment);
      groups.set(id, list);
    }
    let best: Doc<"payments">[] = [];
    let bestScore = -1;
    for (const group of groups.values()) {
      const hasPending = group.some((p) => p.status !== "paid");
      const score =
        (hasPending ? 1_000_000_000_000 : 0) + Math.max(...group.map((p) => p.createdAt));
      if (score > bestScore) {
        bestScore = score;
        best = group;
      }
    }
    return { packId: best[0]!.packId!, packPayments: best };
  }

  const editable = daily.filter((p) => p.status !== "paid");
  const target = editable.length > 0 ? editable : daily;
  return { packId: target[0]?.packId ?? null, packPayments: target };
}

export function summarizeDailyPackPayments(payments: Doc<"payments">[]) {
  const daily = payments
    .filter((p) => p.type === "daily")
    .sort((a, b) => a.referenceMonth.localeCompare(b.referenceMonth));

  if (daily.length === 0) {
    return {
      dailySessionDates: [] as string[],
      dailyDisplayAmount: 0,
      paymentStatus: "pending" as const,
    };
  }

  const { packPayments } = resolvePrimaryDailyPack(daily);
  const active =
    packPayments.length > 0
      ? [...packPayments].sort((a, b) => a.referenceMonth.localeCompare(b.referenceMonth))
      : daily;

  const dailySessionDates = active.map((p) => p.referenceMonth);
  const allPaid = active.every((p) => p.status === "paid");
  const anyLate = active.some((p) => p.status === "late");
  const lead =
    active.find((p) => p.packRole === "lead") ??
    active.reduce((a, b) => (a.expectedAmount >= b.expectedAmount ? a : b));

  let dailyDisplayAmount = 0;
  const paidTotal = active.reduce((sum, p) => sum + (p.paidAmount ?? 0), 0);

  if (allPaid && paidTotal > 0) {
    dailyDisplayAmount = lead && (lead.paidAmount ?? 0) > 0 ? (lead.paidAmount ?? 0) : paidTotal;
  } else if (lead) {
    dailyDisplayAmount = lead.expectedAmount;
  } else {
    dailyDisplayAmount = active.reduce((sum, p) => sum + p.expectedAmount, 0);
  }

  const paymentStatus: PaymentDisplayStatus = allPaid ? "paid" : anyLate ? "late" : "pending";

  return { dailySessionDates, dailyDisplayAmount, paymentStatus };
}
