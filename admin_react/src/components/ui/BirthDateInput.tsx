import { useEffect, useMemo, useState } from "react";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { cn } from "@/lib/utils";

export type BirthDateInputProps = {
  id?: string;
  value: string;
  onChange: (isoOrEmpty: string) => void;
  disabled?: boolean;
  required?: boolean;
  className?: string;
  inputClassName?: string;
};

type Parts = { day: string; month: string; year: string };

const ISO_REGEX = /^(\d{4})-(\d{2})-(\d{2})$/;
const MIN_YEAR = 1950;

const MONTHS = Array.from({ length: 12 }, (_, i) => i + 1);

function getCurrentYear(): number {
  return new Date().getFullYear();
}

function getYears(): number[] {
  const current = getCurrentYear();
  return Array.from({ length: current - MIN_YEAR + 1 }, (_, i) => current - i);
}

function parseIsoToParts(iso: string): Parts {
  const m = ISO_REGEX.exec(iso.trim());
  if (!m) return { day: "", month: "", year: "" };
  return {
    year: m[1],
    month: String(Number(m[2])),
    day: String(Number(m[3])),
  };
}

function pad2(value: string): string {
  if (!value) return "";
  if (value.length === 1) return `0${value}`;
  return value;
}

function getMaxDay(parts: Parts): number {
  const month = Number(parts.month);
  const year = Number(parts.year);
  if (parts.month && parts.year.length === 4 && month >= 1 && month <= 12) {
    return new Date(year, month, 0).getDate();
  }
  return 31;
}

function isValidDate(year: number, month: number, day: number): boolean {
  if (Number.isNaN(year) || Number.isNaN(month) || Number.isNaN(day)) return false;
  if (year < MIN_YEAR || year > getCurrentYear()) return false;
  if (month < 1 || month > 12) return false;
  if (day < 1 || day > 31) return false;
  const date = new Date(year, month - 1, day);
  return date.getFullYear() === year && date.getMonth() === month - 1 && date.getDate() === day;
}

function composeIso(parts: Parts): string {
  if (parts.day.length === 0 || parts.month.length === 0 || parts.year.length !== 4) {
    return "";
  }
  const day = Number(parts.day);
  const month = Number(parts.month);
  const year = Number(parts.year);
  if (!isValidDate(year, month, day)) return "";
  return `${parts.year}-${pad2(parts.month)}-${pad2(parts.day)}`;
}

function clearInvalidDay(parts: Parts): Parts {
  if (!parts.day || !parts.month || parts.year.length !== 4) return parts;
  const day = Number(parts.day);
  const month = Number(parts.month);
  const year = Number(parts.year);
  const maxDay = new Date(year, month, 0).getDate();
  if (day > maxDay) return { ...parts, day: "" };
  return parts;
}

export function BirthDateInput({
  id,
  value,
  onChange,
  disabled,
  required,
  className,
  inputClassName,
}: BirthDateInputProps) {
  const [parts, setParts] = useState<Parts>(() => parseIsoToParts(value));

  const years = useMemo(() => getYears(), []);
  const maxDay = getMaxDay(parts);
  const dayOptions = useMemo(() => Array.from({ length: maxDay }, (_, i) => i + 1), [maxDay]);

  useEffect(() => {
    const externalIso = value.trim();
    const currentIso = composeIso(parts);
    if (externalIso === currentIso) return;
    if (externalIso === "") {
      if (parts.day || parts.month || parts.year) {
        setParts({ day: "", month: "", year: "" });
      }
      return;
    }
    const next = parseIsoToParts(externalIso);
    if (next.day || next.month || next.year) {
      setParts(next);
    }
  }, [value]);

  const emit = (next: Parts) => {
    setParts(next);
    onChange(composeIso(next));
  };

  const handleSelect = (field: keyof Parts, selected: string) => {
    let next: Parts = { ...parts, [field]: selected };
    if (field === "month" || field === "year") {
      next = clearInvalidDay(next);
    }
    emit(next);
  };

  const triggerClass = cn("tabular-nums", inputClassName);

  return (
    <div
      className={cn("grid grid-cols-[1fr_1fr_1.4fr] gap-2", className)}
      role="group"
      aria-labelledby={id}
    >
      <Select
        value={parts.day || undefined}
        onValueChange={(v) => handleSelect("day", v)}
        disabled={disabled}
        required={required}
      >
        <SelectTrigger id={id} aria-label="Dia" className={triggerClass}>
          <SelectValue placeholder="Dia" />
        </SelectTrigger>
        <SelectContent className="max-h-60">
          {dayOptions.map((d) => (
            <SelectItem key={d} value={String(d)}>
              {pad2(String(d))}
            </SelectItem>
          ))}
        </SelectContent>
      </Select>

      <Select
        value={parts.month || undefined}
        onValueChange={(v) => handleSelect("month", v)}
        disabled={disabled}
        required={required}
      >
        <SelectTrigger aria-label="Mês" className={triggerClass}>
          <SelectValue placeholder="Mês" />
        </SelectTrigger>
        <SelectContent className="max-h-60">
          {MONTHS.map((m) => (
            <SelectItem key={m} value={String(m)}>
              {pad2(String(m))}
            </SelectItem>
          ))}
        </SelectContent>
      </Select>

      <Select
        value={parts.year || undefined}
        onValueChange={(v) => handleSelect("year", v)}
        disabled={disabled}
        required={required}
      >
        <SelectTrigger aria-label="Ano" className={triggerClass}>
          <SelectValue placeholder="Ano" />
        </SelectTrigger>
        <SelectContent className="max-h-60">
          {years.map((y) => (
            <SelectItem key={y} value={String(y)}>
              {y}
            </SelectItem>
          ))}
        </SelectContent>
      </Select>
    </div>
  );
}
