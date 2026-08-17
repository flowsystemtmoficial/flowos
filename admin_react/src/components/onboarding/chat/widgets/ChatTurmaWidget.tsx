import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Label } from "@/components/ui/label";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import {
  DAYS_OF_WEEK,
  GENDERS,
  TARGET_AUDIENCES,
  TIME_OPTIONS,
  type TurmaFormState,
} from "../../useOnboardingFlow";

interface ChatTurmaWidgetProps {
  turma: TurmaFormState;
  modalities: string[];
  onChange: (turma: TurmaFormState) => void;
  onConfirm: () => void;
  busy?: boolean;
}

function toggleInList(list: string[], item: string) {
  return list.includes(item) ? list.filter((x) => x !== item) : [...list, item];
}

function toggleDay(days: number[], dayId: number) {
  return days.includes(dayId) ? days.filter((d) => d !== dayId) : [...days, dayId];
}

function selectSingle(current: string[], item: string) {
  return current.length === 1 && current[0] === item ? current : [item];
}

export function ChatTurmaWidget({
  turma,
  modalities,
  onChange,
  onConfirm,
  busy,
}: ChatTurmaWidgetProps) {
  const valid =
    turma.selectedModalities.length > 0 &&
    turma.selectedDays.length > 0 &&
    turma.selectedTargets.length === 1 &&
    turma.selectedGenders.length === 1;

  return (
    <div className="space-y-4 text-left">
      <div>
        <Label className="text-xs text-muted-foreground">Modalidades</Label>
        <div className="mt-1.5 flex flex-wrap gap-1.5">
          {modalities.map((m) => (
            <button
              key={m}
              type="button"
              onClick={() =>
                onChange({
                  ...turma,
                  selectedModalities: toggleInList(turma.selectedModalities, m),
                })
              }
              className={cn(
                "rounded-full px-3 py-1 text-xs border transition-colors",
                turma.selectedModalities.includes(m)
                  ? "border-orange-500/50 bg-orange-500/15 text-orange-300"
                  : "border-white/10 bg-white/[0.02] text-muted-foreground",
              )}
            >
              {m}
            </button>
          ))}
        </div>
      </div>

      <div>
        <Label className="text-xs text-muted-foreground">Dias da semana</Label>
        <div className="mt-1.5 flex flex-wrap gap-1.5">
          {DAYS_OF_WEEK.map((d) => (
            <button
              key={d.id}
              type="button"
              onClick={() =>
                onChange({ ...turma, selectedDays: toggleDay(turma.selectedDays, d.id) })
              }
              className={cn(
                "rounded-full px-2.5 py-1 text-xs border transition-colors",
                turma.selectedDays.includes(d.id)
                  ? "border-orange-500/50 bg-orange-500/15 text-orange-300"
                  : "border-white/10 bg-white/[0.02] text-muted-foreground",
              )}
            >
              {d.short}
            </button>
          ))}
        </div>
      </div>

      <div className="grid grid-cols-2 gap-2">
        <div>
          <Label className="text-xs text-muted-foreground">Início</Label>
          <Select
            value={turma.startTime}
            onValueChange={(v) => onChange({ ...turma, startTime: v })}
          >
            <SelectTrigger className="h-9 mt-1">
              <SelectValue />
            </SelectTrigger>
            <SelectContent>
              {TIME_OPTIONS.map((t) => (
                <SelectItem key={t} value={t}>
                  {t}
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        </div>
        <div>
          <Label className="text-xs text-muted-foreground">Fim</Label>
          <Select value={turma.endTime} onValueChange={(v) => onChange({ ...turma, endTime: v })}>
            <SelectTrigger className="h-9 mt-1">
              <SelectValue />
            </SelectTrigger>
            <SelectContent>
              {TIME_OPTIONS.map((t) => (
                <SelectItem key={t} value={t}>
                  {t}
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        </div>
      </div>

      <div>
        <Label className="text-xs text-muted-foreground">Público</Label>
        <div className="mt-1.5 flex flex-wrap gap-1.5">
          {TARGET_AUDIENCES.map((t) => (
            <button
              key={t}
              type="button"
              onClick={() =>
                onChange({
                  ...turma,
                  selectedTargets: selectSingle(turma.selectedTargets, t),
                  target: t,
                })
              }
              className={cn(
                "rounded-full px-3 py-1 text-xs border transition-colors",
                turma.selectedTargets.includes(t)
                  ? "border-orange-500/50 bg-orange-500/15 text-orange-300"
                  : "border-white/10 bg-white/[0.02] text-muted-foreground",
              )}
            >
              {t}
            </button>
          ))}
        </div>
      </div>

      <div>
        <Label className="text-xs text-muted-foreground">Gênero</Label>
        <div className="mt-1.5 flex flex-wrap gap-1.5">
          {GENDERS.map((g) => (
            <button
              key={g}
              type="button"
              onClick={() =>
                onChange({
                  ...turma,
                  selectedGenders: selectSingle(turma.selectedGenders, g),
                })
              }
              className={cn(
                "rounded-full px-3 py-1 text-xs border transition-colors",
                turma.selectedGenders.includes(g)
                  ? "border-orange-500/50 bg-orange-500/15 text-orange-300"
                  : "border-white/10 bg-white/[0.02] text-muted-foreground",
              )}
            >
              {g}
            </button>
          ))}
        </div>
      </div>

      <Button
        type="button"
        onClick={onConfirm}
        disabled={busy || !valid}
        className="w-full rounded-full bg-orange-500 hover:bg-orange-600"
      >
        Criar turma
      </Button>
    </div>
  );
}
