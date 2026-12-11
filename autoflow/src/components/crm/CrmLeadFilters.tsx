import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Checkbox } from "@/components/ui/checkbox";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import {
  CRM_LEAD_STATUSES,
  CRM_NEXT_ACTIONS,
  CRM_PRIORITIES,
  NEXT_ACTION_LABELS,
  PRIORITY_LABELS,
  STATUS_LABELS,
  type CrmLeadStatus,
  type CrmPriority,
} from "@/lib/crm/constants";

export type CrmLeadFiltersState = {
  search: string;
  status: "all" | CrmLeadStatus;
  priority: "all" | CrmPriority;
  nextAction: string;
  city: string;
  modality: string;
  approachChannel: string;
  validWhatsAppOnly: boolean;
  withoutNextAction: boolean;
  pilotAccepted: boolean;
  configPending: boolean;
  noResponse: boolean;
  hasExistingSystem: boolean;
  minValidationLevel: string;
};

export const defaultFilters: CrmLeadFiltersState = {
  search: "",
  status: "all",
  priority: "all",
  nextAction: "all",
  city: "all",
  modality: "all",
  approachChannel: "all",
  validWhatsAppOnly: false,
  withoutNextAction: false,
  pilotAccepted: false,
  configPending: false,
  noResponse: false,
  hasExistingSystem: false,
  minValidationLevel: "",
};

type Props = {
  filters: CrmLeadFiltersState;
  onChange: (f: CrmLeadFiltersState) => void;
  cities: string[];
  modalities: string[];
};

export function CrmLeadFilters({
  filters,
  onChange,
  cities,
  modalities,
}: Props) {
  const set = (partial: Partial<CrmLeadFiltersState>) =>
    onChange({ ...filters, ...partial });

  return (
    <div className="grid gap-3 md:grid-cols-4 lg:grid-cols-6 p-4 border rounded-lg bg-card">
      <div className="md:col-span-2">
        <Label className="text-xs">Busca</Label>
        <Input
          placeholder="CT, dono, cidade..."
          value={filters.search}
          onChange={(e) => set({ search: e.target.value })}
        />
      </div>
      <div>
        <Label className="text-xs">Status</Label>
        <Select
          value={filters.status}
          onValueChange={(v) =>
            set({ status: v === "all" ? "all" : (v as CrmLeadStatus) })
          }
        >
          <SelectTrigger>
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="all">Todos</SelectItem>
            {CRM_LEAD_STATUSES.map((s) => (
              <SelectItem key={s} value={s}>
                {STATUS_LABELS[s]}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>
      <div>
        <Label className="text-xs">Prioridade</Label>
        <Select
          value={filters.priority}
          onValueChange={(v) =>
            set({ priority: v === "all" ? "all" : (v as CrmPriority) })
          }
        >
          <SelectTrigger>
            <SelectValue />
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
        <Label className="text-xs">Próxima ação</Label>
        <Select
          value={filters.nextAction}
          onValueChange={(v) => set({ nextAction: v })}
        >
          <SelectTrigger>
            <SelectValue />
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
        <Label className="text-xs">Cidade</Label>
        <Select value={filters.city} onValueChange={(v) => set({ city: v })}>
          <SelectTrigger>
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="all">Todas</SelectItem>
            {cities.map((c) => (
              <SelectItem key={c} value={c}>
                {c}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>
      <div>
        <Label className="text-xs">Modalidade</Label>
        <Select
          value={filters.modality}
          onValueChange={(v) => set({ modality: v })}
        >
          <SelectTrigger>
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="all">Todas</SelectItem>
            {modalities.map((m) => (
              <SelectItem key={m} value={m}>
                {m}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>
      <div>
        <Label className="text-xs">Nível mín.</Label>
        <Input
          type="number"
          min={0}
          max={11}
          placeholder="0-11"
          value={filters.minValidationLevel}
          onChange={(e) => set({ minValidationLevel: e.target.value })}
        />
      </div>
      <div className="md:col-span-2 lg:col-span-6 flex flex-wrap gap-4 items-center">
        {(
          [
            ["validWhatsAppOnly", "WhatsApp válido"],
            ["withoutNextAction", "Sem próxima ação"],
            ["pilotAccepted", "Piloto aceito"],
            ["configPending", "Config. pendente"],
            ["noResponse", "Sem resposta"],
            ["hasExistingSystem", "Já possui sistema"],
          ] as const
        ).map(([key, label]) => (
          <label key={key} className="flex items-center gap-2 text-sm">
            <Checkbox
              checked={filters[key]}
              onCheckedChange={(c) => set({ [key]: !!c } as Partial<CrmLeadFiltersState>)}
            />
            {label}
          </label>
        ))}
      </div>
    </div>
  );
}

