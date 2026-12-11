import { format, startOfDay } from "date-fns";
import { ptBR } from "date-fns/locale";
import { useLocation } from "wouter";
import { adminPath } from "@/lib/urls";
import { Badge } from "@/components/ui/badge";
import { Checkbox } from "@/components/ui/checkbox";
import { cn } from "@/lib/utils";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { StatusBadge } from "./StatusBadge";
import { PriorityBadge } from "./PriorityBadge";
import { formatNextActionLabel } from "@/lib/crm/constants";
import { LeadQuickActions } from "./LeadQuickActions";
import type { Doc, Id } from "@convex/_generated/dataModel";

type Lead = Doc<"crmLeads">;

type Props = {
  leads: Lead[];
  onQuickStatus: (id: Id<"crmLeads">, status: string) => void;
  onSetNextAction: (id: Id<"crmLeads">) => void;
  onRegisterConversation: (id: Id<"crmLeads">) => void;
  showOverdueBadge?: boolean;
  emptyMessage?: string;
  selectable?: boolean;
  selectedIds?: Set<Id<"crmLeads">>;
  onSelectedIdsChange?: (ids: Set<Id<"crmLeads">>) => void;
};

function isOverdue(nextActionDate?: number): boolean {
  if (!nextActionDate) return false;
  return nextActionDate < startOfDay(new Date()).getTime();
}

export function CrmTodayTable({
  leads,
  onQuickStatus,
  onSetNextAction,
  onRegisterConversation,
  showOverdueBadge = false,
  emptyMessage = "Nenhuma ação pendente para hoje.",
  selectable = false,
  selectedIds,
  onSelectedIdsChange,
}: Props) {
  const [, setLocation] = useLocation();

  const selected = selectedIds ?? new Set<Id<"crmLeads">>();
  const allSelected =
    selectable && leads.length > 0 && leads.every((l) => selected.has(l._id));
  const someSelected =
    selectable && leads.some((l) => selected.has(l._id)) && !allSelected;

  const toggleAll = (checked: boolean) => {
    if (!onSelectedIdsChange) return;
    if (checked) {
      onSelectedIdsChange(new Set(leads.map((l) => l._id)));
    } else {
      onSelectedIdsChange(new Set());
    }
  };

  const toggleOne = (leadId: Id<"crmLeads">, checked: boolean) => {
    if (!onSelectedIdsChange) return;
    const next = new Set(selected);
    if (checked) next.add(leadId);
    else next.delete(leadId);
    onSelectedIdsChange(next);
  };

  if (leads.length === 0) {
    return (
      <p className="text-sm text-muted-foreground py-4 text-center">
        {emptyMessage}
      </p>
    );
  }

  return (
    <Table>
      <TableHeader>
        <TableRow>
          {selectable && (
            <TableHead className="w-10">
              <Checkbox
                checked={allSelected ? true : someSelected ? "indeterminate" : false}
                onCheckedChange={(v) => toggleAll(v === true)}
                aria-label="Selecionar todos"
              />
            </TableHead>
          )}
          <TableHead>Lead</TableHead>
          <TableHead>Cidade</TableHead>
          <TableHead>Modalidade</TableHead>
          <TableHead>Status</TableHead>
          <TableHead>Próxima ação</TableHead>
          <TableHead>Prioridade</TableHead>
          <TableHead className="text-right">Ações</TableHead>
        </TableRow>
      </TableHeader>
      <TableBody>
        {leads.map((lead) => (
          <TableRow
            key={lead._id}
            className={cn(
              selectable && selected.has(lead._id) && "bg-primary/5",
            )}
          >
            {selectable && (
              <TableCell>
                <Checkbox
                  checked={selected.has(lead._id)}
                  onCheckedChange={(v) => toggleOne(lead._id, v === true)}
                  aria-label={`Selecionar ${lead.name}`}
                />
              </TableCell>
            )}
            <TableCell>
              <button
                type="button"
                className="font-medium text-left hover:underline"
                onClick={() => setLocation(adminPath(`/crm/leads/${lead._id}`))}
              >
                {lead.name}
              </button>
            </TableCell>
            <TableCell>{lead.city}</TableCell>
            <TableCell>{lead.mainModality ?? lead.modalities?.[0] ?? "—"}</TableCell>
            <TableCell>
              <StatusBadge status={lead.status} />
            </TableCell>
            <TableCell>
              <div className="flex items-center gap-2 flex-wrap">
                <span className="text-sm">
                  {formatNextActionLabel(lead.nextAction)}
                </span>
                {showOverdueBadge && isOverdue(lead.nextActionDate) && (
                  <Badge variant="destructive" className="text-[10px] px-1.5 py-0">
                    Atrasada
                  </Badge>
                )}
              </div>
              {lead.nextActionDate && (
                <div className="text-xs text-muted-foreground">
                  {format(lead.nextActionDate, "dd/MM/yyyy", { locale: ptBR })}
                </div>
              )}
              {lead.internalResponsible && (
                <div className="text-xs text-muted-foreground mt-0.5">
                  {lead.internalResponsible}
                </div>
              )}
            </TableCell>
            <TableCell>
              <PriorityBadge priority={lead.priority} />
            </TableCell>
            <TableCell>
              <LeadQuickActions
                leadId={lead._id}
                whatsapp={lead.whatsapp}
                compact
                onRegisterConversation={() => onRegisterConversation(lead._id)}
                onUpdateStatus={(s) => onQuickStatus(lead._id, s)}
                onSetNextAction={() => onSetNextAction(lead._id)}
              />
            </TableCell>
          </TableRow>
        ))}
      </TableBody>
    </Table>
  );
}

