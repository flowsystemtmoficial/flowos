import { formatCurrency } from "@/lib/utils";
import {
  clearRegistrationDraftPatch,
  hasRegistrationInProgress,
} from "@/lib/registrationChatValidation";
import { PORTAL_STEP_META } from "./portalConstants";
import { createScriptHelpers } from "@/components/chat/scriptHelpers";
import { REGISTRATION_CHAT_TURNS, reconstructRegistrationReply } from "./registrationChatTurns";
import {
  POST_REG_BANDAGE_QUESTION_TURNS,
  POST_REG_BANDAGE_OFFER_TURNS,
  POST_REG_BANDAGE_TUTORIAL_TURNS,
  reconstructPostRegistrationReply,
} from "./postRegistrationChatTurns";
import { SPONSOR_FORM_TURNS, SPONSOR_PLAN_TURNS } from "./sponsorChatTurns";
import { INSTRUCTOR_CHAT_TURNS } from "./instructorChatTurns";
import { reconstructSponsorReply } from "@/lib/sponsorChatValidation";
import { reconstructInstructorReply } from "@/lib/instructorChatValidation";
import type { PortalChatContext, PortalStepId, StepScript, ValidationResult } from "./portalTypes";

function dailyAmount(ctx: PortalChatContext): string {
  const plan = ctx.portal.dailyPlans[0];
  return plan ? formatCurrency(plan.amount) : "—";
}

