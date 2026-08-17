import type { Doc, Id } from "../_generated/dataModel";
import type { QueryCtx } from "../_generated/server";
import { buildActiveStudentMap, paymentCountsTowardReceivables } from "./paymentReceivables";
import { resolveMemberFk } from "./memberHelpers";

export const PAYMENT_TYPE_LABELS: Record<Doc<"payments">["type"], string> = {
  monthly: "Mensalidades",
  daily: "Diárias",
  event: "Eventos",
  store: "Loja",
  sponsor: "Patrocinadores",
};

export function excludeSessionPack(payments: Doc<"payments">[]): Doc<"payments">[] {
  return payments.filter((p) => p.packRole !== "session");
}

export async function collectPaymentsForMonth(
  ctx: QueryCtx,
  ctId: Id<"cts">,
  referenceMonth: string,
): Promise<Doc<"payments">[]> {
  const monthlyPayments = await ctx.db
    .query("payments")
    .withIndex("by_ct_reference_month", (q) =>
      q.eq("ctId", ctId).eq("referenceMonth", referenceMonth),
    )
    .collect();

  const dailyPayments = await ctx.db
    .query("payments")
    .withIndex("by_ct_type", (q) => q.eq("ctId", ctId).eq("type", "daily"))
    .collect();

  const dailyFiltered = dailyPayments.filter(
    (p) => p.referenceMonth.startsWith(`${referenceMonth}-`) && p.referenceMonth !== referenceMonth,
  );

  return excludeSessionPack([...monthlyPayments, ...dailyFiltered]);
}

export function monthLabel(referenceMonth: string): string {
  const [year, month] = referenceMonth.split("-").map(Number);
  const d = new Date(year, month - 1, 1);
  const label = d.toLocaleDateString("pt-BR", { month: "short" });
  return label.charAt(0).toUpperCase() + label.slice(1, 3);
}

