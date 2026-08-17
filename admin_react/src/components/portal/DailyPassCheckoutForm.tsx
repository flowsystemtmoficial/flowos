import type { ReactNode } from "react";
import { motion, AnimatePresence } from "framer-motion";
import {
  Calendar,
  CalendarDays,
  Layers,
  Loader2,
  Plus,
  QrCode,
  Ticket,
  Trash2,
  User,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { formatCurrency, cn } from "@/lib/utils";
import {
  formatCategoryDisplayName,
  formatCategoryScheduleSubtitle,
  type CategoryScheduleFields,
} from "@/lib/categories";

export type PortalCategoryOption = CategoryScheduleFields & {
  _id: string;
};

export type DailyPassMode = "single" | "pack";

function formatSessionDateLabel(isoDate: string): string {
  const [y, m, d] = isoDate.split("-").map(Number);
  if (!y || !m || !d) return isoDate;
  return new Date(y, m - 1, d).toLocaleDateString("pt-BR", {
    weekday: "long",
    day: "2-digit",
    month: "short",
  });
}

function SectionLabel({ children }: { children: ReactNode }) {
  return (
    <p className="text-[10px] font-bold uppercase tracking-[0.2em] text-muted-foreground/80">
      {children}
    </p>
  );
}

type DailyPassModeTabsProps = {
  mode: DailyPassMode;
  onModeChange: (mode: DailyPassMode) => void;
  primaryColor: string;
};

export function DailyPassModeTabs({ mode, onModeChange, primaryColor }: DailyPassModeTabsProps) {
  const options: { id: DailyPassMode; label: string; hint: string; icon: typeof Ticket }[] = [
    { id: "single", label: "1 diária", hint: "Um treino", icon: Ticket },
    { id: "pack", label: "Várias aulas", hint: "Pacote de treinos", icon: Layers },
  ];

  return (
    <div className="grid grid-cols-2 gap-2 rounded-2xl border border-white/10 bg-background/30 p-1.5">
      {options.map((opt) => {
        const active = mode === opt.id;
        const Icon = opt.icon;
        return (
          <button
            key={opt.id}
            type="button"
            onClick={() => onModeChange(opt.id)}
            className={cn(
              "relative flex flex-col items-center gap-1 rounded-xl px-3 py-3 text-center transition-all duration-200",
              active
                ? "text-foreground shadow-md"
                : "text-muted-foreground hover:bg-white/5 hover:text-foreground",
            )}
            style={
              active
                ? {
                    background: `linear-gradient(145deg, ${primaryColor}28, ${primaryColor}08)`,
                    boxShadow: `inset 0 0 0 1px ${primaryColor}44`,
                  }
                : undefined
            }
          >
            <Icon
              className="h-5 w-5"
              style={active ? { color: primaryColor } : undefined}
              strokeWidth={2}
            />
            <span className="text-sm font-bold leading-none">{opt.label}</span>
            <span className="text-[10px] font-medium opacity-70">{opt.hint}</span>
          </button>
        );
      })}
    </div>
  );
}

type DailyPassPriceHeroProps = {
  mode: DailyPassMode;
  unitAmount: number;
  totalAmount: number;
  sessionCount: number;
  primaryColor: string;
  planName?: string;
};

export function DailyPassPriceHero({
  mode,
  unitAmount,
  totalAmount,
  sessionCount,
  primaryColor,
  planName,
}: DailyPassPriceHeroProps) {
  const isPack = mode === "pack";
  const showTotal = isPack && sessionCount >= 2;
  const displayAmount = showTotal ? totalAmount : unitAmount;

  return (
    <motion.div
      layout
      className="relative overflow-hidden rounded-2xl border border-white/10"
      style={{
        background: `linear-gradient(160deg, ${primaryColor}22 0%, transparent 55%), hsl(var(--card) / 0.5)`,
      }}
    >
      <div
        className="pointer-events-none absolute -right-8 -top-8 h-32 w-32 rounded-full opacity-30 blur-2xl"
        style={{ backgroundColor: primaryColor }}
      />
      <div className="relative px-5 py-5">
        <div className="flex items-start justify-between gap-3">
          <div>
            <p className="text-[10px] font-bold uppercase tracking-[0.18em] text-muted-foreground">
              {isPack ? "Resumo do pacote" : "Valor da diária"}
            </p>
            {planName && (
              <p className="mt-1 text-sm font-semibold text-foreground/90">{planName}</p>
            )}
          </div>
          <div
            className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl"
            style={{
              background: `${primaryColor}22`,
              color: primaryColor,
            }}
          >
            {isPack ? <Layers className="h-5 w-5" /> : <Ticket className="h-5 w-5" />}
          </div>
        </div>

        <p
          className="mt-4 text-4xl font-black tabular-nums tracking-tight"
          style={{ color: primaryColor }}
        >
          {formatCurrency(displayAmount)}
        </p>

        <AnimatePresence mode="wait">
          {showTotal ? (
            <motion.p
              key="pack-breakdown"
              initial={{ opacity: 0, height: 0 }}
              animate={{ opacity: 1, height: "auto" }}
              exit={{ opacity: 0, height: 0 }}
              className="mt-2 text-sm text-muted-foreground"
            >
              {sessionCount} aulas × {formatCurrency(unitAmount)}
            </motion.p>
          ) : isPack ? (
            <motion.p
              key="pack-hint"
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              className="mt-2 text-sm text-muted-foreground"
            >
              Escolha pelo menos 2 datas abaixo
            </motion.p>
          ) : (
            <motion.p
              key="single-hint"
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              className="mt-2 text-sm text-muted-foreground"
            >
              Pagamento único via Pix
            </motion.p>
          )}
        </AnimatePresence>
      </div>
    </motion.div>
  );
}

type DailyPassIdentityFieldsProps = {
  name: string;
  phone: string;
  onNameChange: (v: string) => void;
  onPhoneChange: (v: string) => void;
  disabled?: boolean;
};

type DailyPassCategorySectionProps = {
  categories: PortalCategoryOption[];
  selectedId: string;
  onSelect: (id: string) => void;
  primaryColor: string;
  disabled?: boolean;
};

export function DailyPassCategorySection({
  categories,
  selectedId,
  onSelect,
  primaryColor,
  disabled,
}: DailyPassCategorySectionProps) {
  if (categories.length === 0) {
    return (
      <div className="rounded-2xl border border-amber-500/25 bg-amber-500/10 p-4 text-sm text-amber-200/90">
        Nenhuma turma ativa no momento. Fale com a recepção da academia.
      </div>
    );
  }

  return (
    <div className="space-y-3 rounded-2xl border border-white/8 bg-background/25 p-4">
      <div className="flex items-center gap-2">
        <Layers className="h-4 w-4 text-muted-foreground" />
        <SectionLabel>Turma</SectionLabel>
      </div>
      <p className="text-[11px] text-muted-foreground/80 -mt-1">
        Escolha em qual turma você vai treinar.
      </p>
      <div className="space-y-2 max-h-52 overflow-y-auto pr-0.5 scrollbar-none">
        {categories.map((cat) => {
          const active = selectedId === cat._id;
          return (
            <button
              key={cat._id}
              type="button"
              onClick={() => onSelect(cat._id)}
              disabled={disabled}
              className={cn(
                "w-full rounded-xl border px-3 py-3 text-left transition-all disabled:cursor-not-allowed disabled:opacity-70",
                active
                  ? "border-transparent shadow-md"
                  : "border-white/10 bg-background/30 hover:border-white/20 hover:bg-background/50",
              )}
              style={
                active
                  ? {
                      background: `linear-gradient(145deg, ${primaryColor}28, ${primaryColor}08)`,
                      boxShadow: `inset 0 0 0 1px ${primaryColor}55`,
                    }
                  : undefined
              }
            >
              <p className="text-sm font-bold text-foreground">{formatCategoryDisplayName(cat)}</p>
              <p className="mt-0.5 text-[11px] text-muted-foreground leading-snug">
                {formatCategoryScheduleSubtitle(cat)}
              </p>
            </button>
          );
        })}
      </div>
    </div>
  );
}

export function DailyPassIdentityFields({
  name,
  phone,
  onNameChange,
  onPhoneChange,
  disabled,
}: DailyPassIdentityFieldsProps) {
  return (
    <div className="space-y-4 rounded-2xl border border-white/8 bg-background/25 p-4">
      <div className="flex items-center gap-2">
        <User className="h-4 w-4 text-muted-foreground" />
        <SectionLabel>Seus dados</SectionLabel>
      </div>

      <div className="space-y-3">
        <div className="space-y-1.5">
          <Label htmlFor="daily-name" className="text-xs font-semibold text-foreground/90">
            Nome completo
          </Label>
          <Input
            id="daily-name"
            value={name}
            onChange={(e) => onNameChange(e.target.value)}
            placeholder="Como você quer ser identificado"
            disabled={disabled}
            className="h-12 rounded-xl border-white/10 bg-background/60 text-base"
          />
        </div>

        <div className="space-y-1.5">
          <Label htmlFor="daily-phone" className="text-xs font-semibold text-foreground/90">
            WhatsApp <span className="font-normal text-muted-foreground">(opcional)</span>
          </Label>
          <Input
            id="daily-phone"
            value={phone}
            onChange={(e) => onPhoneChange(e.target.value)}
            placeholder="(00) 00000-0000"
            type="tel"
            disabled={disabled}
            className="h-12 rounded-xl border-white/10 bg-background/60 text-base"
          />
          <p className="text-[11px] text-muted-foreground/80">
            Usamos para reconhecer você em compras futuras de diária ou pacote.
          </p>
        </div>
      </div>
    </div>
  );
}

type DailyPassPackDatesProps = {
  packDates: string[];
  filledDates: string[];
  minDate: string;
  primaryColor: string;
  onPackDatesChange: (dates: string[]) => void;
};

export function DailyPassPackDatesSection({
  packDates,
  filledDates,
  minDate,
  primaryColor,
  onPackDatesChange,
}: DailyPassPackDatesProps) {
  const sortedFilled = [...filledDates].sort();

  return (
    <div className="space-y-4 rounded-2xl border border-white/8 bg-background/25 p-4">
      <div className="flex items-start justify-between gap-3">
        <div className="flex items-center gap-2">
          <CalendarDays className="h-4 w-4 text-muted-foreground" />
          <div>
            <SectionLabel>Datas das aulas</SectionLabel>
            <p className="mt-0.5 text-xs text-muted-foreground">
              Mínimo 2 · máximo 12 · inclui aulas recentes ou futuras
            </p>
          </div>
        </div>
        <Button
          type="button"
          variant="outline"
          size="sm"
          className="h-9 shrink-0 rounded-xl border-white/15 bg-background/40 text-xs font-bold"
          disabled={packDates.length >= 12}
          onClick={() => onPackDatesChange([...packDates, ""])}
        >
          <Plus className="mr-1 h-3.5 w-3.5" />
          Adicionar
        </Button>
      </div>

      <div className="space-y-2.5">
        {packDates.map((date, index) => (
          <motion.div
            key={index}
            layout
            initial={{ opacity: 0, x: -8 }}
            animate={{ opacity: 1, x: 0 }}
            className="flex items-center gap-2"
          >
            <span
              className="flex h-11 w-8 shrink-0 items-center justify-center rounded-lg text-xs font-black tabular-nums text-muted-foreground"
              style={{ background: `${primaryColor}14`, color: primaryColor }}
            >
              {index + 1}
            </span>
            <div className="relative min-w-0 flex-1">
              <Calendar className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
              <Input
                type="date"
                min={minDate}
                value={date}
                onChange={(e) => {
                  const next = [...packDates];
                  next[index] = e.target.value;
                  onPackDatesChange(next);
                }}
                onBlur={(e) => {
                  const value = e.target.value.trim();
                  if (!value) return;
                  const duplicateIndex = packDates.findIndex(
                    (d, i) => i !== index && d.trim() === value,
                  );
                  if (duplicateIndex >= 0) {
                    const next = [...packDates];
                    next[index] = "";
                    onPackDatesChange(next);
                  }
                }}
                className="h-11 rounded-xl border-white/10 bg-background/60 pl-10 text-base [color-scheme:dark]"
              />
            </div>
            <Button
              type="button"
              variant="ghost"
              size="icon"
              className="h-11 w-11 shrink-0 rounded-xl text-muted-foreground hover:bg-destructive/10 hover:text-destructive"
              disabled={packDates.length <= 2}
              onClick={() => onPackDatesChange(packDates.filter((_, i) => i !== index))}
              aria-label={`Remover aula ${index + 1}`}
            >
              <Trash2 className="h-4 w-4" />
            </Button>
          </motion.div>
        ))}
      </div>

      <AnimatePresence>
        {sortedFilled.length >= 2 && (
          <motion.div
            initial={{ opacity: 0, y: 8 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: 8 }}
            className="rounded-xl border border-dashed border-white/12 bg-background/20 px-3 py-3"
          >
            <p className="mb-2 text-[10px] font-bold uppercase tracking-wider text-muted-foreground">
              Prévia do pacote
            </p>
            <ul className="space-y-1.5">
              {sortedFilled.map((d, i) => (
                <li key={d} className="flex items-center gap-2 text-sm text-foreground/90">
                  <span
                    className="flex h-5 w-5 items-center justify-center rounded-md text-[10px] font-bold"
                    style={{ background: `${primaryColor}20`, color: primaryColor }}
                  >
                    {i + 1}
                  </span>
                  <span className="capitalize">{formatSessionDateLabel(d)}</span>
                </li>
              ))}
            </ul>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}

type DailyPassPackCheckoutSummaryProps = {
  sessionDates: string[];
  primaryColor: string;
};

export function DailyPassPackCheckoutSummary({
  sessionDates,
  primaryColor,
}: DailyPassPackCheckoutSummaryProps) {
  return (
    <div
      className="rounded-2xl border p-4"
      style={{
        borderColor: `${primaryColor}33`,
        background: `linear-gradient(135deg, ${primaryColor}12, transparent)`,
      }}
    >
      <div className="mb-3 flex items-center gap-2">
        <Layers className="h-4 w-4" style={{ color: primaryColor }} />
        <p className="text-xs font-bold uppercase tracking-wide text-muted-foreground">
          Pacote — {sessionDates.length} aulas
        </p>
      </div>
      <ul className="space-y-2">
        {sessionDates.map((date, i) => (
          <li
            key={date}
            className="flex items-center gap-2 rounded-lg bg-background/40 px-3 py-2 text-sm"
          >
            <span
              className="flex h-6 w-6 items-center justify-center rounded-md text-[10px] font-black"
              style={{ background: `${primaryColor}25`, color: primaryColor }}
            >
              {i + 1}
            </span>
            <span className="capitalize font-medium">{formatSessionDateLabel(date)}</span>
          </li>
        ))}
      </ul>
    </div>
  );
}

type DailyPassSubmitButtonProps = {
  mode: DailyPassMode;
  isLoading: boolean;
  disabled: boolean;
  primaryColor: string;
  onClick: () => void;
};

export function DailyPassSubmitButton({
  mode,
  isLoading,
  disabled,
  primaryColor,
  onClick,
}: DailyPassSubmitButtonProps) {
  return (
    <Button
      className="h-[52px] w-full rounded-2xl text-base font-bold shadow-lg transition-transform active:scale-[0.99]"
      style={{
        backgroundColor: primaryColor,
        boxShadow: `0 12px 40px ${primaryColor}40`,
      }}
      disabled={disabled}
      onClick={onClick}
    >
      {isLoading ? (
        <Loader2 className="mr-2 h-5 w-5 animate-spin" />
      ) : (
        <QrCode className="mr-2 h-5 w-5" />
      )}
      {mode === "pack" ? "Pagar pacote com Pix" : "Continuar para pagamento"}
    </Button>
  );
}
