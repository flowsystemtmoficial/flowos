import { BarChart3, Bell, CreditCard, Landmark, Ticket } from "lucide-react";
import { CardIconTabs, type CardIconTabItem } from "@/components/ui/CardIconTabs";
import { FINANCE_ROUTES, type FinanceTab } from "@/lib/financeRoutes";

const TABS: CardIconTabItem<FinanceTab>[] = [
  {
    id: "relatorio",
    label: "Relatório",
    shortLabel: "Relat.",
    href: FINANCE_ROUTES.relatorio,
    icon: BarChart3,
    accent: "orange",
  },
  {
    id: "inadimplentes",
    label: "Inadimplentes",
    shortLabel: "Inad.",
    href: FINANCE_ROUTES.inadimplentes,
    icon: Bell,
    accent: "red",
  },
  {
    id: "banco",
    label: "Banco",
    shortLabel: "Banco",
    href: FINANCE_ROUTES.banco,
    icon: Landmark,
    accent: "blue",
  },
  {
    id: "planos",
    label: "Planos",
    shortLabel: "Planos",
    href: FINANCE_ROUTES.planos,
    icon: CreditCard,
    accent: "yellow",
  },
  {
    id: "cupons",
    label: "Cupons",
    shortLabel: "Cupons",
    href: FINANCE_ROUTES.cupons,
    icon: Ticket,
    accent: "violet",
  },
];

interface FinanceTabBarProps {
  activeTab: FinanceTab;
}

export function FinanceTabBar({ activeTab }: FinanceTabBarProps) {
  return (
    <div className="px-4 md:px-0 py-2 border-b border-card-border/60 -mx-4 md:mx-0">
      <CardIconTabs
        items={TABS}
        activeId={activeTab}
        layout="scroll"
        ariaLabel="Navegar seções financeiras"
      />
    </div>
  );
}
