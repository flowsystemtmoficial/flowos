import { getPaymentDisplayStatus } from "@/lib/paymentDisplayStatus";
import type { Doc } from "@convex/_generated/dataModel";
import { formatCalendarDatePtBr } from "@/lib/referenceMonth";
import { normalizeCalendarDateIso } from "@/lib/calendar-date";

export function formatReference(referenceMonth: string) {
  const parts = referenceMonth.split("-");
  if (parts.length === 2) {
    const [year, month] = parts;
    const date = new Date(Number(year), Number(month) - 1, 1);
    if (!Number.isNaN(date.getTime())) {
      return date.toLocaleDateString("pt-BR", { month: "long", year: "numeric" });
    }
  }
  if (parts.length === 3) {
    const [year, month, day] = parts;
    const date = new Date(Number(year), Number(month) - 1, Number(day));
    if (!Number.isNaN(date.getTime())) {
      return date.toLocaleDateString("pt-BR");
    }
  }
  return referenceMonth;
}

export function formatBirthDate(birthDate?: string) {
  if (!birthDate) return undefined;
  const date = new Date(birthDate);
  if (Number.isNaN(date.getTime())) return birthDate;
  return date.toLocaleDateString("pt-BR");
}

export function formatDueDate(dueDate?: string) {
  if (!dueDate) return "—";
  const iso = normalizeCalendarDateIso(dueDate);
  if (/^\d{4}-\d{2}-\d{2}$/.test(iso)) {
    return formatCalendarDatePtBr(iso);
  }
  return dueDate;
}

export function getPaymentMethodLabel(method?: string, notes?: string) {
  if (
    method === "partnership" ||
    ((!method || method === "other") && notes?.includes("Parceria"))
  ) {
    return "Parceria";
  }
  switch (method) {
    case "pix":
      return "Pix";
    case "credit_card":
      return "Cartão de crédito";
    case "debit_card":
      return "Cartão de débito";
    case "cash":
      return "Dinheiro";
    case "bank_transfer":
      return "Transferência";
    case "stripe":
      return "Stripe";
    case "other":
      return "Outro";
    default:
      return "—";
  }
}

export type TuitionPaymentMethod = NonNullable<Doc<"payments">["paymentMethod"]>;

export const TUITION_PAYMENT_METHOD_OPTIONS: {
  value: TuitionPaymentMethod;
  label: string;
}[] = [
  { value: "pix", label: "Pix" },
  { value: "cash", label: "Dinheiro" },
  { value: "credit_card", label: "Cartão de crédito" },
  { value: "debit_card", label: "Cartão de débito" },
  { value: "bank_transfer", label: "Transferência" },
  { value: "stripe", label: "Stripe" },
  { value: "partnership", label: "Parceria" },
  { value: "other", label: "Outro" },
];

export function resolveTuitionPaymentMethod(
  method?: string,
  notes?: string,
): TuitionPaymentMethod | undefined {
  if (
    method === "partnership" ||
    ((!method || method === "other") && notes?.includes("Parceria"))
  ) {
    return "partnership";
  }
  if (
    method === "pix" ||
    method === "credit_card" ||
    method === "debit_card" ||
    method === "cash" ||
    method === "bank_transfer" ||
    method === "stripe" ||
    method === "other"
  ) {
    return method;
  }
  return undefined;
}

export function getTypeLabel(type: "monthly" | "daily") {
  return type === "monthly" ? "Mensalidade" : "Diária";
}

export function getPaymentStatusFromRecord(
  payment: Pick<Doc<"payments">, "status" | "dueDate" | "paymentMethod" | "cashApprovalStatus">,
) {
  return getPaymentDisplayStatus(payment);
}
