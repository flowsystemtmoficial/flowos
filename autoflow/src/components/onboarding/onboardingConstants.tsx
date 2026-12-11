import type { ReactNode } from "react";
import * as React from "react";
import { HelpCircle } from "lucide-react";
import { Label } from "@/components/ui/label";
import {
  Tooltip,
  TooltipContent,
  TooltipTrigger,
} from "@/components/ui/tooltip";

export const STEP_META: {
  id: string;
  title: string;
  short: string;
  description: string;
}[] = [
  {
    id: "welcome",
    title: "Bem-vindo ao AutoFlow",
    short: "Boas-vindas",
    description:
      "Vamos configurar sua operação de veículos em poucas mensagens.",
  },
  {
    id: "first_vehicle",
    title: "Seu primeiro veículo",
    short: "Veículo",
    description:
      "Cadastre o primeiro veículo do estoque — leilão ou fornecedor.",
  },
];

export const LAST_STEP_IDX = STEP_META.length - 1;

export type OnboardingStepId = (typeof STEP_META)[number]["id"];

/** @deprecated Legado FightFlow — mantido para componentes antigos não importados no chat. */
export const DAYS_OF_WEEK = [
  { id: 1, label: "Segunda-feira", short: "Seg" },
  { id: 2, label: "Terça-feira", short: "Ter" },
  { id: 3, label: "Quarta-feira", short: "Qua" },
  { id: 4, label: "Quinta-feira", short: "Qui" },
  { id: 5, label: "Sexta-feira", short: "Sex" },
  { id: 6, label: "Sábado", short: "Sáb" },
  { id: 0, label: "Domingo", short: "Dom" },
];

export const SCROLLABLE_ONBOARDING_STEPS = new Set(STEP_META.map((s) => s.id));
export const STEPS_WITH_INTEGRATED_HEADER = new Set(STEP_META.map((s) => s.id));

/** @deprecated Legado FightFlow */
export const TARGET_AUDIENCES = ["Infantil", "Juvenil", "Adulto", "Misto"];
export const GENDERS = ["Feminino", "Masculino", "Misto"];
export const TIME_OPTIONS = Array.from({ length: 48 }, (_, i) => {
  const hours = Math.floor(i / 2)
    .toString()
    .padStart(2, "0");
  const minutes = i % 2 === 0 ? "00" : "30";
  return `${hours}:${minutes}`;
});

/** @deprecated Legado FightFlow */
export type TurmaFormState = {
  id?: string;
  name: string;
  schedule: string;
  time: string;
  startTime: string;
  endTime: string;
  selectedDays: number[];
  selectedModalities: string[];
  selectedTargets: string[];
  selectedGenders: string[];
  target: string;
  iconType: string;
  tempId?: string;
};

export function TipLabel({
  htmlFor,
  tooltip,
  children,
}: {
  htmlFor?: string;
  tooltip: string;
  children: React.ReactNode;
}) {
  return (
    <div className="flex items-center gap-1.5">
      <Label htmlFor={htmlFor}>{children}</Label>
      <Tooltip>
        <TooltipTrigger asChild>
          <button
            type="button"
            aria-label={`Ajuda: ${tooltip}`}
            tabIndex={0}
            className="text-muted-foreground hover:text-primary transition-colors rounded-full outline-none ring-offset-background focus-visible:ring-2 focus-visible:ring-ring"
            onClick={(event) => {
              event.preventDefault();
            }}
          >
            <HelpCircle className="w-3.5 h-3.5" />
          </button>
        </TooltipTrigger>
        <TooltipContent className="max-w-xs text-sm leading-snug">
          {tooltip}
        </TooltipContent>
      </Tooltip>
    </div>
  );
}
