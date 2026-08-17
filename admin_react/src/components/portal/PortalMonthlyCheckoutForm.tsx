import type { ReactNode } from "react";
import { motion, AnimatePresence } from "framer-motion";
import {
  AlertTriangle,
  CalendarCheck,
  CheckCircle2,
  ChevronRight,
  Loader2,
  QrCode,
  Search,
  User,
  UserX,
} from "lucide-react";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import type { Id } from "@convex/_generated/dataModel";
import { formatCurrency, cn } from "@/lib/utils";

export type MonthlyMatch = {
  studentId: Id<"members">;
  displayName: string;
  categoryLabel?: string;
  studentStatus: string;
  paymentState: string;
  referenceMonth?: string;
  amount?: number;
  paymentId?: Id<"payments">;
};

function SectionLabel({ children }: { children: ReactNode }) {
  return (
    <p className="text-[10px] font-bold uppercase tracking-[0.2em] text-muted-foreground/80">
      {children}
    </p>
  );
}

export function formatReferenceMonthLabel(referenceMonth?: string): string | null {
  if (!referenceMonth) return null;
  const [year, month] = referenceMonth.split("-").map(Number);
  if (!year || !month) return referenceMonth;
  const date = new Date(year, month - 1, 1);
  const label = date.toLocaleDateString("pt-BR", { month: "long", year: "numeric" });
  return label.charAt(0).toUpperCase() + label.slice(1);
}

function getInitials(name: string): string {
  return name
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((w) => w[0])
    .join("")
    .toUpperCase();
}

export function paymentStateLabel(state: string): string {
  switch (state) {
    case "paid":
      return "Em dia";
    case "pending":
      return "Pendente";
    case "late":
      return "Atrasada";
    case "missing":
      return "Pendente";
    case "daily_plan":
      return "Plano diário";
    case "inactive_student":
      return "Matrícula inativa";
    default:
      return state;
  }
}

function paymentStateStyles(state: string, primaryColor: string) {
  switch (state) {
    case "paid":
      return {
        badge: "border-emerald-500/30 bg-emerald-500/15 text-emerald-400",
        accent: "#22c55e",
      };
    case "late":
      return {
        badge: "border-red-500/35 bg-red-500/15 text-red-400",
        accent: "#ef4444",
      };
    case "pending":
    case "missing":
      return {
        badge: "border-amber-500/30 bg-amber-500/12 text-amber-400",
        accent: primaryColor,
      };
    default:
      return {
        badge: "border-white/15 bg-background/40 text-muted-foreground",
        accent: primaryColor,
      };
  }
}

type MonthlyStepsProps = {
  step: 1 | 2 | 3;
  primaryColor: string;
};

export function MonthlySteps({ step, primaryColor }: MonthlyStepsProps) {
  const steps = [
    { n: 1, label: "Buscar" },
    { n: 2, label: "Selecionar" },
    { n: 3, label: "Pagar" },
  ] as const;

  return (
    <div className="flex items-center justify-between gap-1 rounded-2xl border border-white/8 bg-background/25 px-3 py-3">
      {steps.map((s, i) => {
        const active = step >= s.n;
        const current = step === s.n;
        return (
          <div key={s.n} className="flex min-w-0 flex-1 items-center gap-1">
            <div className="flex min-w-0 flex-1 flex-col items-center gap-1">
              <span
                className={cn(
                  "flex h-7 w-7 items-center justify-center rounded-full text-xs font-black transition-colors",
                  active ? "text-white" : "bg-white/5 text-muted-foreground",
                )}
                style={active ? { backgroundColor: primaryColor } : undefined}
              >
                {step > s.n ? <CheckCircle2 className="h-4 w-4" /> : s.n}
              </span>
              <span
                className={cn(
                  "truncate text-[9px] font-bold uppercase tracking-wide",
                  current ? "text-foreground" : "text-muted-foreground",
                )}
              >
                {s.label}
              </span>
            </div>
            {i < steps.length - 1 && (
              <div
                className="mb-4 h-px flex-1 max-w-[24px]"
                style={{
                  background: step > s.n ? primaryColor : "rgba(255,255,255,0.1)",
                }}
              />
            )}
          </div>
        );
      })}
    </div>
  );
}

