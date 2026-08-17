import { formatCurrency } from "@/lib/utils";
import { formatDueDate } from "@/lib/studentFormatters";
import type { StudentProfileData } from "./StudentProfileCard";
import { StudentListPaymentMethodBadge, StudentListStatusBadge } from "./StudentBillingBadges";

type Props = {
  student: StudentProfileData;
  referenceMonthLabel?: string;
  className?: string;
};

export function StudentMonthSummaryCard({ student, referenceMonthLabel, className }: Props) {
  return (
    <div className={`rounded-2xl border border-card-border bg-card/60 p-4 ${className ?? ""}`}>
      <p className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground mb-3">
        Resumo do mês
        {referenceMonthLabel ? (
          <span className="normal-case font-semibold text-foreground ml-1">
            — {referenceMonthLabel}
          </span>
        ) : null}
      </p>
      <div className="grid grid-cols-2 gap-2 text-xs">
        <div className="rounded-lg bg-muted/20 px-2.5 py-2">
          <p className="text-[10px] uppercase font-bold text-muted-foreground tracking-wide">
            Valor
          </p>
          <p className="text-base font-black tabular-nums text-foreground mt-0.5">
            {formatCurrency(student.finalAmount)}
          </p>
          {(student.discountAmount ?? 0) > 0 && (
            <p className="text-[10px] text-emerald-500 mt-0.5">
              -{formatCurrency(student.discountAmount!)}
            </p>
          )}
        </div>
        {student.planType === "monthly" && student.monthlyDueDate && (
          <div className="rounded-lg bg-muted/20 px-2.5 py-2">
            <p className="text-[10px] uppercase font-bold text-muted-foreground tracking-wide">
              Vencimento
            </p>
            <p className="text-sm font-medium text-foreground mt-1">
              {formatDueDate(student.monthlyDueDate)}
            </p>
          </div>
        )}
        <div className="rounded-lg bg-muted/20 px-2.5 py-2">
          <p className="text-[10px] uppercase font-bold text-muted-foreground tracking-wide">
            Status
          </p>
          <div className="mt-1">
            <StudentListStatusBadge student={student} />
          </div>
        </div>
        <div className="rounded-lg bg-muted/20 px-2.5 py-2">
          <p className="text-[10px] uppercase font-bold text-muted-foreground tracking-wide">
            Pagamento
          </p>
          <div className="mt-1">
            <StudentListPaymentMethodBadge student={student} />
          </div>
        </div>
      </div>
    </div>
  );
}
