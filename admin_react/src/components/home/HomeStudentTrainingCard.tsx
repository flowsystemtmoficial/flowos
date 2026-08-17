import { Link } from "wouter";
import { Clock, Dumbbell, Users } from "lucide-react";
import { Button } from "@/components/ui/button";
import { formatTurmaTitle, getCategoryTheme } from "@/lib/homeDisplay";
import { cn } from "@/lib/utils";
import { HomeSection } from "./HomeSection";

type HomeStudentTrainingCardProps = {
  category: {
    name?: string;
    categoryName?: string;
    schedule?: string;
    time?: string;
    startTime?: string;
    endTime?: string;
    days?: number[];
    modalities?: string[];
    level?: string;
    monthlyAmount?: number;
  } | null;
  primaryColor?: string;
  hasEnrollments?: boolean;
};

export function HomeStudentTrainingCard({
  category,
  primaryColor = "#F97316",
  hasEnrollments = false,
}: HomeStudentTrainingCardProps) {
  if (!category) {
    return (
      <HomeSection
        title="Seu treino hoje"
        description={
          hasEnrollments
            ? "Não há treino programado para hoje"
            : "Você ainda não está vinculado a uma turma"
        }
        icon={Dumbbell}
        iconClassName="bg-orange-500/10 border-orange-500/20 text-orange-500"
      >
        <div className="rounded-2xl border border-dashed border-card-border bg-card/40 p-8 text-center">
          <p className="text-sm text-muted-foreground">
            {hasEnrollments
              ? "Volte amanhã para ver seu próximo treino!"
              : "Entre em contato com a academia para confirmar sua matrícula."}
          </p>
        </div>
      </HomeSection>
    );
  }

  const theme = getCategoryTheme(category);

  return (
    <HomeSection
      title="Seu treino hoje"
      description={formatTurmaTitle(category)}
      icon={Dumbbell}
      iconClassName="bg-orange-500/10 border-orange-500/20 text-orange-500"
      action={
        <Link href="/minhas-turmas">
          <Button variant="outline" size="sm" className="h-8 text-[10px] font-bold uppercase">
            Minhas turmas
          </Button>
        </Link>
      }
    >
      <div
        className="rounded-2xl border border-card-border bg-card p-5 shadow-card card-accent-top overflow-hidden"
        style={{ borderColor: `${primaryColor}33` }}
      >
        <div className="flex items-start gap-4">
          <span
            className={cn(
              "w-14 h-14 rounded-xl flex items-center justify-center text-2xl border border-border shrink-0",
              theme.bg,
            )}
          >
            {theme.emoji}
          </span>
          <div className="min-w-0 flex-1">
            <h3 className="text-lg font-black text-foreground">
              {category.name || formatTurmaTitle(category)}
            </h3>
            <p className="text-sm text-muted-foreground flex items-center gap-2 mt-1 flex-wrap">
              <Clock className="w-4 h-4" style={{ color: primaryColor }} />
              {category.schedule || category.time || category.startTime || "Horário a definir"}
              {category.endTime && category.startTime ? ` – ${category.endTime}` : ""}
            </p>
            {category.level && (
              <p className="text-xs text-muted-foreground mt-2 flex items-center gap-1">
                <Users className="w-3 h-3" />
                Nível {category.level}
              </p>
            )}
          </div>
        </div>
      </div>
    </HomeSection>
  );
}
