import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { useLocation } from "wouter";
import { adminPath } from "@/lib/urls";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import {
  KANBAN_COLUMNS,
  STATUS_LABELS,
  formatNextActionLabel,
  type CrmLeadStatus,
} from "@/lib/crm/constants";
import { PriorityBadge } from "./PriorityBadge";
import { normalizeLeadStatus } from "@/lib/crm/statusUtils";
import type { Doc } from "@convex/_generated/dataModel";

type Props = {
  leads: Doc<"crmLeads">[];
  onStatusClick: (leadId: string, newStatus: CrmLeadStatus) => void;
};

export function CrmKanbanBoard({ leads, onStatusClick }: Props) {
  const [, setLocation] = useLocation();

  const byColumn = (col: CrmLeadStatus) =>
    leads.filter((l) => normalizeLeadStatus(l.status) === col);

  return (
    <div className="flex gap-3 overflow-x-auto pb-4 min-h-[400px]">
      {KANBAN_COLUMNS.map((col) => (
        <div key={col} className="flex-shrink-0 w-64">
          <div className="font-medium text-sm mb-2 px-1">
            {STATUS_LABELS[col]} ({byColumn(col).length})
          </div>
          <div className="space-y-2">
            {byColumn(col).map((lead) => (
              <Card
                key={lead._id}
                className="cursor-pointer hover:border-primary"
                onClick={() => setLocation(adminPath(`/crm/leads/${lead._id}`))}
              >
                <CardHeader className="p-3 pb-1">
                  <CardTitle className="text-sm font-medium leading-tight">
                    {lead.name}
                  </CardTitle>
                  <p className="text-xs text-muted-foreground">
                    {lead.city} · {lead.mainModality ?? lead.modalities?.[0]}
                  </p>
                </CardHeader>
                <CardContent className="p-3 pt-0 space-y-2">
                  <PriorityBadge priority={lead.priority} />
                  <p className="text-xs">
                    {formatNextActionLabel(lead.nextAction)}
                  </p>
                  {lead.nextActionDate && (
                    <p className="text-xs text-muted-foreground">
                      {format(lead.nextActionDate, "dd/MM", { locale: ptBR })}
                    </p>
                  )}
                  <select
                    className="text-xs w-full border rounded px-1 py-0.5"
                    value={normalizeLeadStatus(lead.status)}
                    onClick={(e) => e.stopPropagation()}
                    onChange={(e) => {
                      e.stopPropagation();
                      onStatusClick(lead._id, e.target.value as CrmLeadStatus);
                    }}
                  >
                    {KANBAN_COLUMNS.map((s) => (
                      <option key={s} value={s}>
                        {STATUS_LABELS[s]}
                      </option>
                    ))}
                  </select>
                </CardContent>
              </Card>
            ))}
          </div>
        </div>
      ))}
    </div>
  );
}


