import { useState } from "react";
import { Link } from "wouter";
import {
  AlertCircle,
  Zap,
  CreditCard,
  Rocket,
  CalendarDays,
  PartyPopper,
  ArrowUpRight,
  ChevronDown,
  Clock,
  CheckCircle2,
} from "lucide-react";
import type { ActionInboxItem } from "@/lib/homeDisplay";
import { cn } from "@/lib/utils";
import { StaggerItem } from "@/components/motion";
import { Skeleton } from "@/components/ui/skeleton";
import { Button } from "@/components/ui/button";
import { FINANCE_ROUTES } from "@/lib/financeRoutes";
import { HomeSection, HomeSectionLabel } from "./HomeSection";
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from "@/components/ui/collapsible";
import { HomeInboxPanel } from "./panels/HomeInboxPanel";

const TONE_STYLES: Record<
  ActionInboxItem["tone"],
  { border: string; bg: string; icon: typeof AlertCircle; iconColor: string }
> = {
  danger: {
    border: "border-red-500/30",
    bg: "bg-linear-to-br from-red-500/10 to-transparent",
    icon: AlertCircle,
    iconColor: "text-red-500",
  },
  warning: {
    border: "border-amber-500/30",
    bg: "bg-linear-to-br from-amber-500/10 to-transparent",
    icon: Zap,
    iconColor: "text-amber-500",
  },
  info: {
    border: "border-blue-500/30",
    bg: "bg-linear-to-br from-blue-500/10 to-transparent",
    icon: CalendarDays,
    iconColor: "text-blue-400",
  },
  success: {
    border: "border-emerald-500/30",
    bg: "bg-linear-to-br from-emerald-500/10 to-transparent",
    icon: PartyPopper,
    iconColor: "text-emerald-500",
  },
};

function iconForId(id: string) {
  if (id === "late") return AlertCircle;
  if (id === "pending") return Clock;
  if (id === "mp") return CreditCard;
  if (id === "onboarding") return Rocket;
  if (id === "event") return CalendarDays;
  return PartyPopper;
}

type HomeActionInboxProps = {
  items: ActionInboxItem[];
  loading?: boolean;
  variant?: "default" | "embedded";
};

function EmbeddedInboxHeader() {
  return (
    <div className="mb-3 space-y-0.5">
      <HomeSectionLabel>Caixa de ação</HomeSectionLabel>
      <p className="text-xs text-muted-foreground">O que precisa da sua atenção agora</p>
    </div>
  );
}

function InboxCardContent({
  item,
  isOpen,
  isLink,
}: {
  item: ActionInboxItem;
  isOpen?: boolean;
  isLink?: boolean;
}) {
  const style = TONE_STYLES[item.tone];
  const Icon = iconForId(item.id);

  return (
    <div
      className={cn(
        "h-full rounded-2xl border p-4 shadow-card card-hover-glow transition-all flex flex-col",
        style.border,
        style.bg,
        isOpen && "ring-1 ring-orange-500/30",
      )}
    >
      <div className="flex items-start gap-3">
        <div className="w-10 h-10 rounded-xl bg-card/80 border border-card-border flex items-center justify-center shrink-0">
          <Icon className={cn("w-5 h-5", style.iconColor)} />
        </div>
        <div className="min-w-0 flex-1">
          <p
            className={cn(
              "text-sm font-black text-foreground transition-colors",
              (isLink || isOpen !== undefined) && "group-hover:text-orange-400",
            )}
          >
            {item.title}
          </p>
          <p className="text-xs text-muted-foreground mt-1 line-clamp-2">{item.description}</p>
        </div>
        {isLink ? (
          <ArrowUpRight className="w-4 h-4 text-muted-foreground group-hover:text-orange-500 shrink-0 transition-colors" />
        ) : (
          <ChevronDown
            className={cn(
              "w-4 h-4 text-muted-foreground shrink-0 transition-transform duration-200",
              isOpen && "rotate-180 text-orange-500",
            )}
          />
        )}
      </div>
    </div>
  );
}

export function HomeActionInbox({ items, loading, variant = "default" }: HomeActionInboxProps) {
  const [expandedId, setExpandedId] = useState<string | null>(null);
  const isEmbedded = variant === "embedded";
  const gridClass = isEmbedded ? "grid-cols-1" : "grid-cols-1 sm:grid-cols-2";

  const content = loading ? (
    <div className={cn("grid gap-3", gridClass)}>
      {Array.from({ length: 2 }).map((_, i) => (
        <Skeleton key={i} className="h-24 rounded-2xl" />
      ))}
    </div>
  ) : items.length === 0 ? (
    <div className="rounded-2xl border border-dashed border-card-border bg-card/40 p-8 text-center space-y-3">
      <div className="mx-auto w-12 h-12 rounded-xl bg-emerald-500/10 border border-emerald-500/20 flex items-center justify-center">
        <CheckCircle2 className="w-6 h-6 text-emerald-500" />
      </div>
      <div className="space-y-1">
        <p className="text-sm font-bold text-foreground">Tudo em dia</p>
        <p className="text-xs text-muted-foreground max-w-sm mx-auto">
          Nenhuma pendência urgente no momento. Continue acompanhando o financeiro e os membros.
        </p>
      </div>
      <Button asChild variant="outline" size="sm" className="border-orange-500/30 text-orange-400">
        <Link href={FINANCE_ROUTES.relatorio}>Ver financeiro</Link>
      </Button>
    </div>
  ) : (
    <div className={cn("grid gap-3", gridClass)}>
      {items.map((item, index) => {
        const isAccordion = item.behavior === "accordion";
        const isOpen = expandedId === item.id;

        if (isAccordion) {
          return (
            <StaggerItem
              key={item.id}
              index={index}
              step={0.06}
              className="col-span-full touch-scroll-y"
            >
              <Collapsible
                open={isOpen}
                onOpenChange={(open) => setExpandedId(open ? item.id : null)}
              >
                <CollapsibleTrigger asChild>
                  <button type="button" className="block w-full text-left group touch-scroll-y">
                    <InboxCardContent item={item} isOpen={isOpen} />
                  </button>
                </CollapsibleTrigger>
                <CollapsibleContent>{isOpen && <HomeInboxPanel id={item.id} />}</CollapsibleContent>
              </Collapsible>
            </StaggerItem>
          );
        }

        return (
          <StaggerItem key={item.id} index={index} step={0.06} className="touch-scroll-y">
            <Link href={item.href ?? "#"} className="block h-full group touch-scroll-y">
              <InboxCardContent item={item} isLink />
            </Link>
          </StaggerItem>
        );
      })}
    </div>
  );

  if (isEmbedded) {
    return (
      <div>
        <EmbeddedInboxHeader />
        {content}
      </div>
    );
  }

  return (
    <HomeSection
      title="Caixa de ação"
      description="O que precisa da sua atenção agora"
      icon={Zap}
      iconClassName="bg-red-500/10 border-red-500/20 text-red-500"
    >
      {content}
    </HomeSection>
  );
}