export function shiftReferenceMonth(referenceMonth: string, delta: number): string {
  const [year, month] = referenceMonth.split("-").map(Number);
  const d = new Date(year, month - 1 + delta, 1);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}`;
}

export async function resolvePaymentOriginLabel(
  ctx: QueryCtx,
  payment: Doc<"payments">,
): Promise<string> {
  if (payment.studentId) {
    const student = await ctx.db.get(payment.studentId);
    if (student?.name) return student.name;
  }
  if (payment.sponsorId) {
    const sponsor = await ctx.db.get(payment.sponsorId);
    if (sponsor?.name) return sponsor.name;
  }
  if (payment.eventRegistrationId) {
    const reg = await ctx.db.get(payment.eventRegistrationId);
    if (reg?.guestName) return reg.guestName;
  }
  return "—";
}

type SummaryAgg = {
  expectedRevenue: number;
  receivedRevenue: number;
  pendingRevenue: number;
  lateRevenue: number;
  paidCount: number;
  lateStudentsCount: number;
};

export function aggregateMonthPayments(
  payments: Doc<"payments">[],
  activeStudentById: Map<Id<"members">, Doc<"members">>,
  expectedRevenue: number,
): {
  summary: SummaryAgg;
  byType: { type: Doc<"payments">["type"]; label: string; received: number }[];
  byMethod: { method: string; label: string; received: number; share: number }[];
  byCategory: { categoryId: string; name: string; received: number; share: number }[];
} {
  const countsTowardReceivables = (p: Doc<"payments">) =>
    paymentCountsTowardReceivables(p, activeStudentById);

  const receivedRevenue = payments
    .filter((p) => p.status === "paid" && countsTowardReceivables(p))
    .reduce((acc, p) => acc + p.paidAmount, 0);

  const pendingRevenue = payments
    .filter((p) => p.status === "pending" && countsTowardReceivables(p))
    .reduce((acc, p) => acc + p.expectedAmount, 0);

  const lateRevenue = payments
    .filter((p) => p.status === "late" && countsTowardReceivables(p))
    .reduce((acc, p) => acc + p.expectedAmount, 0);

  const paidCount = payments.filter((p) => p.status === "paid").length;

  const activeStudentIds = new Set(activeStudentById.keys());
  const lateStudentIds = new Set(
    payments
      .filter((p) => {
        const memberId = resolveMemberFk(p);
        return (
          p.status === "late" &&
          countsTowardReceivables(p) &&
          memberId &&
          activeStudentIds.has(memberId)
        );
      })
      .map((p) => resolveMemberFk(p)!),
  );

  const typeKeys: Doc<"payments">["type"][] = ["monthly", "daily", "event", "store", "sponsor"];
  const byType = typeKeys.map((type) => ({
    type,
    label: PAYMENT_TYPE_LABELS[type],
    received: payments
      .filter((p) => p.type === type && p.status === "paid")
      .reduce((acc, p) => acc + p.paidAmount, 0),
  }));

  const methodLabels: Record<string, string> = {
    pix: "Pix",
    credit_card: "Cartão de crédito",
    debit_card: "Cartão de débito",
    cash: "Dinheiro",
    bank_transfer: "Transferência",
    stripe: "Stripe",
    partnership: "Parceria",
    other: "Outro",
    unknown: "Não informado",
  };

  const methodTotals = new Map<string, number>();
  for (const p of payments) {
    if (p.status !== "paid") continue;
    const key = p.paymentMethod ?? "unknown";
    methodTotals.set(key, (methodTotals.get(key) ?? 0) + p.paidAmount);
  }

  const byMethod = [...methodTotals.entries()]
    .map(([method, received]) => ({
      method,
      label: methodLabels[method] ?? method,
      received,
      share: receivedRevenue > 0 ? (received / receivedRevenue) * 100 : 0,
    }))
    .sort((a, b) => b.received - a.received);

  return {
    summary: {
      expectedRevenue,
      receivedRevenue,
      pendingRevenue,
      lateRevenue,
      paidCount,
      lateStudentsCount: lateStudentIds.size,
    },
    byType,
    byMethod,
    byCategory: [],
  };
}

export async function aggregateByCategory(
  ctx: QueryCtx,
  payments: Doc<"payments">[],
  activeStudentById: Map<Id<"members">, Doc<"members">>,
  receivedRevenue: number,
): Promise<{ categoryId: string; name: string; received: number; share: number }[]> {
  const categoryTotals = new Map<string, { name: string; received: number }>();
  const categoryIds = new Set<Id<"categories">>();

  for (const p of payments) {
    if (p.status !== "paid") continue;
    if (p.type !== "monthly" && p.type !== "daily") continue;
    const memberId = resolveMemberFk(p);
    if (!memberId) continue;
    const student = activeStudentById.get(memberId);
    if (!student?.categoryId) continue;
    categoryIds.add(student.categoryId);
  }

  const categoryNameById = new Map<string, string>();
  await Promise.all(
    [...categoryIds].map(async (categoryId) => {
      const category = await ctx.db.get(categoryId);
      categoryNameById.set(categoryId as string, category?.name ?? "Sem turma");
    }),
  );

  for (const p of payments) {
    if (p.status !== "paid") continue;
    if (p.type !== "monthly" && p.type !== "daily") continue;
    const memberId = resolveMemberFk(p);
    if (!memberId) continue;
    const student = activeStudentById.get(memberId);
    if (!student?.categoryId) continue;

    const catId = student.categoryId as string;
    const name = categoryNameById.get(catId) ?? "Sem turma";
    const prev = categoryTotals.get(catId) ?? { name, received: 0 };
    categoryTotals.set(catId, {
      name,
      received: prev.received + p.paidAmount,
    });
  }

  const monthlyDailyReceived = payments
    .filter((p) => p.status === "paid" && (p.type === "monthly" || p.type === "daily"))
    .reduce((acc, p) => acc + p.paidAmount, 0);

  const sorted = [...categoryTotals.entries()]
    .map(([categoryId, { name, received }]) => ({
      categoryId,
      name,
      received,
      share: monthlyDailyReceived > 0 ? (received / monthlyDailyReceived) * 100 : 0,
    }))
    .sort((a, b) => b.received - a.received);

  const top = sorted.slice(0, 5);
  const othersReceived = sorted.slice(5).reduce((acc, x) => acc + x.received, 0);
  if (othersReceived > 0) {
    top.push({
      categoryId: "others",
      name: "Outros",
      received: othersReceived,
      share: monthlyDailyReceived > 0 ? (othersReceived / monthlyDailyReceived) * 100 : 0,
    });
  }

  return top;
}

export function buildInsights(params: {
  receivedRevenue: number;
  expectedRevenue: number;
  trendPercent: number;
  byType: { type: Doc<"payments">["type"]; label: string; received: number }[];
  byMethod: { method: string; label: string; received: number; share: number }[];
  byCategory: { name: string; received: number; share: number }[];
}): string[] {
  const insights: string[] = [];

  if (params.trendPercent !== 0) {
    const dir = params.trendPercent >= 0 ? "subiu" : "caiu";
    insights.push(
      `Receita total ${dir} ${Math.abs(Math.round(params.trendPercent))}% em relação ao mês anterior.`,
    );
  }

  const pix = params.byMethod.find((m) => m.method === "pix");
  if (pix && pix.share >= 5) {
    insights.push(`Pix representou ${Math.round(pix.share)}% do que entrou neste mês.`);
  }

  for (const t of ["event", "store", "sponsor"] as const) {
    const row = params.byType.find((x) => x.type === t);
    if (row && row.received > 0 && params.receivedRevenue > 0) {
      const pct = Math.round((row.received / params.receivedRevenue) * 100);
      if (pct >= 3) {
        insights.push(`${row.label} responderam por ${pct}% do faturamento.`);
      }
    }
  }

  const topCat = params.byCategory[0];
  if (topCat && topCat.share >= 15) {
    insights.push(
      `A turma "${topCat.name}" concentrou ${Math.round(topCat.share)}% das mensalidades e diárias recebidas.`,
    );
  }

  const monthlyReceived = params.byType.find((x) => x.type === "monthly")?.received ?? 0;
  if (params.expectedRevenue > 0 && monthlyReceived > 0) {
    const realization = Math.round((monthlyReceived / params.expectedRevenue) * 100);
    insights.push(
      `Taxa de realização de mensalidades: ${realization}% do previsto (membros faturáveis).`,
    );
  }

  if (insights.length === 0) {
    insights.push("Selecione outro mês ou registre pagamentos para ver tendências.");
  }

  return insights.slice(0, 5);
}
