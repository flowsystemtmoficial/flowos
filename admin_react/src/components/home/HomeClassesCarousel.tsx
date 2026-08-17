import { Link } from "wouter";
import { motion } from "framer-motion";
import { Layers, Users, CalendarDays, Clock, ArrowUpRight } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  formatDaysLabel,
  formatTurmaTitle,
  getCategoryTheme,
  type CategoryScheduleItem,
} from "@/lib/homeDisplay";
import { cn } from "@/lib/utils";
import { ACADEMIA_ROUTES } from "@/lib/academiaRoutes";
import { MEMBERS_ROUTES } from "@/lib/membersRoutes";
import { HomeSection } from "./HomeSection";

type HomeClassesCarouselProps = {
  categories: CategoryScheduleItem[];
  loading?: boolean;
  getClassHref?: (cat: CategoryScheduleItem) => string;
};

export function HomeClassesCarousel({
  categories,
  loading,
  getClassHref = (c) => `${MEMBERS_ROUTES.alunos}?categoria=${c.categoryId ?? c._id}`,
}: HomeClassesCarouselProps) {
  return (
    <HomeSection
      title="Turmas da semana"
      description={
        categories.length > 0
          ? `${categories.length} turma${categories.length !== 1 ? "s" : ""} no Unidade`
          : "Cadastre turmas para organizar alunos"
      }
      icon={Layers}
      iconClassName="bg-purple-500/10 border-purple-500/20 text-purple-500"
      action={
        <Link href={ACADEMIA_ROUTES.turmas}>
          <Button
            variant="outline"
            size="sm"
            className="h-8 text-[10px] font-bold uppercase tracking-wider"
          >
            Ver todas
            <ArrowUpRight className="w-3 h-3 ml-1" />
          </Button>
        </Link>
      }
    >
      {loading ? (
        <div className="flex gap-3 overflow-hidden">
          {Array.from({ length: 4 }).map((_, i) => (
            <div
              key={i}
              className="min-w-[240px] h-36 rounded-2xl border border-card-border bg-card animate-pulse"
            />
          ))}
        </div>
      ) : categories.length === 0 ? (
        <div className="rounded-2xl border border-dashed border-card-border bg-card/40 p-10 text-center">
          <Layers className="w-10 h-10 text-muted-foreground/30 mx-auto mb-3" />
          <p className="text-sm font-semibold text-muted-foreground">Nenhuma turma cadastrada</p>
          <Link href={ACADEMIA_ROUTES.turmas} className="inline-block mt-4">
            <Button size="sm" className="btn-primary-glow bg-primary hover:bg-primary/90">
              Criar turma
            </Button>
          </Link>
        </div>
      ) : (
        <div className="flex gap-4 overflow-x-auto pb-2 -mx-1 px-1 snap-x snap-mandatory">
          {categories.map((cat, index) => {
            const theme = getCategoryTheme(cat);
            const id = cat.categoryId ?? cat._id ?? String(index);
            return (
              <motion.div
                key={id}
                initial={{ opacity: 0, x: 16 }}
                animate={{ opacity: 1, x: 0 }}
                transition={{ delay: index * 0.04 }}
                className="snap-start shrink-0"
              >
                <Link href={getClassHref(cat)} className="block">
                  <div className="w-[240px] sm:w-[260px] rounded-2xl border border-card-border bg-card shadow-card card-accent-top card-hover-glow overflow-hidden group">
                    <div className="p-4 space-y-3">
                      <div className="flex items-start gap-3">
                        <span
                          className={cn(
                            "w-11 h-11 rounded-xl flex items-center justify-center text-xl border border-border shrink-0",
                            theme.bg,
                          )}
                        >
                          {theme.emoji}
                        </span>
                        <div className="min-w-0">
                          <h4 className="text-sm font-bold text-foreground line-clamp-2 group-hover:text-orange-400 transition-colors">
                            {formatTurmaTitle(cat)}
                          </h4>
                          <p className="text-[11px] text-muted-foreground flex items-center gap-1 mt-1">
                            <Users className="w-3 h-3 text-primary" />
                            {cat.studentCount ?? 0} alunos
                          </p>
                        </div>
                      </div>
                      <div className="grid grid-cols-2 gap-2 text-[10px]">
                        <div className="rounded-lg border border-card-border bg-muted/20 px-2.5 py-2">
                          <p className="font-bold uppercase text-muted-foreground flex items-center gap-1">
                            <CalendarDays className="w-3 h-3 text-orange-500" />
                            Dias
                          </p>
                          <p className="font-semibold text-foreground mt-0.5 truncate">
                            {formatDaysLabel(cat.days)}
                          </p>
                        </div>
                        <div className="rounded-lg border border-card-border bg-muted/20 px-2.5 py-2">
                          <p className="font-bold uppercase text-muted-foreground flex items-center gap-1">
                            <Clock className="w-3 h-3 text-orange-500" />
                            Horário
                          </p>
                          <p className="font-semibold text-foreground mt-0.5 truncate">
                            {cat.startTime && cat.endTime
                              ? `${cat.startTime} – ${cat.endTime}`
                              : cat.time || cat.schedule || "—"}
                          </p>
                        </div>
                      </div>
                    </div>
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
