import { cn } from "@/lib/utils";
import type { MensalidadesTab } from "@/lib/studentDebits";

const TABS: { id: MensalidadesTab; label: string }[] = [
  { id: "all", label: "Todos" },
  { id: "overdue", label: "Atrasados" },
  { id: "upcoming", label: "Próximos" },
];

type Props = {
  activeTab: MensalidadesTab;
  onTabChange: (tab: MensalidadesTab) => void;
};

export function MensalidadesTabs({ activeTab, onTabChange }: Props) {
  return (
    <div className="flex gap-2 overflow-x-auto pb-1 scrollbar-none">
      {TABS.map((tab) => (
        <button
          key={tab.id}
          type="button"
          onClick={() => onTabChange(tab.id)}
          className={cn(
            "shrink-0 rounded-full px-4 py-2 text-sm font-semibold transition-colors",
            activeTab === tab.id
              ? "bg-orange-500 text-white"
              : "bg-muted/50 text-muted-foreground hover:bg-muted",
          )}
        >
          {tab.label}
        </button>
      ))}
    </div>
  );
}
