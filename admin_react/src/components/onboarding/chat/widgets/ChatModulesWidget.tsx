import { Award, CalendarDays, Globe, ShoppingBag } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Switch } from "@/components/ui/switch";
import type { ModulePrefs } from "../types";

interface ModuleOption {
  key: keyof ModulePrefs;
  label: string;
  description: string;
  icon: typeof Globe;
}

const MODULE_OPTIONS: ModuleOption[] = [
  {
    key: "storeEnabled",
    label: "Loja",
    description: "Produtos, pedidos e checkout público.",
    icon: ShoppingBag,
  },
  {
    key: "siteEnabled",
    label: "Site",
    description: "Página pública do Unidade e editor visual.",
    icon: Globe,
  },
  {
    key: "sponsorsEnabled",
    label: "Patrocinadores",
    description: "Gestão de patrocinadores e planos de apoio.",
    icon: Award,
  },
  {
    key: "eventsEnabled",
    label: "Eventos",
    description: "Graduações, torneios, inscrições e check-in.",
    icon: CalendarDays,
  },
];

interface ChatModulesWidgetProps {
  prefs: ModulePrefs;
  onPrefsChange: (prefs: ModulePrefs) => void;
  onConfirm: () => void;
  busy?: boolean;
}

export function ChatModulesWidget({
  prefs,
  onPrefsChange,
  onConfirm,
  busy,
}: ChatModulesWidgetProps) {
  return (
    <div className="space-y-3">
      {MODULE_OPTIONS.map((option) => {
        const Icon = option.icon;
        return (
          <div
            key={option.key}
            className="flex items-start justify-between gap-3 rounded-2xl border border-white/10 bg-black/20 p-4"
          >
            <div className="min-w-0 space-y-1">
              <div className="flex items-center gap-2">
                <Icon className="h-4 w-4 shrink-0 text-orange-500" />
                <span className="text-sm font-semibold text-white">{option.label}</span>
              </div>
              <p className="text-xs leading-relaxed text-muted-foreground">{option.description}</p>
            </div>
            <Switch
              className="shrink-0 data-[state=checked]:bg-orange-500"
              checked={prefs[option.key]}
              onCheckedChange={(checked) => onPrefsChange({ ...prefs, [option.key]: checked })}
            />
          </div>
        );
      })}
      <Button
        type="button"
        onClick={onConfirm}
        disabled={busy}
        className="w-full rounded-full bg-orange-500 hover:bg-orange-600"
      >
        Continuar
      </Button>
    </div>
  );
}
