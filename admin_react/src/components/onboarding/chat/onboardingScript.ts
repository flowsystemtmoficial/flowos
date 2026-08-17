import { validateFoundedYearInput } from "@/lib/landingStats";
import { STEP_META } from "../useOnboardingFlow";
import type {
  ChatContext,
  OnboardingDraft,
  ScriptTurn,
  StepScript,
  ValidationResult,
} from "./types";

const PLAN_NAME_SUGGESTIONS = ["Mensalidade Padrão", "Plano Fundamental", "Plano Ilimitado"];

const MODALITY_SUGGESTIONS = ["Jiu-Jitsu", "Muay Thai", "Boxe", "Karatê"];

function formatBrl(value: number) {
  return new Intl.NumberFormat("pt-BR", {
    style: "currency",
    currency: "BRL",
  }).format(Number.isFinite(value) ? value : 0);
}

function formatModuleSummary(ctx: ChatContext): string {
  const { modulePrefs } = ctx.draft;
  const labels: string[] = [];
  if (modulePrefs.storeEnabled) labels.push("Loja");
  if (modulePrefs.siteEnabled) labels.push("Site");
  if (modulePrefs.sponsorsEnabled) labels.push("Patrocinadores");
  if (modulePrefs.eventsEnabled) labels.push("Eventos");
  return labels.length > 0
    ? `Módulos ativados: ${labels.join(", ")}`
    : "Nenhum módulo opcional ativado";
}

function parseAmount(raw: string): number | null {
  const digits = raw.replace(/\D/g, "");
  if (!digits) return null;
  const amount = Number(digits);
  return amount > 0 ? amount : null;
}

function validatePhone(input: string, ctx: ChatContext): ValidationResult {
  const phone = input.replace(/\D/g, "");
  if (phone.length < 10) {
    return { ok: false, error: "Informe um telefone válido com DDD (mínimo 10 dígitos)." };
  }
  return {
    ok: true,
    userDisplay: input.trim(),
    patch: {
      settingsForm: { ...ctx.draft.settingsForm, phone: input.trim() },
    },
    nextSubStep: "settings_year",
  };
}

function validateYear(input: string, ctx: ChatContext): ValidationResult {
  const check = validateFoundedYearInput(input.trim());
  if (!check.ok) return { ok: false, error: check.message };
  return {
    ok: true,
    userDisplay: String(check.year),
    patch: {
      settingsForm: { ...ctx.draft.settingsForm, foundedYear: String(check.year) },
    },
    nextSubStep: "settings_address",
  };
}

