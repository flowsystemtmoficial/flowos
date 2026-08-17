import type { ReactNode } from "react";
import {
  AlertTriangle,
  Award,
  CreditCard,
  ExternalLink,
  Globe,
  Image,
  LayoutGrid,
  Megaphone,
  Monitor,
  PlayCircle,
  ReceiptText,
  Star,
  Wallet,
} from "lucide-react";
import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { MARKETING_ROUTES, type MarketingTab } from "@/lib/marketingRoutes";
import { useMarketingOverview } from "@/components/marketing/useMarketingOverview";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { buildRegistrationUrl } from "@/lib/domain";
import { getCtPublicOrigin } from "@/lib/ct-domain";
import { ModuleShell } from "@/components/layout/ModuleShell";

interface MarketingShellProps {
  activeTab: MarketingTab;
  children: ReactNode;
  siteEnabled: boolean;
  sponsorsEnabled: boolean;
}

type TabDef = {
  id: MarketingTab;
  label: string;
  shortLabel: string;
  href: string;
  icon: typeof Megaphone;
  activeClass: string;
  group: "core" | "site" | "sponsor";
};

const ALL_TABS: TabDef[] = [
  {
    id: "overview",
    label: "Visão Geral",
    shortLabel: "Geral",
    href: MARKETING_ROUTES.base,
    icon: LayoutGrid,
    activeClass: "bg-orange-500/15 text-orange-400 border-orange-500/30",
    group: "core",
  },
  {
    id: "site",
    label: "Site",
    shortLabel: "Site",
    href: MARKETING_ROUTES.site,
    icon: Globe,
    activeClass: "bg-orange-500/15 text-orange-400 border-orange-500/30",
    group: "site",
  },
  {
    id: "resultados",
    label: "Resultados",
    shortLabel: "Res.",
    href: MARKETING_ROUTES.resultados,
    icon: Image,
    activeClass: "bg-violet-500/15 text-violet-400 border-violet-500/30",
    group: "site",
  },
  {
    id: "depoimentos",
    label: "Depoimentos",
    shortLabel: "Dep.",
    href: MARKETING_ROUTES.depoimentos,
    icon: Star,
    activeClass: "bg-amber-500/15 text-amber-400 border-amber-500/30",
    group: "site",
  },
  {
    id: "tutoriais",
    label: "Tutoriais",
    shortLabel: "Tut.",
    href: MARKETING_ROUTES.tutoriais,
    icon: PlayCircle,
    activeClass: "bg-blue-500/15 text-blue-400 border-blue-500/30",
    group: "site",
  },
  {
    id: "patrocinadores",
    label: "Patrocinadores",
    shortLabel: "Pat.",
    href: MARKETING_ROUTES.patrocinadores,
    icon: Award,
    activeClass: "bg-emerald-500/15 text-emerald-400 border-emerald-500/30",
    group: "sponsor",
  },
  {
    id: "planos",
    label: "Planos de apoio",
    shortLabel: "Planos",
    href: MARKETING_ROUTES.planos,
    icon: CreditCard,
    activeClass: "bg-cyan-500/15 text-cyan-400 border-cyan-500/30",
    group: "sponsor",
  },
  {
    id: "pagamentos",
    label: "Pagamentos",
    shortLabel: "Pagos.",
    href: MARKETING_ROUTES.pagamentos,
    icon: Wallet,
    activeClass: "bg-green-500/15 text-green-400 border-green-500/30",
    group: "sponsor",
  },
];

function getVisibleTabs(siteEnabled: boolean, sponsorsEnabled: boolean): TabDef[] {
  return ALL_TABS.filter((tab) => {
    if (tab.group === "core") return true;
    if (tab.group === "site") return siteEnabled;
    if (tab.group === "sponsor") return sponsorsEnabled;
    return false;
  });
}

export function MarketingShell({
  activeTab,
  children,
  siteEnabled,
  sponsorsEnabled,
}: MarketingShellProps) {
  const { token } = useAuth();
  const { myCT } = useCt();
  const overview = useMarketingOverview(
    token,
    activeTab === "overview" ? "depoimentos" : activeTab,
  );
  const tabs = getVisibleTabs(siteEnabled, sponsorsEnabled);

  const publicSiteUrl = myCT?.subdomain ? buildRegistrationUrl("/", myCT.subdomain) : "/";
  const telaoUrl = myCT
    ? `${getCtPublicOrigin(myCT)}/telao-patrocinadores`
    : "/telao-patrocinadores";

  return (
    <ModuleShell
      title="Centro de Marketing"
      icon={Megaphone}
      subtitle={
        myCT ? (
          <>
            Presença digital de <span className="font-semibold text-foreground">{myCT.name}</span> —
            site, conteúdo e patrocínios em um só lugar.
          </>
        ) : (
          "Site, conteúdo e patrocínios em um só lugar."
        )
      }
      alert={
        !overview.isLoading && overview.stats.pendingTestimonials > 0 ? (
          <p className="text-xs font-bold flex items-center gap-1 text-amber-400">
            <AlertTriangle className="w-3.5 h-3.5" />
            {overview.stats.pendingTestimonials} depoimento
            {overview.stats.pendingTestimonials !== 1 ? "s" : ""} aguardando moderação
          </p>
        ) : undefined
      }
      headerActions={
        <div className="hidden md:flex items-center gap-2 shrink-0 overflow-x-auto scrollbar-none -mr-1 pr-1">
          {siteEnabled && (
            <Button
              type="button"
              variant="outline"
              size="icon"
              className={cn(
                "shrink-0 border-orange-500/30 text-orange-400 hover:bg-orange-500/10",
                "h-10 w-10 sm:h-10 sm:w-auto sm:px-3",
              )}
              onClick={() => window.open(publicSiteUrl, "_blank", "noopener,noreferrer")}
              title="Ver site público"
            >
              <ExternalLink className="w-4 h-4 sm:mr-1.5" />
              <span className="hidden sm:inline">Ver site</span>
            </Button>
          )}
          {sponsorsEnabled && (
            <>
              <Button
                type="button"
                variant="outline"
                size="icon"
                className="shrink-0 h-10 w-10 sm:w-auto sm:px-3 border-card-border"
                onClick={() => window.open(telaoUrl, "_blank", "noopener,noreferrer")}
                title="Abrir telão"
              >
                <Monitor className="w-4 h-4 sm:mr-1.5" />
                <span className="hidden sm:inline">Telão</span>
              </Button>
            </>
          )}
        </div>
      }
      activeTab={activeTab}
      tabs={tabs}
      tabsLayout="scroll"
      tabLayoutId="marketing-tab"
      compactMobile
      className="[&_h1]:text-lg md:[&_h1]:text-2xl [&_h1]:gap-2"
      tabsClassName="bg-transparent backdrop-blur-none border-transparent md:bg-background/80 md:backdrop-blur-md md:border-card-border/60"
      contentClassName="pb-4 md:pb-0"
    >
      {children}
    </ModuleShell>
  );
}
