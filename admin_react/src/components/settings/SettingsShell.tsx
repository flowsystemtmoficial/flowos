import type { ReactNode } from "react";
import { Link, Redirect } from "wouter";
import { motion } from "framer-motion";
import {
  Bell,
  Building2,
  Fingerprint,
  Link2,
  Settings,
  ShieldCheck,
  User,
  UserCog,
} from "lucide-react";
import { cn } from "@/lib/utils";
import { Badge } from "@/components/ui/badge";
import { Skeleton } from "@/components/ui/skeleton";
import { SETTINGS_ROUTES, type SettingsTab } from "@/lib/settingsRoutes";
import { useSettingsOverview } from "@/components/settings/useSettingsOverview";
import { SettingsAccountActions } from "@/components/settings/SettingsAccountActions";
import { SettingsTabBar } from "@/components/settings/SettingsTabBar";
import { ModuleShell } from "@/components/layout/ModuleShell";
import { moduleTabSpring } from "@/lib/motion";

interface SettingsShellProps {
  activeTab: SettingsTab;
  children: ReactNode;
}

type TabConfig = {
  id: SettingsTab;
  label: string;
  shortLabel: string;
  href: string;
  icon: typeof User;
  description: string;
  adminOnly?: boolean;
};

const ALL_TABS: TabConfig[] = [
  {
    id: "perfil",
    label: "Perfil",
    shortLabel: "Perfil",
    href: SETTINGS_ROUTES.perfil,
    icon: User,
    description: "Dados pessoais e identidade do Unidade",
  },
  {
    id: "seguranca",
    label: "Segurança",
    shortLabel: "Segur.",
    href: SETTINGS_ROUTES.seguranca,
    icon: ShieldCheck,
    description: "Senha e biometria facial",
  },
  {
    id: "notificacoes",
    label: "Notificações",
    shortLabel: "Notif.",
    href: SETTINGS_ROUTES.notificacoes,
    icon: Bell,
    description: "Alertas push e canais da academia",
  },
  {
    id: "dominio",
    label: "Domínio",
    shortLabel: "Domín.",
    href: SETTINGS_ROUTES.dominio,
    icon: Link2,
    description: "Presença online e endereço web",
    adminOnly: true,
  },
];

const ADMIN_MEMBERS_LINK = {
  label: "Administradores",
  shortLabel: "Admins",
  href: SETTINGS_ROUTES.adminsInMembros,
  icon: UserCog,
  description: "Quem tem acesso ao painel da academia",
} as const;

const TAB_HEADERS: Record<SettingsTab, { title: string; description: string }> = {
  perfil: {
    title: "Meu perfil",
    description: "Gerencie seus dados pessoais e as informações do seu centro de treinamento.",
  },
  seguranca: {
    title: "Segurança",
    description: "Altere sua senha de acesso e gerencie a biometria facial do Unidade.",
  },
  notificacoes: {
    title: "Notificações",
    description: "Configure como você deseja receber alertas e avisos importantes.",
  },
  dominio: {
    title: "Domínio e presença online",
    description:
      "Configure o endereço da sua academia na internet: subdomínio gratuito ou domínio próprio.",
  },
};

function getTabStatusBadge(
  tabId: SettingsTab,
  overview: ReturnType<typeof useSettingsOverview>,
): ReactNode {
  switch (tabId) {
    case "seguranca":
      if (overview.hasFaceId && overview.facialEnabled) {
        return (
          <Badge className="text-[9px] py-0 px-1.5 bg-emerald-500/10 text-emerald-400 border-emerald-500/25">
            Face ID
          </Badge>
        );
      }
      return null;
    case "notificacoes":
      if (overview.isAdmin && overview.activeNotificationChannels > 0) {
        return (
          <Badge
            variant="outline"
            className="text-[9px] py-0 px-1.5 border-orange-500/25 text-orange-400"
          >
            {overview.activeNotificationChannels} ativo
            {overview.activeNotificationChannels !== 1 ? "s" : ""}
          </Badge>
        );
      }
      return null;
    case "dominio":
      if (overview.domainStatus === "active") {
        return (
          <Badge className="text-[9px] py-0 px-1.5 bg-emerald-500/10 text-emerald-400 border-emerald-500/25">
            Ativo
          </Badge>
        );
      }
      if (overview.domainStatus === "pending") {
        return (
          <Badge
            variant="outline"
            className="text-[9px] py-0 px-1.5 border-amber-500/30 text-amber-400"
          >
            Pendente
          </Badge>
        );
      }
      return (
        <Badge
          variant="outline"
          className="text-[9px] py-0 px-1.5 border-card-border text-muted-foreground"
        >
          Configurar
        </Badge>
      );
    default:
      return null;
  }
}

