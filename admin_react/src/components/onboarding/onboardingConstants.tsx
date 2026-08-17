import type { ReactNode } from "react";
import * as React from "react";
import { HelpCircle } from "lucide-react";
import { Label } from "@/components/ui/label";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";

export const DAYS_OF_WEEK = [
  { id: 1, label: "Segunda-feira", short: "Seg" },
  { id: 2, label: "Terça-feira", short: "Ter" },
  { id: 3, label: "Quarta-feira", short: "Qua" },
  { id: 4, label: "Quinta-feira", short: "Qui" },
  { id: 5, label: "Sexta-feira", short: "Sex" },
  { id: 6, label: "Sábado", short: "Sáb" },
  { id: 0, label: "Domingo", short: "Dom" },
];

export const TARGET_AUDIENCES = ["Infantil", "Juvenil", "Adulto", "Misto"];
export const GENDERS = ["Feminino", "Masculino", "Misto"];

export const TIME_OPTIONS = Array.from({ length: 48 }, (_, i) => {
  const hours = Math.floor(i / 2)
    .toString()
    .padStart(2, "0");
  const minutes = i % 2 === 0 ? "00" : "30";
  return `${hours}:${minutes}`;
});

export const STEP_META: {
  id: string;
  title: string;
  short: string;
  description: string;
}[] = [
  {
    id: "welcome",
    title: "Bem-vindo ao FitFlow",
    short: "Visão geral",
    description: "Conheça a plataforma e o que vamos configurar nos próximos passos.",
  },
  {
    id: "notifications",
    title: "Preferências de notificações",
    short: "Notificações",
    description: "Defina como deseja ser avisado sobre cobranças e novidades.",
  },
  {
    id: "modules",
    title: "Ativar módulos",
    short: "Módulos",
    description: "Escolha quais módulos opcionais deseja usar na sua academia.",
  },
  {
    id: "plan",
    title: "Cadastrar um plano financeiro",
    short: "Plano",
    description: "Crie um valor de mensalidade padrão que poderá ser vinculado aos alunos.",
  },
  {
    id: "modalidades",
    title: "Cadastrar modalidades",
    short: "Modalidades",
    description: "Defina as artes marciais do seu Unidade — usadas nas turmas e na seção do site.",
  },
  {
    id: "turma",
    title: "Cadastrar uma turma",
    short: "Turma",
    description: "Sua primeira turma aparece nos cadastros e na landing.",
  },
  {
    id: "settings",
    title: "Concluir configurações da academia",
    short: "Dados da academia",
    description:
      "Telefone, ano de abertura e presença digital para alunos encontrarem você e o site se preencher sozinho.",
  },
  {
    id: "share",
    title: "Compartilhar o link de cadastro",
    short: "Compartilhar",
    description: "Gere um link de cadastro para enviar no grupo dos alunos.",
  },
];

export const LAST_STEP_IDX = STEP_META.length - 1;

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

export const SCROLLABLE_ONBOARDING_STEPS = new Set([
  "welcome",
  "notifications",
  "modules",
  "plan",
  "modalidades",
  "turma",
  "settings",
  "share",
]);

/** Passos com hero integrado (sem bloco duplicado de título/progresso). */
export const STEPS_WITH_INTEGRATED_HEADER = new Set([
  "welcome",
  "notifications",
  "modules",
  "plan",
  "modalidades",
  "turma",
  "settings",
  "share",
]);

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
            className="text-muted-foreground hover:text-orange-400 transition-colors rounded-full outline-none ring-offset-background focus-visible:ring-2 focus-visible:ring-ring"
            onClick={(event) => {
              event.preventDefault();
            }}
          >
            <HelpCircle className="w-3.5 h-3.5" />
          </button>
        </TooltipTrigger>
        <TooltipContent className="max-w-xs text-sm leading-snug">{tooltip}</TooltipContent>
      </Tooltip>
    </div>
  );
}
