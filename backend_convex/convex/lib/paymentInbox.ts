import type { Doc } from "../_generated/dataModel";
import { isCashPendingApproval, hasSubmittedPaymentProof } from "./paymentDisplayStatus";

type PaymentConfirmationFields = Pick<
  Doc<"payments">,
  "type" | "status" | "paymentMethod" | "cashApprovalStatus" | "paymentProofStorageId"
>;

type StudentPaymentHistoryFields = Pick<Doc<"payments">, "type" | "status">;

/** Pagamento que exige confirmação do admin na caixa de ação da home. */
export function paymentNeedsAdminConfirmation(
  payment: PaymentConfirmationFields,
  studentMonthlyPayments: StudentPaymentHistoryFields[],
): boolean {
  if (payment.type !== "monthly") return false;
  if (isCashPendingApproval(payment)) return true;
  if (hasSubmittedPaymentProof(payment)) return true;

  const hasPaidMonthly = studentMonthlyPayments.some(
    (p) => p.type === "monthly" && p.status === "paid",
  );
  return !hasPaidMonthly;
}