export const PORTAL_SCRIPTS: StepScript[] = [
  {
    stepId: "welcome",
    summaryMessage: () => "Portal aberto.",
    turns: [
      {
        id: "welcome_intro",
        botMessage: (ctx) =>
          `Olá! 👋 Bem-vindo ao autoatendimento${ctx.portal.name ? ` da ${ctx.portal.name}` : ""}.\n\nSou seu assistente virtual. Posso ajudar com matrícula, diária, mensalidade, loja e muito mais.\n\nComo posso ajudar?`,
        inputMode: "quick_reply",
        quickReplies: [{ label: "Quero me tornar um membro", value: "member" }],
        validate: (): ValidationResult => ({
          ok: true,
          userDisplay: "Quero me tornar um membro",
          nextStepId: "member_menu",
          patch: { activeFlow: "member_menu" },
        }),
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "main_menu",
    summaryMessage: () => "Menu principal.",
    turns: [
      {
        id: "main_menu_intro",
        botMessage: () => "",
        inputMode: "quick_reply",
        quickReplies: () => [
          { label: "Site do Unidade", value: "site" },
          {
            label: "Quero me tornar um membro",
            value: "member",
            primary: true,
            description: "Aluno, instrutor ou patrocinador",
          },
        ],
        validate: (input): ValidationResult => {
          const map: Record<string, { label: string; next: PortalStepId }> = {
            site: { label: "Site do Unidade", next: "site_intro" },
            member: { label: "Quero me tornar um membro", next: "member_menu" },
          };
          const item = map[input];
          if (!item) return { ok: false, error: "Escolha uma das opções acima." };
          return {
            ok: true,
            userDisplay: item.label,
            nextStepId: item.next,
            patch: { activeFlow: item.next },
          };
        },
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "member_menu",
    summaryMessage: () => "Quero me tornar um membro.",
    turns: [
      {
        id: "member_menu_intro",
        botMessage: () => "Como você quer fazer parte da academia?",
        inputMode: "quick_reply",
        quickReplies: () => [
          { label: "Quero ser aluno", value: "student" },
          { label: "Sou instrutor", value: "instructor" },
          { label: "Quero ser Patrocinador", value: "sponsor" },
          { label: "Voltar ao menu", value: "back" },
        ],
        validate: (input): ValidationResult => {
          const map: Record<string, { label: string; next: PortalStepId }> = {
            student: { label: "Quero ser aluno", next: "student_menu" },
            instructor: { label: "Sou instrutor", next: "instructor_form" },
            sponsor: { label: "Quero ser Patrocinador", next: "sponsor_plans" },
            back: { label: "Voltar ao menu", next: "main_menu" },
          };
          const item = map[input];
          if (!item) return { ok: false, error: "Escolha uma das opções." };
          return {
            ok: true,
            userDisplay: item.label,
            nextStepId: item.next,
            patch: { activeFlow: item.next },
          };
        },
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "student_menu",
    summaryMessage: () => "Área do aluno.",
    turns: [
      {
        id: "student_menu_intro",
        botMessage: () => "Área do aluno 🥋",
        inputMode: "quick_reply",
        quickReplies: (ctx) => [
          {
            label: "Matricular-se",
            value: "registration",
            primary: true,
            description: "Primeira vez na academia",
          },
          { label: "Pagar diária", value: "daily" },
          { label: "Renovar mensalidade", value: "monthly" },
          ...(ctx.portal.storeEnabled ? [{ label: "Loja do Unidade", value: "store" }] : []),
          ...((ctx.portal.tutorialsCount ?? 0) > 0
            ? [{ label: "Tutoriais", value: "tutorials" }]
            : []),
          { label: "Voltar ao menu", value: "back" },
        ],
        validate: (input, ctx): ValidationResult => {
          const map: Record<string, { label: string; next: PortalStepId }> = {
            daily: { label: "Pagar diária", next: "daily_audience" },
            monthly: { label: "Renovar mensalidade", next: "monthly_search" },
            store: { label: "Loja do Unidade", next: "store_catalog" },
            tutorials: { label: "Tutoriais", next: "tutorials_list" },
            registration: { label: "Matricular-se", next: "registration" },
            back: { label: "Voltar ao menu", next: "main_menu" },
          };
          const item = map[input];
          if (!item) return { ok: false, error: "Escolha uma das opções." };
          if (item.next === "registration" && !hasRegistrationInProgress(ctx.draft)) {
            return {
              ok: true,
              userDisplay: item.label,
              nextStepId: item.next,
              patch: { activeFlow: item.next, ...clearRegistrationDraftPatch() },
            };
          }
          return {
            ok: true,
            userDisplay: item.label,
            nextStepId: item.next,
            patch: { activeFlow: item.next },
          };
        },
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "daily_audience",
    summaryMessage: () => "Diária iniciada.",
    turns: [
      {
        id: "daily_audience_intro",
        botMessage: (ctx) => {
          if (!ctx.portal.dailyPlans[0]) {
            return "No momento não há plano diário disponível. Fale com a recepção.";
          }
          return `Pagamento de diária 💪\n\nVocê é novo por aqui ou já tem cadastro na academia?`;
        },
        inputMode: "quick_reply",
        quickReplies: (ctx) =>
          ctx.portal.dailyPlans[0]
            ? [
                { label: "Novo pagamento", value: "new" },
                { label: "Já tenho cadastro", value: "existing" },
                { label: "Voltar", value: "back" },
              ]
            : [{ label: "Voltar ao menu", value: "back" }],
        skipIf: (ctx) => !ctx.portal.dailyPlans[0],
        validate: (input): ValidationResult => {
          if (input === "back") {
            return { ok: true, userDisplay: "Voltar", nextStepId: "student_menu" };
          }
          if (input === "new") {
            return {
              ok: true,
              userDisplay: "Novo pagamento",
              nextStepId: "daily_type",
              patch: { dailyLookupMode: "new" },
            };
          }
          if (input === "existing") {
            return {
              ok: true,
              userDisplay: "Já tenho cadastro",
              nextStepId: "daily_search",
              patch: { dailyLookupMode: "existing" },
            };
          }
          return { ok: false, error: "Escolha uma opção." };
        },
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "daily_type",
    summaryMessage: () => "Tipo de diária escolhido.",
    turns: [
      {
        id: "daily_type_intro",
        botMessage: (ctx) =>
          `Qual tipo de diária?\n\n• 1 diária — uma aula avulsa (${dailyAmount(ctx)})\n• Várias aulas — pacote com datas escolhidas`,
        inputMode: "quick_reply",
        quickReplies: [
          { label: "1 diária", value: "single" },
          { label: "Várias aulas", value: "pack" },
          { label: "Voltar", value: "back" },
        ],
        validate: (input): ValidationResult => {
          if (input === "back") {
            return { ok: true, userDisplay: "Voltar", nextStepId: "daily_audience" };
          }
          if (input === "single" || input === "pack") {
            return {
              ok: true,
              userDisplay: input === "single" ? "1 diária" : "Várias aulas",
              nextStepId: "daily_form",
              patch: { dailyMode: input },
            };
          }
          return { ok: false, error: "Escolha uma opção." };
        },
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "daily_form",
    summaryMessage: (ctx) =>
      ctx.draft.dailyName.trim()
        ? `Diária: ${ctx.draft.dailyName.trim()}`
        : "Dados da diária preenchidos.",
    turns: [
      {
        id: "daily_form_widget",
        botMessage: (ctx) =>
          ctx.draft.dailyMode === "pack"
            ? "Preencha seus dados e escolha as datas de cada treino do pacote."
            : "Informe seus dados para pagar uma diária avulsa.",
        inputMode: "widget",
        widget: "daily_pass",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "daily_search",
    summaryMessage: () => "Busca de cadastro para diária.",
    turns: [
      {
        id: "daily_search_widget",
        botMessage: "Busque seu nome cadastrado na academia para continuar com o pagamento.",
        inputMode: "widget",
        widget: "student_search",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "daily_checkout",
    summaryMessage: () => "Checkout diária.",
    turns: [
      {
        id: "daily_checkout_widget",
        botMessage: "Confirme os dados e prossiga com o pagamento.",
        inputMode: "widget",
        widget: "pix_checkout",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "monthly_search",
    summaryMessage: () => "Busca mensalidade.",
    turns: [
      {
        id: "monthly_search_widget",
        botMessage:
          "Renovação de mensalidade 📅\n\nDigite seu nome completo para encontrarmos seu cadastro.",
        inputMode: "widget",
        widget: "student_search",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "monthly_confirm",
    summaryMessage: () => "Mensalidade confirmada.",
    turns: [
      {
        id: "monthly_confirm_widget",
        botMessage: "Confira seus dados e confirme para gerar o pagamento.",
        inputMode: "widget",
        widget: "student_search",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "monthly_checkout",
    summaryMessage: () => "Pagamento mensalidade.",
    turns: [
      {
        id: "monthly_checkout_widget",
        botMessage: "Prossiga com o pagamento da mensalidade.",
        inputMode: "widget",
        widget: "pix_checkout",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "registration",
    summaryMessage: (ctx) =>
      ctx.draft.registrationComplete ? "Matrícula concluída." : "Matrícula iniciada.",
    turns: REGISTRATION_CHAT_TURNS,
  },
  {
    stepId: "post_reg_bandage_question",
    summaryMessage: () => "Pós-matrícula — bandagem.",
    turns: POST_REG_BANDAGE_QUESTION_TURNS,
  },
  {
    stepId: "post_reg_bandage_offer",
    summaryMessage: () => "Oferta de bandagem.",
    turns: POST_REG_BANDAGE_OFFER_TURNS,
  },
  {
    stepId: "post_reg_bandage_tutorial",
    summaryMessage: () => "Tutorial de bandagem.",
    turns: POST_REG_BANDAGE_TUTORIAL_TURNS,
  },
  {
    stepId: "store_catalog",
    summaryMessage: () => "Loja aberta.",
    turns: [
      {
        id: "store_catalog_widget",
        botMessage: "Confira os produtos oficiais da academia e monte seu pedido.",
        inputMode: "widget",
        widget: "store",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "store_audience",
    summaryMessage: () => "Perfil do comprador.",
    turns: [
      {
        id: "store_audience_widget",
        botMessage: "Você é aluno da academia ou cliente externo?",
        inputMode: "widget",
        widget: "store",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "store_buyer",
    summaryMessage: () => "Dados do comprador.",
    turns: [
      {
        id: "store_buyer_widget",
        botMessage: "Informe seus dados para o pedido.",
        inputMode: "widget",
        widget: "store",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "store_payment",
    summaryMessage: () => "Pagamento loja.",
    turns: [
      {
        id: "store_payment_widget",
        botMessage: "Escolha a forma de pagamento e finalize seu pedido.",
        inputMode: "widget",
        widget: "store",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "instructor_form",
    summaryMessage: (ctx) =>
      ctx.draft.instructorComplete ? "Cadastro de instrutor concluído." : "Cadastro de instrutor.",
    turns: INSTRUCTOR_CHAT_TURNS,
  },
  {
    stepId: "sponsor_plans",
    summaryMessage: () => "Planos de patrocínio.",
    turns: SPONSOR_PLAN_TURNS,
  },
  {
    stepId: "sponsor_form",
    summaryMessage: () => "Dados do patrocinador.",
    turns: SPONSOR_FORM_TURNS,
  },
  {
    stepId: "sponsor_checkout",
    summaryMessage: () => "Pagamento patrocínio.",
    turns: [
      {
        id: "sponsor_checkout_widget",
        botMessage:
          "Finalize seu cadastro com o Pix abaixo. Após o pagamento, sua marca pode aparecer no site e no telão.",
        inputMode: "widget",
        widget: "pix_checkout",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "tutorials_list",
    summaryMessage: () => "Tutoriais.",
    turns: [
      {
        id: "tutorials_list_widget",
        botMessage: "Assista aos vídeos da academia: técnicas, regras e orientações.",
        inputMode: "widget",
        widget: "tutorials",
        isLastInStep: true,
      },
    ],
  },
  {
    stepId: "site_intro",
    summaryMessage: () => "Site do Unidade.",
    turns: [
      {
        id: "site_intro_message",
        botMessage: (ctx) =>
          `Conheça nossa academia! 🌐\n\nNo site da ${ctx.portal.name} você encontra modalidades, horários, professores, fotos e muito mais.\n\nQuer dar uma olhada?`,
        inputMode: "quick_reply",
        quickReplies: [
          { label: "Acessar site", value: "open" },
          { label: "Voltar ao menu", value: "back" },
        ],
        validate: (input, ctx): ValidationResult => {
          if (input === "back") {
            return {
              ok: true,
              userDisplay: "Voltar ao menu",
              nextStepId: "main_menu",
              patch: { activeFlow: "main_menu" },
            };
          }
          if (input === "open") {
            if (typeof window !== "undefined") {
              if (ctx.ctSiteExternal) {
                window.open(ctx.ctSiteHref, "_blank", "noopener,noreferrer");
              } else {
                window.location.href = ctx.ctSiteHref;
              }
            }
            return {
              ok: true,
              userDisplay: "Acessar site",
              nextStepId: "main_menu",
              patch: { activeFlow: "main_menu" },
            };
          }
          return { ok: false, error: "Escolha uma das opções." };
        },
        isLastInStep: true,
      },
    ],
  },
];

export const portalScriptHelpers = createScriptHelpers(PORTAL_SCRIPTS, PORTAL_STEP_META);

export const {
  getStepScript,
  getFirstTurnId,
  getTurn,
  resolveBotMessage,
  resolveQuickReplies,
  getStepIndex,
  getCompletedSummary,
  getActiveTurns,
  getTurnIndex,
  getNextTurnId,
  isStepSkippable,
} = portalScriptHelpers;

export function reconstructUserReply(
  turnId: string,
  ctx: PortalChatContext,
  stepCompleted = false,
): string | null {
  const { draft } = ctx;
  switch (turnId) {
    case "welcome_intro":
      return stepCompleted ? "Quero me tornar um membro" : null;
    case "main_menu_intro":
      return draft.activeFlow ? "Opção selecionada" : null;
    case "member_menu_intro":
      return draft.activeFlow ? "Opção selecionada" : null;
    case "student_menu_intro":
      return draft.activeFlow ? "Opção selecionada" : null;
    case "daily_audience_intro":
      return draft.dailyLookupMode === "new"
        ? "Novo pagamento"
        : draft.dailyLookupMode === "existing"
          ? "Já tenho cadastro"
          : null;
    case "daily_type_intro":
      return draft.dailyMode === "pack"
        ? "Várias aulas"
        : draft.dailyMode === "single"
          ? "1 diária"
          : null;
    case "daily_form_widget":
      return draft.dailyName.trim()
        ? `Diária: ${draft.dailyName.trim()}`
        : stepCompleted
          ? "Confirmado"
          : null;
    case "daily_search_widget":
    case "monthly_search_widget":
      return draft.dailySubmittedName || draft.monthlySubmittedName || null;
    case "site_intro_message":
      return stepCompleted ? "Opção selecionada" : null;
    default: {
      const postRegReply = reconstructPostRegistrationReply(turnId, ctx, stepCompleted);
      if (postRegReply) return postRegReply;
      const regReply = reconstructRegistrationReply(turnId, ctx, stepCompleted);
      if (regReply) return regReply;
      const instructorReply = reconstructInstructorReply(turnId, ctx, stepCompleted);
      if (instructorReply) return instructorReply;
      const sponsorReply = reconstructSponsorReply(turnId, ctx, stepCompleted);
      if (sponsorReply) return sponsorReply;
      return stepCompleted ? "Concluído" : null;
    }
  }
}
