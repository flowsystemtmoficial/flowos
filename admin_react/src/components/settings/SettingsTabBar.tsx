import { Bell, Link2, ShieldCheck, User, UserCog } from "lucide-react";
import { CardIconTabs, type CardIconTabItem } from "@/components/ui/CardIconTabs";
import { SETTINGS_ROUTES, type SettingsTab } from "@/lib/settingsRoutes";

const SETTINGS_TABS: CardIconTabItem<SettingsTab>[] = [
  {
    id: "perfil",
    label: "Perfil",
    shortLabel: "Perfil",
    href: SETTINGS_ROUTES.perfil,
    icon: User,
    accent: "orange",
  },
  {
    id: "seguranca",
    label: "Segurança",
    shortLabel: "Segur.",
    href: SETTINGS_ROUTES.seguranca,
    icon: ShieldCheck,
    accent: "blue",
  },
  {
    id: "notificacoes",
    label: "Notificações",
    shortLabel: "Notif.",
    href: SETTINGS_ROUTES.notificacoes,
    icon: Bell,
    accent: "yellow",
  },
  {
    id: "dominio",
    label: "Domínio",
    shortLabel: "Domín.",
    href: SETTINGS_ROUTES.dominio,
    icon: Link2,
    accent: "violet",
  },
];

const ADMINS_TAB: CardIconTabItem<"admins"> = {
  id: "admins",
  label: "Administradores",
  shortLabel: "Admins",
  href: SETTINGS_ROUTES.adminsInMembros,
  icon: UserCog,
  accent: "green",
};

type SettingsTabBarProps = {
  activeTab: SettingsTab;
  isAdmin: boolean;
};

export function SettingsTabBar({ activeTab, isAdmin }: SettingsTabBarProps) {
  const visibleTabs = isAdmin ? SETTINGS_TABS : SETTINGS_TABS.filter((tab) => tab.id !== "dominio");

  const items: CardIconTabItem<string>[] = [...visibleTabs, ...(isAdmin ? [ADMINS_TAB] : [])];

  const layout = items.length >= 5 ? "scroll" : "grid";
  const cols = items.length === 3 ? 3 : items.length === 4 ? 4 : undefined;

  return (
    <CardIconTabs
      items={items}
      activeId={activeTab}
      layout={layout}
      cols={cols}
      ariaLabel="Navegar configurações"
    />
  );
}
