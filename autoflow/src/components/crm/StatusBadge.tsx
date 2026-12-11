import { Badge } from "@/components/ui/badge";
import { formatStatusLabel, STATUS_COLORS, type CrmLeadStatus } from "@/lib/crm/constants";
import { normalizeLeadStatus } from "@/lib/crm/statusUtils";

type Props = { status: string; className?: string };

export function StatusBadge({ status, className }: Props) {
  const normalized = normalizeLeadStatus(status);
  const color = STATUS_COLORS[normalized as CrmLeadStatus] ?? "#6b7280";
  return (
    <Badge
      className={className}
      style={{ backgroundColor: color, color: "#fff", border: "none" }}
    >
      {formatStatusLabel(normalized)}
    </Badge>
  );
}

