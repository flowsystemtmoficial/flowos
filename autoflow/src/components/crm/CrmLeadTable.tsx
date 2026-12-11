import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { useLocation } from "wouter";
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
import {
  formatNextActionLabel,
  VALIDATION_LEVEL_LABELS,
} from "@/lib/crm/constants";
import { LeadQuickActions } from "./LeadQuickActions";
import { adminPath } from "@/lib/urls";
import type { Doc, Id } from "@convex/_generated/dataModel";

type Props = {
  leads: Doc<"crmLeads">[];
  onQuickStatus: (id: Id<"crmLeads">, status: string) => void;
  onSetNextAction: (id: Id<"crmLeads">) => void;
  onRegisterConversation: (id: Id<"crmLeads">) => void;
};

export function CrmLeadTable({
  leads,
  onQuickStatus,
  onSetNextAction,
  onRegisterConversation,
}: Props) {
  const [, setLocation] = useLocation();

  return (
    <Table>
      <TableHeader>
        <TableRow>
          <TableHead>CT</TableHead>
          <TableHead>Status</TableHead>
          <TableHead>Próxima ação</TableHead>
          <TableHead>Contato</TableHead>
          <TableHead>Prioridade</TableHead>
          <TableHead>Nível</TableHead>
          <TableHead>Último contato</TableHead>
          <TableHead>Cidade</TableHead>
          <TableHead>Modalidade</TableHead>
          <TableHead>Alunos est.</TableHead>
          <TableHead>Ações</TableHead>
        </TableRow>
      </TableHeader>
      <TableBody>
        {leads.map((lead) => (
          <TableRow key={lead._id}>
            <TableCell>
              <button
                type="button"
                className="font-medium hover:underline text-left"
                onClick={() => setLocation(adminPath(`/crm/leads/${lead._id}`))}
              >
                {lead.name}
              </button>
            </TableCell>
            <TableCell>
              <StatusBadge status={lead.status} />
            </TableCell>
            <TableCell>
              <div className="text-sm">{formatNextActionLabel(lead.nextAction)}</div>
              {lead.nextActionDate && (
                <div className="text-xs text-muted-foreground">
                  {format(lead.nextActionDate, "dd/MM/yy", { locale: ptBR })}
                </div>
              )}
            </TableCell>
            <TableCell className="text-sm">{lead.whatsapp || "—"}</TableCell>
            <TableCell>
              <PriorityBadge priority={lead.priority} />
            </TableCell>
            <TableCell>
              <span className="text-sm">
                {lead.validationLevel ?? 0} —{" "}
                {VALIDATION_LEVEL_LABELS[lead.validationLevel ?? 0] ?? ""}
              </span>
            </TableCell>
            <TableCell className="text-sm">
              {lead.lastContactAt
                ? format(lead.lastContactAt, "dd/MM/yy", { locale: ptBR })
                : "—"}
            </TableCell>
            <TableCell>{lead.city}</TableCell>
            <TableCell>
              {lead.mainModality ?? lead.modalities?.join(", ") ?? "—"}
            </TableCell>
            <TableCell>{lead.estimatedStudents ?? "—"}</TableCell>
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

