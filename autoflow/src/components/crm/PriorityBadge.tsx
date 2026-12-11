import { Badge } from "@/components/ui/badge";
import {
  formatPriorityLabel,
  PRIORITY_COLORS,
  type CrmPriority,
} from "@/lib/crm/constants";

type Props = { priority?: string };

export function PriorityBadge({ priority }: Props) {
  if (!priority) return <span className="text-muted-foreground text-sm">—</span>;
  const p = priority as CrmPriority;
  const color = PRIORITY_COLORS[p] ?? "#6b7280";
  return (
    <Badge variant="outline" style={{ borderColor: color, color }}>
      {formatPriorityLabel(priority)}
    </Badge>
  );
}

