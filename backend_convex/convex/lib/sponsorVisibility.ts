import type { Doc } from "../_generated/dataModel";
import { getPaymentDisplayStatus } from "./paymentDisplayStatus";

export { getPaymentDisplayStatus };

export function isSponsorPubliclyVisible(
  sponsor: Pick<Doc<"sponsors">, "status" | "source" | "paymentStatus">,
): boolean {
  if (sponsor.status !== "active") return false;
  if (sponsor.source === "manual") return true;
  return sponsor.paymentStatus === "paid";
}

export function getCurrentReferenceMonth(): string {
  const now = new Date();
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, "0")}`;
}

export function buildMonthlyDueDate(referenceMonth: string, dueDay?: number): string {
  const now = new Date();
  const effectiveDueDay = dueDay ?? now.getDate();
  const day = Math.min(31, Math.max(1, Math.floor(effectiveDueDay)));
  return `${referenceMonth}-${String(day).padStart(2, "0")}`;
}
