import { Link } from "wouter";
import { motion } from "framer-motion";
import { CalendarDays, Clock, Users, Sparkles } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import {
  formatCountdown,
  formatTurmaTitle,
  getCategoryTheme,
  type CategoryScheduleItem,
} from "@/lib/homeDisplay";
import { ACADEMIA_ROUTES } from "@/lib/academiaRoutes";
import { cn } from "@/lib/utils";
import { MEMBERS_ROUTES } from "@/lib/membersRoutes";
import { HomeSection } from "./HomeSection";

type HomeDayRadarProps = {
  todayClasses: CategoryScheduleItem[];
  nextSlot: CategoryScheduleItem | null;
  minutesUntil: number | null;
  isLive: boolean;
  loading?: boolean;
  getClassHref?: (cat: CategoryScheduleItem) => string;
};

function RadarSkeleton() {
  return (
    <div className="flex gap-3 overflow-hidden">
      {Array.from({ length: 3 }).map((_, i) => (
        <div
          key={i}
          className="min-w-[200px] h-28 rounded-2xl border border-card-border bg-card animate-pulse"
        />
      ))}
    </div>
  );
}

export function HomeDayRadar({
  todayClasses,
  nextSlot,
  minutesUntil,
  isLive,
  loading,
  getClassHref = (c) => `${MEMBERS_ROUTES.alunos}?categoria=${c.categoryId ?? c._id}`,
}: HomeDayRadarProps) {
  return (
    <HomeSection
      title="Radar do dia"
      description={
        todayClasses.length > 0
          ? `${todayClasses.length} turma${todayClasses.length !== 1 ? "s" : ""} hoje no modalidades ativas`
          : "Nenhuma turma agendada para hoje"
      }
      icon={CalendarDays}
      iconClassName="bg-purple-500/10 border-purple-500/20 text-purple-500"
    >
      {nextSlot && (
        <div className="rounded-2xl border border-orange-500/30 bg-linear-to-r from-orange-500/10 via-card to-card p-4 sm:p-5 mb-4">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
            <div className="min-w-0">
              <div className="flex items-center gap-2 flex-wrap mb-1">
                <Badge
                  className={cn(
                    "text-[10px] font-black uppercase",
                    isLive
                      ? "bg-green-500/20 text-green-400 border-green-500/30"
                      : "bg-orange-500/20 text-orange-400 border-orange-500/30",
                  )}
                >
                  {isLive ? "Ao vivo agora" : "Próxima aula"}
                </Badge>
                {!isLive && minutesUntil !== null && (
                  <span className="text-xs font-bold text-muted-foreground">
                    {formatCountdown(minutesUntil)}
                  </span>
                )}
              </div>
              <h3 className="text-lg font-black text-foreground truncate">
                {formatTurmaTitle(nextSlot)}
              </h3>
              <p className="text-xs text-muted-foreground flex items-center gap-3 mt-1 flex-wrap">
                {nextSlot.startTime && (
                  <span className="flex items-center gap-1">
                    <Clock className="w-3 h-3 text-orange-500" />
                    {nextSlot.startTime}
                    {nextSlot.endTime ? ` – ${nextSlot.endTime}` : ""}
                  </span>
                )}
                {nextSlot.studentCount !== undefined && (
                  <span className="flex items-center gap-1">
                    <Users className="w-3 h-3" />
                    {nextSlot.studentCount} alunos
                  </span>
                )}
              </p>
            </div>
            <Link href={getClassHref(nextSlot)}>
              <Button size="sm" className="btn-primary-glow shrink-0">
                Ver turma
              </Button>
            </Link>
          </div>
        </div>
      )}

      {loading ? (
        <RadarSkeleton />
      ) : todayClasses.length === 0 ? (
        <div className="rounded-2xl border border-dashed border-card-border bg-card/40 p-8 text-center">
          <Sparkles className="w-8 h-8 text-muted-foreground/30 mx-auto mb-2" />
          <p className="text-sm text-muted-foreground">
            Dia de descanso no cronograma — ou cadastre dias nas turmas.
          </p>
          <Link href={ACADEMIA_ROUTES.turmas} className="inline-block mt-3">
            <Button variant="outline" size="sm">
              Gerenciar turmas
            </Button>
          </Link>
        </div>
      ) : (
        <div className="flex gap-3 overflow-x-auto pb-2 -mx-1 px-1 snap-x snap-mandatory scrollbar-thin">
          {todayClasses.map((cat, index) => {
            const theme = getCategoryTheme(cat);
            const id = cat.categoryId ?? cat._id ?? String(index);
            return (
              <motion.div
                key={id}
                initial={{ opacity: 0, x: 12 }}
                animate={{ opacity: 1, x: 0 }}
                transition={{ delay: index * 0.05 }}
                className="snap-start shrink-0"
              >
                <Link href={getClassHref(cat)} className="block">
                  <div
                    className={cn(
                      "w-[200px] sm:w-[220px] rounded-2xl border border-card-border bg-card p-4 shadow-card card-hover-glow transition-all",
                      nextSlot &&
                        (cat.categoryId ?? cat._id) === (nextSlot.categoryId ?? nextSlot._id) &&
                        "ring-1 ring-orange-500/40",
                    )}
                  >
                    <div className="flex items-center gap-2 mb-2">
                      <span
                        className={cn(
                          "w-9 h-9 rounded-lg flex items-center justify-center text-lg border border-border",
                          theme.bg,
                        )}
                      >
                        {theme.emoji}
                      </span>
                      <p className="text-xs font-bold text-foreground line-clamp-2 leading-tight">
                        {formatTurmaTitle(cat)}
                      </p>
                    </div>
                    <p className="text-[11px] text-muted-foreground flex items-center gap-1">
                      <Clock className="w-3 h-3 text-orange-500 shrink-0" />
                      {cat.startTime || cat.time || cat.schedule || "—"}
                    </p>
                  </div>
                </Link>
              </motion.div>
            );
          })}
        </div>
      )}
    </HomeSection>
  );
}