type MonthlySearchBoxProps = {
  searchName: string;
  onSearchNameChange: (v: string) => void;
  onSearch: () => void;
  primaryColor: string;
  disabled?: boolean;
  variant?: "card" | "flat";
};

export function MonthlySearchBox({
  searchName,
  onSearchNameChange,
  onSearch,
  primaryColor,
  disabled,
  variant = "card",
}: MonthlySearchBoxProps) {
  const canSearch = searchName.trim().length >= 2;

  const content = (
    <>
      <p className="text-sm leading-relaxed text-muted-foreground">
        Digite seu nome{" "}
        <strong className="font-semibold text-foreground/90">igual ao cadastro</strong> na academia.
      </p>
      <div className="relative">
        <User className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
        <Input
          value={searchName}
          onChange={(e) => onSearchNameChange(e.target.value)}
          placeholder="Seu nome completo"
          disabled={disabled}
          className="h-12 rounded-2xl border-white/10 bg-background/50 pl-11 text-base shadow-inner"
          onKeyDown={(e) => {
            if (e.key === "Enter" && canSearch) onSearch();
          }}
        />
      </div>
      <Button
        type="button"
        variant={canSearch ? "default" : "outline"}
        className={cn(
          "h-12 w-full rounded-2xl text-base font-bold transition-all",
          canSearch ? "shadow-lg" : "border-white/10 bg-background/30 text-muted-foreground",
        )}
        style={
          canSearch
            ? {
                backgroundColor: primaryColor,
                boxShadow: `0 8px 28px ${primaryColor}45`,
              }
            : undefined
        }
        disabled={!canSearch || disabled}
        onClick={onSearch}
      >
        <Search className="mr-2 h-5 w-5" />
        Buscar meu nome
      </Button>
    </>
  );

  if (variant === "flat") {
    return <div className="space-y-5">{content}</div>;
  }

  return (
    <div className="space-y-4 rounded-2xl border border-white/8 bg-background/25 p-4">
      {content}
    </div>
  );
}

type MonthlyMatchListProps = {
  matches: MonthlyMatch[];
  submittedName: string;
  primaryColor: string;
  onSelect: (match: MonthlyMatch) => void;
  onNewSearch: () => void;
};

export function MonthlyMatchList({
  matches,
  submittedName,
  primaryColor,
  onSelect,
  onNewSearch,
}: MonthlyMatchListProps) {
  return (
    <div className="space-y-3">
      <div className="flex items-end justify-between gap-2">
        <div>
          <SectionLabel>Resultados</SectionLabel>
          <p className="mt-1 text-sm text-muted-foreground">
            {matches.length} nome{matches.length !== 1 ? "s" : ""} para &quot;{submittedName}&quot;
          </p>
        </div>
        <Button
          type="button"
          variant="ghost"
          size="sm"
          className="shrink-0 text-xs text-muted-foreground"
          onClick={onNewSearch}
        >
          Nova busca
        </Button>
      </div>

      <div className="space-y-2">
        {matches.map((match, index) => {
          const styles = paymentStateStyles(match.paymentState, primaryColor);
          const showAmount =
            match.amount != null && ["pending", "late", "missing"].includes(match.paymentState);

          return (
            <motion.button
              key={match.studentId}
              type="button"
              initial={{ opacity: 0, y: 8 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: index * 0.05 }}
              onClick={() => onSelect(match)}
              className="group flex w-full items-center gap-3 rounded-2xl border border-white/10 bg-background/40 p-4 text-left transition-all hover:border-white/20 hover:bg-background/55 active:scale-[0.99]"
            >
              <span
                className="flex h-12 w-12 shrink-0 items-center justify-center rounded-xl text-sm font-black"
                style={{
                  background: `${styles.accent}22`,
                  color: styles.accent,
                }}
              >
                {getInitials(match.displayName)}
              </span>
              <div className="min-w-0 flex-1">
                <p className="font-semibold leading-tight">{match.displayName}</p>
                {match.categoryLabel && (
                  <p className="mt-0.5 text-xs text-muted-foreground">{match.categoryLabel}</p>
                )}
                {showAmount && (
                  <p
                    className="mt-1 text-sm font-bold tabular-nums"
                    style={{ color: primaryColor }}
                  >
                    {formatCurrency(match.amount!)}
                  </p>
                )}
              </div>
              <div className="flex shrink-0 flex-col items-end gap-2">
                <span
                  className={cn(
                    "rounded-full border px-2 py-0.5 text-[10px] font-bold uppercase tracking-wide",
                    styles.badge,
                  )}
                >
                  {paymentStateLabel(match.paymentState)}
                </span>
                <ChevronRight className="h-4 w-4 text-muted-foreground transition-transform group-hover:translate-x-0.5" />
              </div>
            </motion.button>
          );
        })}
      </div>
    </div>
  );
}

