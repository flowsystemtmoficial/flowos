import { Badge } from "@/components/ui/badge";
import { PartnershipStatusBadge, PaymentStatusBadge } from "./studentBadges";
import { getPaymentMethodLabel } from "@/lib/studentFormatters";
import { Banknote, QrCode } from "lucide-react";

export type StudentBillingInfo = {
  partnershipApprovalStatus?: "pending" | "approved" | "rejected";
  paymentStatus?: "paid" | "pending" | "late";
  cashApprovalStatus?: "pending" | "approved";
  currentPaymentMethod?: string;
};

export function StudentListStatusBadge({ student }: { student: StudentBillingInfo }) {
  if (
    student.partnershipApprovalStatus === "pending" ||
    student.partnershipApprovalStatus === "approved"
  ) {
    return <PartnershipStatusBadge status={student.partnershipApprovalStatus} />;
  }

  if (student.paymentStatus) {
    return <PaymentStatusBadge status={student.paymentStatus} />;
  }

  return <span className="text-xs text-muted-foreground">—</span>;
}

export function StudentListPaymentMethodBadge({ student }: { student: StudentBillingInfo }) {
  const isPartnership =
    student.partnershipApprovalStatus === "pending" ||
    student.partnershipApprovalStatus === "approved";

  if (isPartnership) {
    return <span className="text-xs text-muted-foreground">—</span>;
  }

  const method = student.cashApprovalStatus === "pending" ? "cash" : student.currentPaymentMethod;

  if (method === "cash") {
    return (
      <Badge
        variant="outline"
        className="text-[10px] gap-1.5 font-bold uppercase border-amber-500/25 text-amber-400 bg-amber-500/10"
      >
        <Banknote className="w-3 h-3" />
        Dinheiro
      </Badge>
    );
  }

  if (method === "pix") {
    return (
      <Badge
        variant="outline"
        className="text-[10px] gap-1.5 font-bold uppercase border-sky-500/25 text-sky-400 bg-sky-500/10"
      >
        <QrCode className="w-3 h-3" />
        Pix
      </Badge>
    );
  }

  if (method) {
    return <span className="text-xs text-muted-foreground">{getPaymentMethodLabel(method)}</span>;
  }

  return <span className="text-xs text-muted-foreground">—</span>;
}