function UserAvatar({ name, logoUrl }: { name?: string; logoUrl?: string }) {
  const initials = (name ?? "?")
    .split(" ")
    .filter(Boolean)
    .slice(0, 2)
    .map((part) => part[0]?.toUpperCase() ?? "")
    .join("");

  if (logoUrl) {
    return <img src={logoUrl} alt={name ?? "Avatar"} className="w-full h-full object-cover" />;
  }

  return <span className="text-lg font-bold text-orange-400">{initials || "?"}</span>;
}

function NavRailItem({
  tab,
  active,
  overview,
}: {
  tab: TabConfig;
  active: boolean;
  overview: ReturnType<typeof useSettingsOverview>;
}) {
  const Icon = tab.icon;
  const statusBadge = getTabStatusBadge(tab.id, overview);

  return (
    <Link href={tab.href}>
      <div
        className={cn(
          "relative flex items-start gap-3 rounded-xl border p-3 transition-all duration-300 cursor-pointer group",
          active
            ? "bg-orange-500/10 border-orange-500/40 shadow-[0_0_20px_-6px_rgba(249,115,22,0.4)]"
            : "bg-card/40 border-card-border hover:bg-card/70 hover:border-primary/20",
        )}
      >
        {active && (
          <motion.div
            layoutId="settings-active-rail"
            className="absolute left-0 top-2 bottom-2 w-1 rounded-full bg-orange-500"
            transition={moduleTabSpring}
          />
        )}
        <div
          className={cn(
            "p-2 rounded-lg border shrink-0 transition-colors",
            active
              ? "icon-gradient-orange border-orange-500/30"
              : "bg-muted/20 border-card-border group-hover:border-orange-500/20",
          )}
        >
          <Icon
            className={cn(
              "w-4 h-4",
              active ? "text-orange-500" : "text-muted-foreground group-hover:text-orange-400",
            )}
          />
        </div>
        <div className="min-w-0 flex-1 space-y-0.5">
          <div className="flex items-center justify-between gap-2">
            <p
              className={cn(
                "text-sm font-semibold truncate",
                active ? "text-foreground" : "text-muted-foreground group-hover:text-foreground",
              )}
            >
              {tab.label}
            </p>
            {statusBadge}
          </div>
          <p className="text-[11px] text-muted-foreground leading-snug line-clamp-2">
            {tab.description}
          </p>
        </div>
      </div>
    </Link>
  );
}