export const ONBOARDING_SCRIPTS: StepScript[] = [
  {
    stepId: "welcome",
    summaryMessage: () => "Configuração iniciada.",
    turns: [
      {
        id: "welcome_intro",
        botMessage: (ctx) =>
          `Olá${ctx.ctName ? `, ${ctx.ctName}` : ""}! 👋\n\nSou o assistente do FitFlow. Vamos configurar sua academia em poucos minutos — planos, turmas e link de cadastro.\n\nPronto para começar?`,
        inputMode: "quick_reply",
        quickReplies: [{ label: "Vamos começar!", value: "start" }],
        validate: () => ({
          ok: true,
          userDisplay: "Vamos começar!",
        }),
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "notifications",
    summaryMessage: () => "Preferências de notificação salvas.",
    turns: [
      {
        id: "notifications_widget",
        botMessage:
          "Como prefere ser avisado? Ajuste os canais abaixo — você pode mudar depois em Configurações.",
        inputMode: "widget",
        widget: "notifications",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "modules",
    summaryMessage: (ctx) => formatModuleSummary(ctx),
    turns: [
      {
        id: "modules_widget",
        botMessage:
          "Quais módulos você quer ativar agora? Você pode mudar depois nas configurações.",
        inputMode: "widget",
        widget: "modules",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "plan",
    summaryMessage: (ctx) => {
      if (ctx.draft.createdPlanNames.length > 0) {
        return `Planos criados: ${ctx.draft.createdPlanNames.join(", ")}`;
      }
      return ctx.draft.draftPlanName
        ? `Plano criado: ${ctx.draft.draftPlanName} (${formatBrl(ctx.draft.draftPlanAmount)})`
        : "Plano financeiro configurado.";
    },
    skipIf: (ctx) => ctx.inferredDone.includes("plan") || ctx.mergedDone.includes("plan"),
    turns: [
      {
        id: "plan_name",
        botMessage: (ctx) =>
          ctx.draft.createdPlanNames.length > 0
            ? "Qual o nome do próximo plano?"
            : "Vamos criar seu primeiro plano financeiro. Qual o nome? (ex: Mensalidade Padrão)",
        inputMode: "quick_reply",
        allowTextWithQuickReplies: true,
        quickReplies: PLAN_NAME_SUGGESTIONS.map((name) => ({ label: name, value: name })),
        validate: (input) => {
          const name = input.trim();
          if (!name) return { ok: false, error: "Informe um nome para o plano." };
          return {
            ok: true,
            userDisplay: name,
            patch: { draftPlanName: name },
            nextSubStep: "plan_amount",
          };
        },
      },
      {
        id: "plan_amount",
        botMessage: "Qual o valor da mensalidade?",
        inputMode: "quick_reply",
        allowTextWithQuickReplies: true,
        quickReplies: [
          { label: "R$ 79", value: "79" },
          { label: "R$ 99", value: "99" },
          { label: "R$ 149", value: "149" },
          { label: "R$ 199", value: "199" },
        ],
        validate: (input) => {
          const amount = parseAmount(input);
          if (!amount) return { ok: false, error: "Informe um valor válido (ex: 99 ou R$ 99)." };
          return {
            ok: true,
            userDisplay: formatBrl(amount),
            patch: { draftPlanAmount: amount },
            nextSubStep: "plan_type",
          };
        },
      },
      {
        id: "plan_type",
        botMessage: "Esse plano é cobrado mensalmente ou por dia?",
        inputMode: "quick_reply",
        quickReplies: [
          { label: "Mensal", value: "monthly" },
          { label: "Diário", value: "daily" },
        ],
        validate: (input) => {
          const type = input === "daily" ? "daily" : "monthly";
          return {
            ok: true,
            userDisplay: type === "monthly" ? "Mensal" : "Diário",
            patch: { draftPlanType: type },
            nextSubStep: "plan_confirm",
          };
        },
      },
      {
        id: "plan_confirm",
        botMessage: (ctx) =>
          `Confira o plano:\n\n• Nome: ${ctx.draft.draftPlanName}\n• Valor: ${formatBrl(ctx.draft.draftPlanAmount)}\n• Tipo: ${ctx.draft.draftPlanType === "monthly" ? "Mensal" : "Diário"}`,
        inputMode: "widget",
        widget: "plan_confirm",
      },
      {
        id: "plan_add_more",
        botMessage: (ctx) =>
          `Plano "${ctx.draft.draftPlanName}" criado com sucesso! Quer cadastrar mais algum?`,
        inputMode: "quick_reply",
        quickReplies: [
          { label: "Adicionar outro plano", value: "add_another" },
          { label: "Continuar", value: "continue" },
        ],
      },
    ],
  },
  {
    stepId: "modalidades",
    summaryMessage: (ctx) =>
      ctx.modalities.length > 0
        ? `Modalidades: ${ctx.modalities.join(", ")}`
        : "Modalidades configuradas.",
    skipIf: (ctx) =>
      ctx.inferredDone.includes("modalidades") || ctx.mergedDone.includes("modalidades"),
    turns: [
      {
        id: "modalities_widget",
        botMessage:
          "Quais modalidades seu Unidade oferece? Adicione pelo menos uma — elas aparecem nas turmas e no site.",
        inputMode: "widget",
        widget: "modalities",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "turma",
    summaryMessage: () => "Primeira turma criada.",
    skipIf: (ctx) => ctx.inferredDone.includes("turma") || ctx.mergedDone.includes("turma"),
    turns: [
      {
        id: "turma_widget",
        botMessage: (ctx) =>
          `Agora vamos criar sua primeira turma${ctx.modalities.length ? ` (${ctx.modalities.join(", ")})` : ""}. Preencha os detalhes abaixo:`,
        inputMode: "widget",
        widget: "turma",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "settings",
    summaryMessage: (ctx) =>
      ctx.draft.settingsForm.phone
        ? `Dados salvos — tel. ${ctx.draft.settingsForm.phone}`
        : "Dados da academia salvos.",
    skipIf: (ctx) => ctx.inferredDone.includes("settings") || ctx.mergedDone.includes("settings"),
    turns: [
      {
        id: "settings_phone",
        botMessage: "Qual o telefone/WhatsApp da academia? (com DDD)",
        inputMode: "text",
        validate: validatePhone,
      },
      {
        id: "settings_year",
        botMessage: "Em que ano a academia foi fundada?",
        inputMode: "text",
        validate: validateYear,
      },
      {
        id: "settings_address",
        botMessage: 'Qual o endereço? (opcional — digite "pular" para ignorar)',
        inputMode: "quick_reply",
        allowTextWithQuickReplies: true,
        quickReplies: [{ label: "Pular", value: "skip" }],
        validate: (input, ctx) => {
          if (input.trim().toLowerCase() === "skip" || input.trim().toLowerCase() === "pular") {
            return {
              ok: true,
              userDisplay: "Pular",
              nextSubStep: "settings_social",
            };
          }
          return {
            ok: true,
            userDisplay: input.trim(),
            patch: {
              settingsForm: { ...ctx.draft.settingsForm, address: input.trim() },
            },
            nextSubStep: "settings_social",
          };
        },
      },
      {
        id: "settings_social",
        botMessage: 'Redes sociais? Envie no formato @instagram ou digite "pular".',
        inputMode: "quick_reply",
        allowTextWithQuickReplies: true,
        quickReplies: [{ label: "Pular", value: "skip" }],
        validate: (input, ctx) => {
          if (input.trim().toLowerCase() === "skip" || input.trim().toLowerCase() === "pular") {
            return {
              ok: true,
              userDisplay: "Pular",
              nextSubStep: "settings_logo",
            };
          }
          const ig = input.trim().replace(/^@/, "");
          return {
            ok: true,
            userDisplay: `@${ig}`,
            patch: {
              settingsForm: { ...ctx.draft.settingsForm, instagram: ig },
            },
            nextSubStep: "settings_logo",
          };
        },
      },
      {
        id: "settings_logo",
        botMessage: "Quer enviar a logo da academia agora? (opcional)",
        inputMode: "widget",
        widget: "logo_upload",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "share",
    summaryMessage: () => "Link de cadastro compartilhado.",
    turns: [
      {
        id: "share_widget",
        botMessage: (ctx) =>
          `Tudo pronto! 🎉\n\nCompartilhe este link para os alunos se cadastrarem:\n\n${ctx.inviteLink}`,
        inputMode: "widget",
        widget: "share",
        isLastInStep: true,
      },
    ],
  },
];

export function getStepScript(stepId: string): StepScript | undefined {
  return ONBOARDING_SCRIPTS.find((s) => s.stepId === stepId);
}

export function getFirstTurnId(stepId: string, ctx: ChatContext): string {
  const script = getStepScript(stepId);
  if (!script) return "";
  const turn = script.turns.find((t) => !t.skipIf?.(ctx));
  return turn?.id ?? script.turns[0]?.id ?? "";
}

export function getTurn(stepId: string, turnId: string): ScriptTurn | undefined {
  return getStepScript(stepId)?.turns.find((t) => t.id === turnId) as ScriptTurn | undefined;
}

export function resolveBotMessage(turn: ScriptTurn, ctx: ChatContext): string {
  return typeof turn.botMessage === "function" ? turn.botMessage(ctx) : turn.botMessage;
}

export function resolveQuickReplies(
  turn: ScriptTurn,
  ctx: ChatContext,
): { label: string; value: string }[] {
  if (!turn.quickReplies) return [];
  return typeof turn.quickReplies === "function" ? turn.quickReplies(ctx) : turn.quickReplies;
}

export function getStepIndex(stepId: string): number {
  return STEP_META.findIndex((s) => s.id === stepId);
}

export function getCompletedSummary(stepId: string, ctx: ChatContext): string {
  const script = getStepScript(stepId);
  return script?.summaryMessage(ctx) ?? STEP_META.find((s) => s.id === stepId)?.short ?? stepId;
}

export function getActiveTurns(stepId: string, ctx: ChatContext): ScriptTurn[] {
  const script = getStepScript(stepId);
  if (!script) return [];
  if (script.skipIf?.(ctx)) return [];
  return script.turns.filter((t) => !t.skipIf?.(ctx)) as ScriptTurn[];
}

export function getTurnIndex(stepId: string, turnId: string, ctx: ChatContext): number {
  const turns = getActiveTurns(stepId, ctx);
  return turns.findIndex((t) => t.id === turnId);
}

export function getNextTurnId(
  stepId: string,
  currentTurnId: string,
  ctx: ChatContext,
): string | null {
  const turns = getActiveTurns(stepId, ctx);
  const idx = turns.findIndex((t) => t.id === currentTurnId);
  if (idx < 0 || idx >= turns.length - 1) return null;
  return turns[idx + 1].id;
}

export function isStepSkippable(stepId: string, ctx: ChatContext): boolean {
  const script = getStepScript(stepId);
  return script?.skipIf?.(ctx) ?? false;
}

export const MODALITY_QUICK_SUGGESTIONS = MODALITY_SUGGESTIONS;

/** Reconstrói resposta do usuário a partir do rascunho quando não há histórico persistido. */
export function reconstructUserReply(
  turnId: string,
  ctx: ChatContext,
  stepCompleted = false,
): string | null {
  const { draft } = ctx;

  switch (turnId) {
    case "welcome_intro":
      return stepCompleted ? "Vamos começar!" : null;
    case "notifications_widget":
      return stepCompleted ? "Preferências salvas" : null;
    case "modules_widget":
      return stepCompleted ? formatModuleSummary(ctx) : null;
    case "plan_name":
      return draft.draftPlanName.trim() || null;
    case "plan_amount":
      return draft.draftPlanAmount > 0 ? formatBrl(draft.draftPlanAmount) : null;
    case "plan_type":
      return draft.draftPlanType === "daily" ? "Diário" : "Mensal";
    case "plan_confirm":
      return stepCompleted ? "Criar plano" : null;
    case "plan_add_more":
      return stepCompleted ? "Continuar" : null;
    case "modalities_widget":
      return draft.modalitiesList.length > 0 ? draft.modalitiesList.join(", ") : null;
    case "turma_widget": {
      const t = draft.turmaForm;
      return t.selectedModalities.length > 0 ? `Turma: ${t.selectedModalities.join(" + ")}` : null;
    }
    case "settings_phone":
      return draft.settingsForm.phone.trim() || null;
    case "settings_year":
      return draft.settingsForm.foundedYear.trim() || null;
    case "settings_address":
      return draft.settingsForm.address.trim() || (stepCompleted ? "Pular" : null);
    case "settings_social":
      return draft.settingsForm.instagram.trim()
        ? `@${draft.settingsForm.instagram.replace(/^@/, "")}`
        : stepCompleted
          ? "Pular"
          : null;
    case "settings_logo":
      return stepCompleted ? (draft.settingsForm.logo ? "Continuar" : "Pular") : null;
    case "share_widget":
      return draft.shareAck ? "Concluir configuração" : null;
    default:
      return null;
  }
}
