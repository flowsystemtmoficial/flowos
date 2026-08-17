import { Link } from "wouter";
import { CalendarDays } from "lucide-react";
import { cn } from "@/lib/utils";
import { Skeleton } from "@/components/ui/skeleton";
import { ACADEMIA_ROUTES } from "@/lib/academiaRoutes";
import type { UpcomingTraining } from "@/lib/homeDisplay";
import { HomeSectionLabel, HOME_SURFACE_CARD } from "./HomeSection";

type HomeUpcomingTrainingsProps = {
  trainings: UpcomingTraining[];
  loading?: boolean;
  className?: string;
};

function TrainingThumbnail({ training }: { training: UpcomingTraining }) {
  if (training.imageUrl) {
    return (
      <img
        src={training.imageUrl}
        alt=""
        className="h-12 w-12 sm:h-14 sm:w-14 rounded-lg object-cover shrink-0 border border-card-border"
      />
    );
  }

  return (
    <div
      className={cn(
        "h-12 w-12 sm:h-14 sm:w-14 rounded-lg shrink-0 border border-card-border",
        "flex items-center justify-center text-xl sm:text-2xl",
        training.theme.bg,
      )}
    >
      {training.theme.emoji}
    </div>
  );
}

function TrainingSkeleton() {
  return (
    <div className="flex items-center gap-3 px-4 py-3.5">
      <Skeleton className="h-12 w-12 sm:h-14 sm:w-14 rounded-lg shrink-0" />
      <div className="flex-1 space-y-2">
        <Skeleton className="h-4 w-40 max-w-full rounded-md" />
        <Skeleton className="h-3 w-24 rounded-md" />
      </div>
    </div>
  );
}

export function HomeUpcomingTrainings({
  trainings,
  loading,
  className,
}: HomeUpcomingTrainingsProps) {
  return (
    <section className={cn("space-y-3", className)} aria-label="Próximos treinos">
      <HomeSectionLabel>Próximos treinos</HomeSectionLabel>

      <div className={cn(HOME_SURFACE_CARD, "overflow-hidden")}>
        {loading ? (
          <>
            <TrainingSkeleton />
            <div className="border-t border-card-border" />
            <TrainingSkeleton />
          </>
        ) : trainings.length === 0 ? (
          <div className="px-4 py-8 text-center">
            <CalendarDays className="w-8 h-8 text-muted-foreground/30 mx-auto mb-2" />
            <p className="text-sm font-medium text-muted-foreground">
              Nenhum treino nos próximos dias
            </p>
            <Link
              href={ACADEMIA_ROUTES.turmas}
              className="inline-block mt-3 text-xs font-bold text-orange-500 hover:text-orange-400"
            >
              Gerenciar turmas
            </Link>
          </div>
        ) : (
          trainings.map((training, index) => (
            <Link
              key={training.id}
              href={ACADEMIA_ROUTES.turmaDetail(training.categoryId)}
              className={cn(
                "flex items-center gap-3 px-4 py-3.5 transition-colors hover:bg-muted/20",
                index > 0 && "border-t border-card-border",
              )}
            >
              <TrainingThumbnail training={training} />
              <div className="min-w-0 flex-1">
                <p className="text-sm font-bold text-foreground truncate">{training.title}</p>
                <p className="text-xs text-muted-foreground mt-0.5 truncate">
                  {training.scheduleLabel}
                </p>
              </div>
            </Link>
          ))
        )}
      </div>
    </section>
  );
}