type MonthlyPriceHeroProps = {
  amount: number;
  referenceMonth?: string;
  primaryColor: string;
  paymentState: string;
};

export function MonthlyPriceHero({
  amount,
  referenceMonth,
  primaryColor,
  paymentState,
}: MonthlyPriceHeroProps) {
  const monthLabel = formatReferenceMonthLabel(referenceMonth);
  const isLate = paymentState === "late";

  return (
    <motion.div
      layout
      className="relative overflow-hidden rounded-2xl border border-white/10"
      style={{
        background: isLate
          ? "linear-gradient(160deg, rgba(239,68,68,0.15) 0%, transparent 55%), hsl(var(--card) / 0.5)"
          : `linear-gradient(160deg, ${primaryColor}22 0%, transparent 55%), hsl(var(--card) / 0.5)`,
      }}
    >
      <div className="relative px-5 py-5">
        <div className="flex items-start justify-between gap-3">
          <div>
            <p className="text-[10px] font-bold uppercase tracking-[0.18em] text-muted-foreground">
              {isLate ? "Mensalidade em atraso" : "Valor da mensalidade"}
            </p>
            {monthLabel && (
              <p className="mt-1 flex items-center gap-1.5 text-sm font-semibold text-foreground/90">
                <CalendarCheck className="h-3.5 w-3.5" style={{ color: primaryColor }} />
                {monthLabel}
              </p>
            )}
          </div>
          <div
            className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl"
            style={{
              background: isLate ? "rgba(239,68,68,0.2)" : `${primaryColor}22`,
              color: isLate ? "#ef4444" : primaryColor,
            }}
          >
            {isLate ? <AlertTriangle className="h-5 w-5" /> : <CalendarCheck className="h-5 w-5" />}
          </div>
        </div>
        <p
          className="mt-4 text-4xl font-black tabular-nums tracking-tight"
          style={{ color: isLate ? "#ef4444" : primaryColor }}
        >
          {formatCurrency(amount)}
        </p>
        <p className="mt-2 text-sm text-muted-foreground">Pagamento único via Pix</p>
      </div>
    </motion.div>
  );
}

type MonthlyStudentCardProps = {
  match: MonthlyMatch;
  primaryColor: string;
  children?: ReactNode;
};

export function MonthlyStudentCard({ match, primaryColor, children }: MonthlyStudentCardProps) {
  const styles = paymentStateStyles(match.paymentState, primaryColor);
  const monthLabel = formatReferenceMonthLabel(match.referenceMonth);

  return (
    <div
      className="overflow-hidden rounded-2xl border border-white/10"
      style={{
        background: `linear-gradient(145deg, ${primaryColor}12, transparent 65%)`,
      }}
    >
      <div className="flex items-start gap-3 p-4">
        <span
          className="flex h-14 w-14 shrink-0 items-center justify-center rounded-2xl text-base font-black"
          style={{
            background: `${styles.accent}28`,
            color: styles.accent,
          }}
        >
          {getInitials(match.displayName)}
        </span>
        <div className="min-w-0 flex-1">
          <p className="text-lg font-bold leading-tight">{match.displayName}</p>
          {match.categoryLabel && (
            <p className="mt-0.5 text-sm text-muted-foreground">{match.categoryLabel}</p>
          )}
          {monthLabel && (
            <p className="mt-1 text-xs text-muted-foreground">Referência: {monthLabel}</p>
          )}
          <span
            className={cn(
              "mt-2 inline-flex rounded-full border px-2.5 py-0.5 text-[10px] font-bold uppercase tracking-wide",
              styles.badge,
            )}
          >
            {paymentStateLabel(match.paymentState)}
          </span>
        </div>
      </div>
      {children && <div className="border-t border-white/5 px-4 pb-4 pt-0">{children}</div>}
    </div>
  );
}

