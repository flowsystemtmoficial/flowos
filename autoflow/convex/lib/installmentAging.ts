import type { Doc, Id } from "../_generated/dataModel";
import { deriveInstallmentStatus } from "./vehicleSaleLogic";

export type AgingBucketId = "1-30" | "31-60" | "61-90" | "90+";

export type AgingBucket = {
  id: AgingBucketId;
  label: string;
  count: number;
  totalAmount: number;
};

export type AgingInstallmentRow = {
  installmentId: Id<"vehicleInstallments">;
  clientId: Id<"clients">;
  vehicleId: Id<"vehicles">;
  installmentNumber: number;
  dueDate: string;
  expectedAmount: number;
  daysOverdue: number;
  bucketId: AgingBucketId;
};

export type AgingReport = {
  buckets: AgingBucket[];
  installments: AgingInstallmentRow[];
  totalOverdue: number;
  totalCount: number;
};

const BUCKET_DEFS: Array<{ id: AgingBucketId; label: string; min: number; max: number | null }> =
  [
    { id: "1-30", label: "1–30 dias", min: 1, max: 30 },
    { id: "31-60", label: "31–60 dias", min: 31, max: 60 },
    { id: "61-90", label: "61–90 dias", min: 61, max: 90 },
    { id: "90+", label: "90+ dias", min: 91, max: null },
  ];

function daysBetween(dueDate: string, today: string): number {
  const [dy, dm, dd] = dueDate.split("-").map(Number);
  const [ty, tm, td] = today.split("-").map(Number);
  const dueMs = Date.UTC(dy, dm - 1, dd);
  const todayMs = Date.UTC(ty, tm - 1, td);
  return Math.floor((todayMs - dueMs) / (1000 * 60 * 60 * 24));
}

function classifyBucket(daysOverdue: number): AgingBucketId {
  if (daysOverdue <= 30) return "1-30";
  if (daysOverdue <= 60) return "31-60";
  if (daysOverdue <= 90) return "61-90";
  return "90+";
}

type InstallmentInput = Pick<
  Doc<"vehicleInstallments">,
  "_id" | "clientId" | "vehicleId" | "installmentNumber" | "dueDate" | "expectedAmount" | "status"
>;

export function buildAgingReport(
  installments: InstallmentInput[],
  today: string,
  listLimit: number = 50,
): AgingReport {
  const overdueRows: AgingInstallmentRow[] = [];

  for (const installment of installments) {
    if (installment.status === "cancelled" || installment.status === "paid") continue;
    const derived = deriveInstallmentStatus(installment, today);
    if (derived !== "late") continue;

    const daysOverdue = daysBetween(installment.dueDate, today);
    if (daysOverdue < 1) continue;

    overdueRows.push({
      installmentId: installment._id,
      clientId: installment.clientId,
      vehicleId: installment.vehicleId,
      installmentNumber: installment.installmentNumber,
      dueDate: installment.dueDate,
      expectedAmount: installment.expectedAmount,
      daysOverdue,
      bucketId: classifyBucket(daysOverdue),
    });
  }

  overdueRows.sort((a, b) => b.daysOverdue - a.daysOverdue);

  const bucketMap = new Map<AgingBucketId, AgingBucket>();
  for (const def of BUCKET_DEFS) {
    bucketMap.set(def.id, { id: def.id, label: def.label, count: 0, totalAmount: 0 });
  }

  for (const row of overdueRows) {
    const bucket = bucketMap.get(row.bucketId)!;
    bucket.count += 1;
    bucket.totalAmount += row.expectedAmount;
  }

  for (const bucket of bucketMap.values()) {
    bucket.totalAmount = Math.round(bucket.totalAmount * 100) / 100;
  }

  const totalOverdue = overdueRows.reduce((sum, row) => sum + row.expectedAmount, 0);

  return {
    buckets: BUCKET_DEFS.map((def) => bucketMap.get(def.id)!),
    installments: overdueRows.slice(0, listLimit),
    totalOverdue: Math.round(totalOverdue * 100) / 100,
    totalCount: overdueRows.length,
  };
}
