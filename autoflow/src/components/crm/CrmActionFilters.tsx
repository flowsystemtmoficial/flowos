import { Label } from "@/components/ui/label";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import {
  CRM_NEXT_ACTIONS,
  CRM_PRIORITIES,
  NEXT_ACTION_LABELS,
  PRIORITY_LABELS,
  type CrmPriority,
} from "@/lib/crm/constants";

export type CrmActionFiltersState = {
  priority: "all" | CrmPriority;
  nextAction: string;
  internalResponsible: string;
};

export const defaultActionFilters: CrmActionFiltersState = {
  priority: "all",
  nextAction: "all",
  internalResponsible: "all",
};

type Props = {
  filters: CrmActionFiltersState;
  onChange: (f: CrmActionFiltersState) => void;
  responsibles: string[];
};

export function CrmActionFilters({
  filters,
  onChange,
  responsibles,
}: Props) {
  const set = (partial: Partial<CrmActionFiltersState>) =>
    onChange({ ...filters, ...partial });

  return (
    <div className="grid gap-3 md:grid-cols-3 p-4 border rounded-lg bg-card">
      <div>
        <Label className="text-xs">Prioridade</Label>
        <Select
          value={filters.priority}
          onValueChange={(v) =>
            set({ priority: v === "all" ? "all" : (v as CrmPriority) })
          }
        >
          <SelectTrigger>
            <SelectValue placeholder="Todas" />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="all">Todas</SelectItem>
            {CRM_PRIORITIES.map((p) => (
              <SelectItem key={p} value={p}>
                {PRIORITY_LABELS[p]}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>
      <div>
        <Label className="text-xs">Tipo de ação</Label>
        <Select
          value={filters.nextAction}
          onValueChange={(v) => set({ nextAction: v })}
        >
          <SelectTrigger>
            <SelectValue placeholder="Todas" />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="all">Todas</SelectItem>
            {CRM_NEXT_ACTIONS.map((a) => (
              <SelectItem key={a} value={a}>
                {NEXT_ACTION_LABELS[a]}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>
      <div>
        <Label className="text-xs">Responsável</Label>
        <Select
          value={filters.internalResponsible}
          onValueChange={(v) => set({ internalResponsible: v })}
        >
          <SelectTrigger>
            <SelectValue placeholder="Todos" />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="all">Todos</SelectItem>
            {responsibles.map((r) => (
              <SelectItem key={r} value={r}>
                {r}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>
    </div>
  );
}
