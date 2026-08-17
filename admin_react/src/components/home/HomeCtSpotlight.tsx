import { cn } from "@/lib/utils";
import type { ActionInboxItem } from "@/lib/homeDisplay";
import { HomeActionInbox } from "./HomeActionInbox";
import { HomePrimaryActions, type HomePrimaryAction } from "./HomePrimaryActions";
import { HomeHero } from "./HomeHero";
import { HomeActiveStudentsRing } from "./HomeActiveStudentsRing";
import { HomeQuickAccess, type HomeQuickAccessItem } from "./HomeQuickAccess";
import { HomeUpcomingTrainings } from "./HomeUpcomingTrainings";
import type { UpcomingTraining } from "@/lib/homeDisplay";

type HomeCtSpotlightProps = {
  primaryColor?: string;
  quickAccessItems?: HomeQuickAccessItem[];
  upcomingTrainings?: UpcomingTraining[];
  upcomingTrainingsLoading?: boolean;
  actionInboxItems?: ActionInboxItem[];
  actionInboxLoading?: boolean;
  primaryActions?: HomePrimaryAction[];
  greeting?: string;
  userName?: string;
  heroSubtitle?: string;
  motivationLine?: string;
  showAllClearStatus?: boolean;
  activeStudents?: number;
  onTimePercent?: number;
  statsLoading?: boolean;
  className?: string;
};

export function HomeCtSpotlight({
  primaryColor = "#F97316",
  quickAccessItems,
  upcomingTrainings,
  upcomingTrainingsLoading,
  actionInboxItems,
  actionInboxLoading,
  primaryActions,
  greeting,
  userName,
  heroSubtitle,
  motivationLine,
  showAllClearStatus,
  activeStudents,
  onTimePercent,
  statsLoading,
  className,
}: HomeCtSpotlightProps) {
  const showStudentsRing =
    statsLoading || (activeStudents !== undefined && onTimePercent !== undefined);
  const showActionInbox = actionInboxLoading || (actionInboxItems && actionInboxItems.length > 0);

  const showHero = Boolean(greeting && userName);
  const showQuickAccess = quickAccessItems && quickAccessItems.length > 0;
  const showUpcomingTrainings = upcomingTrainingsLoading || upcomingTrainings !== undefined;

  return (
    <div className={cn("flex flex-col gap-5 sm:gap-6 w-full touch-scroll-y", className)}>
      {showHero && (
        <HomeHero
          greeting={greeting!}
          userName={userName!}
          subtitle={heroSubtitle}
          motivationLine={motivationLine}
          showAllClearStatus={showAllClearStatus}
          primaryColor={primaryColor}
          variant="embedded"
          greetingVariant="inline"
        />
      )}

      {showStudentsRing && (
        <HomeActiveStudentsRing
          activeStudents={activeStudents ?? 0}
          onTimePercent={onTimePercent ?? 0}
          loading={statsLoading}
          variant="card"
        />
      )}

      {showQuickAccess && <HomeQuickAccess items={quickAccessItems} />}

      {showUpcomingTrainings && (
        <HomeUpcomingTrainings
          trainings={upcomingTrainings ?? []}
          loading={upcomingTrainingsLoading}
        />
      )}

      {showActionInbox && (
        <HomeActionInbox
          items={actionInboxItems ?? []}
          loading={actionInboxLoading}
          variant="embedded"
        />
      )}

      {primaryActions && primaryActions.length > 0 && (
        <HomePrimaryActions
          actions={primaryActions}
          primaryColor={primaryColor}
          variant="embedded"
        />
      )}
    </div>
  );
}
