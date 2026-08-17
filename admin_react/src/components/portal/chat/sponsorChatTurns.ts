import {
  formatSponsorPlanLabel,
  formatSponsorPlansMessage,
  getSelectedSponsorPlan,
  validateSponsorEmail,
  validateSponsorName,
  validateSponsorPhone,
  validateSponsorPlan,
  validateSponsorWebsite,
  validateSponsorWebsiteChoice,
} from "@/lib/sponsorChatValidation";
import type { ScriptTurn } from "./portalTypes";

export const SPONSOR_PLAN_TURNS: ScriptTurn[] = [
  {
    id: "sponsor_plan_intro",
    botMessage: (ctx) => formatSponsorPlansMessage(ctx),
    inputMode: "quick_reply",
    quickReplies: (ctx) => {
      const plans = ctx.portal.sponsorPlans ?? [];
      if (plans.length === 0) {
        return [{ label: "Voltar ao menu", value: "back" }];
      }
      return [
        ...plans.map((plan) => ({
          label: formatSponsorPlanLabel(plan),
          value: plan._id,
        })),
        { label: "Voltar", value: "back" },
      ];
    },
    validate: validateSponsorPlan,
    isLastInStep: true,
  },
];

export const SPONSOR_FORM_TURNS: ScriptTurn[] = [
  {
    id: "sponsor_name",
    botMessage: (ctx) => {
      const plan = getSelectedSponsorPlan(ctx);
      return plan
        ? `Ótimo! Você escolheu o plano ${plan.name} (${formatSponsorPlanLabel(plan)}/mês).\n\nQual o nome da sua empresa ou marca?`
        : "Qual o nome da sua empresa ou marca?";
    },
    inputMode: "text",
    validate: validateSponsorName,
  },
  {
    id: "sponsor_email",
    botMessage: "Qual o seu e-mail?",
    inputMode: "text",
    validate: validateSponsorEmail,
  },
  {
    id: "sponsor_phone",
    botMessage: "Qual o seu WhatsApp?",
    inputMode: "text",
    validate: validateSponsorPhone,
  },
  {
    id: "sponsor_website_choice",
    botMessage: "Quer informar o site da sua marca? (opcional)",
    inputMode: "quick_reply",
    quickReplies: [
      { label: "Informar site", value: "provide" },
      { label: "Pular", value: "skip" },
    ],
    validate: validateSponsorWebsiteChoice,
  },
  {
    id: "sponsor_website",
    botMessage: "Qual o site da sua marca?",
    inputMode: "text",
    validate: validateSponsorWebsite,
  },
  {
    id: "sponsor_logo_widget",
    botMessage: "Envie o logo da sua marca para aparecer no site e no telão. 🖼️",
    inputMode: "widget",
    widget: "sponsor",
    isLastInStep: true,
  },
];
