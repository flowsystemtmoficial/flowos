import { Badge } from "@/components/ui/badge";
import { cn } from "@/lib/utils";
import { Handshake } from "lucide-react";

export function PaymentStatusBadge({ status }: { status: "paid" | "pending" | "late" }) {
  const config = {
    paid: {
      label: "Pago",
      className: "bg-emerald-500/10 text-emerald-400 border-emerald-500/25",
      dot: "bg-emerald-400",
    },
    pending: {
      label: "Pendente",
      className: "bg-amber-500/10 text-amber-400 border-amber-500/25",
      dot: "bg-amber-400",
    },
    late: {
      label: "Atrasado",
      className: "bg-red-500/10 text-red-400 border-red-500/25",
      dot: "bg-red-400",
    },
  };
  const c = config[status] ?? config.pending;
  return (
    <Badge variant="outline" className={cn("gap-1.5 text-[10px] font-bold uppercase", c.className)}>
      <span className={cn("w-1.5 h-1.5 rounded-full", c.dot)} />
      {c.label}
    </Badge>
  );
}

export function StudentStatusBadge({ status }: { status: "active" | "paused" | "inactive" }) {
  const config = {
    active: "bg-blue-500/10 text-blue-400 border-blue-500/25",
    paused: "bg-orange-500/10 text-orange-400 border-orange-500/25",
    inactive: "bg-muted/50 text-muted-foreground border-card-border",
  };
  const labels = { active: "Ativo", paused: "Pausado", inactive: "Inativo" };
  return (
    <Badge
      variant="outline"
      className={cn("text-[10px] font-bold uppercase", config[status] ?? config.active)}
    >
      {labels[status] ?? status}
    </Badge>
  );
}

export function PlanTypeBadge({ planType }: { planType: "monthly" | "daily" }) {
  const isDaily = planType === "daily";
  return (
    <Badge
      variant="outline"
      className={cn(
        "text-[10px] font-bold uppercase",
        isDaily
          ? "bg-violet-500/10 text-violet-400 border-violet-500/25"
          : "bg-sky-500/10 text-sky-400 border-sky-500/25",
      )}
    >
      {isDaily ? "Diária" : "Mensal"}
    </Badge>
  );
}

export function PartnershipStatusBadge({
  status,
}: {
  status: "pending" | "approved" | "rejected";
}) {
  let label: string;
  let className: string;
  if (status === "pending") {
    label = "Aguardando";
    className = "border-violet-500/25 text-violet-400 bg-violet-500/10";
  } else if (status === "approved") {
    label = "Parceria";
    className = "border-violet-500/25 text-violet-400 bg-violet-500/10";
  } else {
    label = "Rejeitado";
    className = "border-red-500/25 text-red-400 bg-red-500/10";
  }
  return (
    <Badge variant="outline" className={cn("text-[10px] gap-1.5 font-bold uppercase", className)}>
      <Handshake className="w-3 h-3 shrink-0" />
      {label}
    </Badge>
  );
}
