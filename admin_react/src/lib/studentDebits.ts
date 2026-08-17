import type { Doc } from "@convex/_generated/dataModel";
import { getPaymentDisplayStatus } from "@/lib/paymentDisplayStatus";

export type StudentDebitPayment = Doc<"payments">;
export type PaymentType = StudentDebitPayment["type"];
export type MensalidadesTab = "all" | "overdue" | "upcoming";

export type PaymentTypeIconKey = "monthly" | "daily" | "store" | "event" | "sponsor" | "default";

export function getPaymentTypeLabel(type: PaymentType): string {
  switch (type) {
    case "monthly":
      return "Mensalidade";
    case "daily":
      return "Diária";
    case "store":
      return "Venda";
    case "event":
      return "Evento";
    case "sponsor":
      return "Patrocínio";
    default:
      return "Pagamento";
  }
}

export function getPaymentTypeIconKey(type: PaymentType): PaymentTypeIconKey {
  switch (type) {
    case "monthly":
      return "monthly";
    case "daily":
      return "daily";
    case "store":
      return "store";
    case "event":
      return "event";
    case "sponsor":
      return "sponsor";
    default:
      return "default";
  }
}

function compareDueDateAsc(a: StudentDebitPayment, b: StudentDebitPayment): number {
  const aTime = new Date(a.dueDate).getTime();
  const bTime = new Date(b.dueDate).getTime();
  if (!Number.isNaN(aTime) && !Number.isNaN(bTime)) return aTime - bTime;
  return a.referenceMonth.localeCompare(b.referenceMonth);
}

function compareDueDateDesc(a: StudentDebitPayment, b: StudentDebitPayment): number {
  return -compareDueDateAsc(a, b);
}

function paidAtSortKey(paidAt?: string): number {
  if (!paidAt) return 0;
  const time = new Date(paidAt).getTime();
  return Number.isNaN(time) ? 0 : time;
}

function compareHistoryDesc(a: StudentDebitPayment, b: StudentDebitPayment): number {
  const aPaid = paidAtSortKey(a.paidAt);
  const bPaid = paidAtSortKey(b.paidAt);
  if (aPaid !== bPaid) return bPaid - aPaid;
  return b.referenceMonth.localeCompare(a.referenceMonth);
}

export function formatDebitDate(dateString?: string | number): string {
  if (!dateString) return "—";

  // Handle YYYY-MM-DD strings to avoid timezone shift
  if (typeof dateString === "string" && /^\d{4}-\d{2}-\d{2}$/.test(dateString)) {
    const [year, month, day] = dateString.split("-").map(Number);
    const date = new Date(year, month - 1, day);
    if (!Number.isNaN(date.getTime())) {
      return date.toLocaleDateString("pt-BR");
    }
  }

  const date = typeof dateString === "number" ? new Date(dateString) : new Date(dateString);
  if (Number.isNaN(date.getTime())) return String(dateString);
  return date.toLocaleDateString("pt-BR");
}

export function categorizeStudentDebits(
  payments: StudentDebitPayment[],
  now: Date = new Date(),
): {
  upcoming: StudentDebitPayment[];
  overdue: StudentDebitPayment[];
  history: StudentDebitPayment[];
} {
  const upcoming: StudentDebitPayment[] = [];
  const overdue: StudentDebitPayment[] = [];
  const history: StudentDebitPayment[] = [];

  for (const payment of payments) {
    const displayStatus = getPaymentDisplayStatus(payment, now);

    if (displayStatus === "paid") {
      history.push(payment);
      continue;
    }

    if (payment.type !== "monthly") continue;

    if (displayStatus === "late") {
      overdue.push(payment);
    } else if (displayStatus === "pending") {
      upcoming.push(payment);
    }
  }

  upcoming.sort(compareDueDateAsc);
  overdue.sort(compareDueDateDesc);
  history.sort(compareHistoryDesc);

  return { upcoming, overdue, history };
}

export function getPaymentAmount(payment: StudentDebitPayment): number {
  return payment.paidAmount > 0 ? payment.paidAmount : payment.expectedAmount;
}
