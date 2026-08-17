import { Link } from "wouter";
import { Users, AlertCircle, CheckCircle2 } from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { cn } from "@/lib/utils";
import { ACADEMIA_ROUTES } from "@/lib/academiaRoutes";
import type { TurmaStat } from "@/lib/turmaTypes";
import {
  formatDaysLabel,
  formatTurmaTitle,
  getCategoryTheme,
} from "@/pages/categorias/categoriasHelpers";

type TurmaListItemProps = {
  cat: TurmaStat;
};

export function TurmaListItem({ cat }: TurmaListItemProps) {
  const theme = getCategoryTheme(cat);
  const hasLate = (cat.lateStudents ?? 0) > 0;
  const isDefault = cat.isDefaultCatchAll;
  const title = isDefault ? cat.categoryName || "Turma padrão" : formatTurmaTitle(cat);
  const scheduleLabel = formatDaysLabel(cat.days);
  const timeLabel =
    cat.startTime && cat.endTime
      ? `${cat.startTime} – ${cat.endTime}`
      : cat.time || cat.schedule || "—";

  return (
    <li>
      <Link
        href={ACADEMIA_ROUTES.turmaDetail(cat.categoryId)}
        className="flex items-center gap-3 py-3 px-3 md:py-3.5 hover:bg-muted/30 transition-colors min-h-[60px]"
      >
        <div
          className={cn(
            "w-10 h-10 rounded-xl flex items-center justify-center shrink-0 border border-border",
            theme.bg,
          )}
        >
          {theme.icon}
        </div>

        <div className="flex-1 min-w-0">
          <div className="flex flex-wrap items-center gap-1.5">
            <p className="text-sm font-bold text-foreground truncate">{title}</p>
            {isDefault && (
              <Badge
                variant="outline"
                className="text-[9px] font-bold uppercase tracking-wide border-blue-500/30 text-blue-400 bg-blue-500/10 shrink-0"
              >
                Padrão
              </Badge>
            )}
            {!cat.active && (
              <Badge
                variant="outline"
                className="text-[9px] font-bold uppercase tracking-wide border-muted-foreground/30 text-muted-foreground shrink-0"
              >
                Inativa
              </Badge>
            )}
          </div>
          <p className="text-xs text-muted-foreground mt-0.5 truncate">
            {scheduleLabel} · {timeLabel}
          </p>
        </div>

        <div className="flex flex-col items-end gap-1 shrink-0">
          <p className="text-xs text-muted-foreground flex items-center gap-1 tabular-nums">
            <Users className="w-3 h-3 text-primary shrink-0" />
            {cat.studentCount}
          </p>
          {hasLate ? (
            <span className="inline-flex items-center gap-1 text-[10px] font-bold uppercase text-red-400">
              <AlertCircle className="w-3 h-3" />
              {cat.lateStudents}
            </span>
          ) : (
            <span className="inline-flex items-center gap-1 text-[10px] font-bold uppercase text-emerald-400">
              <CheckCircle2 className="w-3 h-3" />
              OK
            </span>
          )}
        </div>
      </Link>
    </li>
  );
}