export function SettingsShell({ activeTab, children }: SettingsShellProps) {
  const overview = useSettingsOverview();
  const { user, myCT, isAdmin, roleLabel, memberSince } = overview;

  const visibleTabs = ALL_TABS.filter((tab) => !tab.adminOnly || isAdmin);

  if (activeTab === "dominio" && !isAdmin) {
    return <Redirect to={SETTINGS_ROUTES.perfil} />;
  }

  const header = TAB_HEADERS[activeTab];
  const activeTabConfig = ALL_TABS.find((t) => t.id === activeTab)!;
  const avatarUrl = isAdmin ? myCT?.logo : undefined;

  const heroBanner = (
    <div className="relative overflow-hidden rounded-2xl border border-card-border bg-card/40 backdrop-blur-sm mb-5 md:mb-6">
      <div className="absolute inset-0 bg-gradient-to-br from-orange-500/8 via-transparent to-orange-600/5 pointer-events-none" />
      <div className="absolute -top-12 -right-12 w-48 h-48 rounded-full bg-orange-500/10 blur-3xl pointer-events-none" />
      <div className="relative p-4 md:p-6 flex flex-col sm:flex-row sm:items-center gap-4">
        <div className="flex items-center gap-4 min-w-0">
          <div className="w-14 h-14 md:w-16 md:h-16 rounded-full border-2 border-orange-500/30 ring-4 ring-orange-500/10 overflow-hidden bg-muted/30 flex items-center justify-center shrink-0">
            <UserAvatar name={user?.name} logoUrl={avatarUrl} />
          </div>
          <div className="min-w-0 space-y-1">
            <h1 className="text-lg md:text-xl font-bold text-foreground truncate">
              {user?.name ?? "Configurações"}
            </h1>
            <p className="text-xs md:text-sm text-muted-foreground truncate">{user?.email}</p>
            <div className="flex flex-wrap items-center gap-1.5 pt-0.5">
              <Badge
                variant="outline"
                className="text-[10px] bg-orange-500/10 border-orange-500/25 text-orange-400 font-bold uppercase"
              >
                {roleLabel}
              </Badge>
              {isAdmin && myCT?.name && (
                <Badge variant="outline" className="text-[10px] border-card-border gap-1">
                  <Building2 className="w-2.5 h-2.5 text-orange-500" />
                  <span className="truncate max-w-[140px]">{myCT.name}</span>
                </Badge>
              )}
              {overview.hasFaceId && overview.facialEnabled && (
                <Badge className="text-[10px] bg-emerald-500/10 text-emerald-400 border-emerald-500/25 gap-1">
                  <Fingerprint className="w-2.5 h-2.5" />
                  Face ID
                </Badge>
              )}
            </div>
          </div>
        </div>
        {memberSince && (
          <div className="sm:ml-auto text-left sm:text-right shrink-0">
            <p className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground">
              Membro desde
            </p>
            <p className="text-sm font-semibold text-foreground">{memberSince}</p>
          </div>
        )}
      </div>
      <div className="md:hidden -mx-4 px-4 py-2 border-b border-card-border/60">
        <SettingsTabBar activeTab={activeTab} isAdmin={isAdmin} />
      </div>
    </div>
  );

  const desktopRail = (
    <nav className="hidden md:flex flex-col gap-2 w-[260px] shrink-0 sticky top-4 self-start">
      <div className="flex items-center gap-2 px-1 pb-2">
        <Settings className="w-4 h-4 text-orange-500" />
        <span className="text-xs font-black uppercase tracking-wider text-muted-foreground">
          Configurações
        </span>
      </div>
      {visibleTabs.map((tab) => (
        <NavRailItem key={tab.id} tab={tab} active={activeTab === tab.id} overview={overview} />
      ))}
      {isAdmin && (
        <Link href={ADMIN_MEMBERS_LINK.href}>
          <div className="relative flex items-start gap-3 rounded-xl border p-3 transition-all duration-300 cursor-pointer group bg-card/40 border-card-border hover:bg-card/70 hover:border-primary/20">
            <div className="p-2 rounded-lg border shrink-0 bg-muted/20 border-card-border group-hover:border-orange-500/20">
              <UserCog className="w-4 h-4 text-muted-foreground group-hover:text-orange-400" />
            </div>
            <div className="min-w-0 flex-1 space-y-0.5">
              <div className="flex items-center justify-between gap-2">
                <p className="text-sm font-semibold truncate text-muted-foreground group-hover:text-foreground">
                  {ADMIN_MEMBERS_LINK.label}
                </p>
                {overview.pendingAdminInvites > 0 ? (
                  <Badge className="text-[9px] py-0 px-1.5 bg-amber-500/15 text-amber-400 border-amber-500/30">
                    {overview.pendingAdminInvites} pendente
                    {overview.pendingAdminInvites !== 1 ? "s" : ""}
                  </Badge>
                ) : overview.adminCount > 0 ? (
                  <Badge
                    variant="outline"
                    className="text-[9px] py-0 px-1.5 border-card-border text-muted-foreground"
                  >
                    {overview.adminCount} admin{overview.adminCount !== 1 ? "s" : ""}
                  </Badge>
                ) : null}
              </div>
              <p className="text-[11px] text-muted-foreground leading-snug line-clamp-2">
                {ADMIN_MEMBERS_LINK.description}
              </p>
            </div>
          </div>
        </Link>
      )}
    </nav>
  );

  return (
    <ModuleShell
      title="Configurações"
      icon={Settings}
      subtitle={
        myCT ? (
          <>
            Conta e preferências de{" "}
            <span className="font-semibold text-foreground">{myCT.name}</span> — perfil, segurança e
            presença online.
          </>
        ) : (
          "Perfil, segurança e presença online."
        )
      }
      hideHeaderOnMobile
      className="[&_h1]:text-lg md:[&_h1]:text-2xl [&_h1]:gap-2"
      activeTab={activeTab}
      headerBanner={heroBanner}
      sidebar={desktopRail}
      contentHeader={{
        title: header.title,
        description: header.description,
        icon: activeTabConfig.icon,
      }}
      isLoading={overview.isLoading}
      loadingFallback={
        <div className="space-y-4">
          <Skeleton className="h-32 w-full rounded-2xl" />
          <Skeleton className="h-48 w-full rounded-2xl" />
        </div>
      }
      footer={<SettingsAccountActions />}
    >
      {children}
    </ModuleShell>
  );
}
