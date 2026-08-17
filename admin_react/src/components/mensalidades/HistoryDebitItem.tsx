import type { StudentDebitPayment } from "@/lib/studentDebits";
import {
  formatDebitDate,
  getPaymentAmount,
  getPaymentTypeIconKey,
  getPaymentTypeLabel,
} from "@/lib/studentDebits";
import { getPaymentMethodLabel } from "@/lib/studentFormatters";
import { formatCurrency } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Calendar, DollarSign, Download, HandCoins, ShoppingCart, Ticket } from "lucide-react";
import type { PaymentTypeIconKey } from "@/lib/studentDebits";

type Props = {
  payment: StudentDebitPayment;
  onReceipt?: (payment: StudentDebitPayment) => void;
};

function TypeIcon({ iconKey }: { iconKey: PaymentTypeIconKey }) {
  const className = "w-5 h-5 text-muted-foreground";
  switch (iconKey) {
    case "store":
      return <ShoppingCart className={className} />;
    case "event":
      return <Ticket className={className} />;
    case "sponsor":
      return <HandCoins className={className} />;
    case "daily":
      return <Calendar className={className} />;
    case "monthly":
    default:
      return <DollarSign className={className} />;
  }
}

export function HistoryDebitItem({ payment, onReceipt }: Props) {
  const iconKey = getPaymentTypeIconKey(payment.type);
  const typeLabel = getPaymentTypeLabel(payment.type);
  const methodLabel = getPaymentMethodLabel(payment.paymentMethod, payment.notes);
  const displayDate = formatDebitDate(payment.paidAt ?? payment.dueDate);

  return (
    <div className="flex items-center gap-3 rounded-xl border border-card-border bg-card p-3">
      <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-muted">
        <TypeIcon iconKey={iconKey} />
      </div>
      <div className="min-w-0 flex-1">
        <p className="font-semibold text-foreground truncate">{typeLabel}</p>
        <p className="text-sm text-muted-foreground">
          {formatCurrency(getPaymentAmount(payment))}
          {methodLabel !== "—" ? ` · ${methodLabel}` : ""}
        </p>
      </div>
      <div className="flex shrink-0 items-center gap-2">
        <span className="text-sm text-muted-foreground">{displayDate}</span>
        {onReceipt && payment.type === "monthly" && (
          <Button
            variant="ghost"
            size="icon"
            className="h-8 w-8"
            aria-label="Baixar recibo"
            onClick={() => onReceipt(payment)}
          >
            <Download className="w-4 h-4" />
          </Button>
        )}
      </div>
    </div>
  );
}