export function MonthlyPaidSuccess() {
  return (
    <div className="flex flex-col items-center rounded-2xl border border-emerald-500/25 bg-gradient-to-b from-emerald-500/12 to-transparent px-6 py-8 text-center">
      <div className="flex h-16 w-16 items-center justify-center rounded-full bg-emerald-500/20">
        <CheckCircle2 className="h-9 w-9 text-emerald-500" />
      </div>
      <p className="mt-4 text-xl font-black">Mensalidade em dia!</p>
      <p className="mt-2 max-w-[260px] text-sm leading-relaxed text-muted-foreground">
        Não há cobrança pendente para este mês. Obrigado por manter sua matrícula regular.
      </p>
    </div>
  );
}

export function MonthlyInactiveNotice() {
  return (
    <Alert variant="destructive" className="border-red-500/25">
      <UserX className="h-4 w-4" />
      <AlertTitle>Matrícula inativa</AlertTitle>
      <AlertDescription>
        Sua matrícula não está ativa. Fale com a recepção para regularizar sua situação.
      </AlertDescription>
    </Alert>
  );
}

export function MonthlyDailyPlanNotice({ onGoDaily }: { onGoDaily?: () => void }) {
  return (
    <div className="space-y-3 rounded-2xl border border-white/10 bg-background/30 p-4">
      <Alert>
        <AlertTitle>Plano diário / avulso</AlertTitle>
        <AlertDescription>
          Seu cadastro é de treinos avulsos. Use a opção &quot;Pagar diária&quot; no menu principal.
        </AlertDescription>
      </Alert>
      {onGoDaily && (
        <Button type="button" variant="outline" className="w-full rounded-xl" onClick={onGoDaily}>
          Ir para pagar diária
        </Button>
      )}
    </div>
  );
}

export function MonthlyEmptySearch({
  primaryColor,
  onRegister,
  onRetry,
}: {
  primaryColor: string;
  onRegister: () => void;
  onRetry: () => void;
}) {
  return (
    <motion.div
      initial={{ opacity: 0, scale: 0.98 }}
      animate={{ opacity: 1, scale: 1 }}
      className="space-y-4 rounded-2xl border border-dashed border-white/15 bg-background/20 p-6 text-center"
    >
      <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-2xl bg-white/5">
        <Search className="h-7 w-7 text-muted-foreground" />
      </div>
      <div>
        <p className="text-lg font-bold">Não encontramos esse nome</p>
        <p className="mt-2 text-sm leading-relaxed text-muted-foreground">
          Confira a grafia, tente só o primeiro sobrenome ou faça sua matrícula.
        </p>
      </div>
      <div className="flex flex-col gap-2">
        <Button
          type="button"
          variant="outline"
          className="h-11 w-full rounded-xl"
          onClick={onRetry}
        >
          Tentar outra busca
        </Button>
        <Button
          type="button"
          className="h-11 w-full rounded-xl font-bold"
          style={{ backgroundColor: primaryColor }}
          onClick={onRegister}
        >
          Quero me matricular
        </Button>
      </div>
    </motion.div>
  );
}

export function MonthlySubmitButton({
  isLoading,
  disabled,
  primaryColor,
  isLate,
  onClick,
}: {
  isLoading: boolean;
  disabled: boolean;
  primaryColor: string;
  isLate?: boolean;
  onClick: () => void;
}) {
  const accent = isLate ? "#ef4444" : primaryColor;
  return (
    <Button
      className="h-[52px] w-full rounded-2xl text-base font-bold shadow-lg"
      style={{
        backgroundColor: accent,
        boxShadow: `0 12px 40px ${accent}40`,
      }}
      disabled={disabled}
      onClick={onClick}
    >
      {isLoading ? (
        <Loader2 className="mr-2 h-5 w-5 animate-spin" />
      ) : (
        <QrCode className="mr-2 h-5 w-5" />
      )}
      {isLate ? "Regularizar mensalidade com Pix" : "Renovar mensalidade com Pix"}
    </Button>
  );
}
