import { useLocation } from "wouter";
import { adminPath } from "@/lib/urls";
import { AlertTriangle } from "lucide-react";
import type { Doc } from "@convex/_generated/dataModel";

type AlertCounts = {
  withoutNextAction: number;
  pilotNoConfig: number;
  configuredNoLink: number;
  linkNoStudents: number;
  noResponseStale: number;
  hotNoFollowUp: number;
};

type Props = {
  counts: AlertCounts;
};

const ITEMS: { key: keyof AlertCounts; label: string; filter?: string }[] = [
  { key: "withoutNextAction", label: "Leads sem próxima ação", filter: "noAction=1" },
  { key: "pilotNoConfig", label: "Pilotos aceitos sem configuração", filter: "pilot=1" },
  { key: "configuredNoLink", label: "CTs configurados sem link enviado" },
  { key: "linkNoStudents", label: "Links enviados sem alunos cadastrados" },
  { key: "noResponseStale", label: "Sem resposta há mais de 3 dias", filter: "noResponse=1" },
  { key: "hotNoFollowUp", label: "Leads quentes sem follow-up" },
];

export function CrmAlertList({ counts }: Props) {
  const [, setLocation] = useLocation();
  const active = ITEMS.filter((i) => counts[i.key] > 0);

  if (active.length === 0) return null;

  return (
    <div className="rounded-lg border border-amber-200 bg-amber-50/50 dark:bg-amber-950/20 p-4 space-y-2">
      <div className="flex items-center gap-2 font-medium text-amber-800 dark:text-amber-200">
        <AlertTriangle className="h-4 w-4" />
        Alertas do CRM
      </div>
      <ul className="space-y-1 text-sm">
        {active.map((item) => (
          <li key={item.key}>
            <button
              type="button"
              className="text-left hover:underline text-amber-900 dark:text-amber-100"
              onClick={() =>
                setLocation(
                  item.filter
                    ? adminPath(`/crm/leads?${item.filter}`)
                    : adminPath("/crm/leads"),
                )
              }
            >
              {item.label}: <strong>{counts[item.key]}</strong>
            </button>
          </li>
        ))}
      </ul>
    </div>
  );
}

