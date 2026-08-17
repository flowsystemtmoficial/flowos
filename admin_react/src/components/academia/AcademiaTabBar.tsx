import { LayoutGrid, Layers, Tag } from "lucide-react";
import { CardIconTabs, type CardIconTabItem } from "@/components/ui/CardIconTabs";
import { ACADEMIA_ROUTES, type AcademiaTab } from "@/lib/academiaRoutes";

const TABS: CardIconTabItem<AcademiaTab>[] = [
  {
    id: "overview",
    label: "Visão Geral",
    shortLabel: "Geral",
    href: ACADEMIA_ROUTES.base,
    icon: LayoutGrid,
    accent: "orange",
  },
  {
    id: "turmas",
    label: "Turmas",
    shortLabel: "Turmas",
    href: ACADEMIA_ROUTES.turmas,
    icon: Tag,
    accent: "blue",
  },
  {
    id: "modalidades",
    label: "Modalidades",
    shortLabel: "Mod.",
    href: ACADEMIA_ROUTES.modalidades,
    icon: Layers,
    accent: "violet",
  },
];

interface AcademiaTabBarProps {
  activeTab: AcademiaTab;
}

export function AcademiaTabBar({ activeTab }: AcademiaTabBarProps) {
  return (
    <div className="px-4 md:px-0 py-2 border-b border-card-border/60">
      <CardIconTabs
        items={TABS}
        activeId={activeTab}
        cols={3}
        ariaLabel="Navegar seções da academia"
      />
    </div>
  );
}
