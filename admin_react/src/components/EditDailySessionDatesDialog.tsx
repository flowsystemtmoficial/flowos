import { useEffect, useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { Calendar, Loader2, Plus, Trash2 } from "lucide-react";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { getPackSessionMinDate } from "@/lib/calendar-date";

type Props = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  token: string;
  studentId: Id<"members">;
  studentName: string;
  initialDates: string[];
  onSaved?: () => void;
};

export function EditDailySessionDatesDialog({
  open,
  onOpenChange,
  token,
  studentId,
  studentName,
  initialDates,
  onSaved,
}: Props) {
  const updateDates = useMutation(api.members.updateDailySessionDates);
  const [dates, setDates] = useState<string[]>([]);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const minDate = getPackSessionMinDate();

  useEffect(() => {
    if (open) {
      const sorted = [...initialDates].sort();
      setDates(sorted.length >= 2 ? sorted : sorted.length === 1 ? [sorted[0]!, ""] : ["", ""]);
      setError(null);
    }
  }, [open, initialDates]);

  const addDate = () => {
    if (dates.length >= 12) return;
    setDates((prev) => [...prev, ""]);
  };

  const removeDate = (index: number) => {
    if (dates.length <= 2) return;
    setDates((prev) => prev.filter((_, i) => i !== index));
  };

  const updateDate = (index: number, value: string) => {
    setDates((prev) => prev.map((d, i) => (i === index ? value : d)));
  };

  const handleSave = async () => {
    const filled = dates.map((d) => d.trim()).filter(Boolean);
    setSaving(true);
    setError(null);
    try {
      await updateDates({ token, studentId, sessionDates: filled });
      onSaved?.();
      onOpenChange(false);
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : "Não foi possível salvar as datas.");
    } finally {
      setSaving(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="bg-card border-card-border text-foreground sm:max-w-md">
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2 text-lg">
            <Calendar className="h-5 w-5 text-orange-500" />
            Datas de treino
          </DialogTitle>
          <DialogDescription className="text-muted-foreground">
            Ajuste as aulas do pacote de{" "}
            <span className="font-medium text-foreground">{studentName}</span>. Mínimo 2 datas; cada
            uma pode ser até 60 dias no passado.
          </DialogDescription>
        </DialogHeader>

        <div className="space-y-3 py-2">
          {dates.map((date, index) => (
            <div key={index} className="flex items-end gap-2">
              <div className="flex-1 space-y-1.5">
                <Label htmlFor={`session-date-${index}`} className="text-xs text-muted-foreground">
                  Aula {index + 1}
                </Label>
                <Input
                  id={`session-date-${index}`}
                  type="date"
                  min={minDate}
                  value={date}
                  onChange={(e) => updateDate(index, e.target.value)}
                  className="bg-background border-card-border"
                />
              </div>
              <Button
                type="button"
                variant="ghost"
                size="icon"
                className="shrink-0 text-muted-foreground hover:text-red-400"
                disabled={dates.length <= 2}
                onClick={() => removeDate(index)}
                aria-label="Remover data"
              >
                <Trash2 className="h-4 w-4" />
              </Button>
            </div>
          ))}
          {dates.length < 12 && (
            <Button type="button" variant="outline" size="sm" className="w-full" onClick={addDate}>
              <Plus className="h-4 w-4 mr-2" />
              Adicionar data
            </Button>
          )}
          {error && <p className="text-sm text-red-400">{error}</p>}
        </div>

        <DialogFooter className="gap-2 sm:gap-0">
          <Button
            type="button"
            variant="ghost"
            onClick={() => onOpenChange(false)}
            disabled={saving}
          >
            Cancelar
          </Button>
          <Button type="button" onClick={handleSave} disabled={saving}>
            {saving ? <Loader2 className="h-4 w-4 animate-spin" /> : "Salvar datas"}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
