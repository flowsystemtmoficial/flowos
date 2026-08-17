import { hapticSuccess } from "@/lib/haptics";

export type PaymentApprovalType = "cash" | "pending";

export type PaymentApprovalRequest = {
  studentId: string;
  approvalType: PaymentApprovalType;
  studentName?: string;
};

type PaymentApprovalListener = (request: PaymentApprovalRequest) => void;

const listeners = new Set<PaymentApprovalListener>();

export function requestPaymentApproval(request: PaymentApprovalRequest) {
  void hapticSuccess();
  for (const listener of listeners) {
    listener(request);
  }
}

export function subscribePaymentApproval(listener: PaymentApprovalListener) {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
}

export function parsePushNotificationData(data: Record<string, unknown> | undefined): {
  actionId?: string;
  studentId?: string;
  approvalType?: PaymentApprovalType;
  link?: string;
} {
  if (!data) return {};

  const actionId = typeof data.actionId === "string" ? data.actionId : undefined;
  const studentId = typeof data.studentId === "string" ? data.studentId : undefined;
  const approvalType =
    data.approvalType === "cash" || data.approvalType === "pending" ? data.approvalType : undefined;
  const link = typeof data.link === "string" ? data.link : undefined;

  return { actionId, studentId, approvalType, link };
}

export function hasApprovalActionInUrl(search: string): boolean {
  const params = new URLSearchParams(search.startsWith("?") ? search.slice(1) : search);
  return params.get("acao") === "aprovar-pagamento";
}

export function clearApprovalActionFromUrl() {
  const url = new URL(window.location.href);
  url.searchParams.delete("acao");
  const next = `${url.pathname}${url.search}${url.hash}`;
  window.history.replaceState(null, "", next);
}
