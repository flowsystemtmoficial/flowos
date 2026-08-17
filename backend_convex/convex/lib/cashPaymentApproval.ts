import type { Doc } from "../_generated/dataModel";

/** Pagamento em dinheiro aguardando confirmação do CT. */
export function isCashPendingApproval(payment?: {
  paymentMethod?: string;
  cashApprovalStatus?: string;
}): boolean {
  return payment?.paymentMethod === "cash" && payment.cashApprovalStatus === "pending";
}

/** Dinheiro já quitado mas com flag de aprovação pendente (estado inconsistente). */
export function isPaidCashAwaitingApprovalFlag(payment: Doc<"payments">): boolean {
  return payment.status === "paid" && isCashPendingApproval(payment);
}
