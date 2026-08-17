import type { Id } from "@convex/_generated/dataModel";
import type { PortalChatContext, ScriptTurn, ValidationResult } from "./portalTypes";

export function canOfferBandageProduct(ctx: PortalChatContext): boolean {
  return Boolean(ctx.portal.storeEnabled && ctx.portal.onboardingBandage?.productId);
}

function registrationFirstName(ctx: PortalChatContext): string {
  return ctx.draft.regName.trim().split(/\s+/)[0] ?? "";
}

function validateBandageQuestion(input: string, ctx: PortalChatContext): ValidationResult {
  if (input === "yes") {
    return {
      ok: true,
      userDisplay: "Sim, já tenho",
      patch: { regHasBandage: true },
      nextStepId: "post_reg_bandage_tutorial",
    };
  }
  if (input === "no") {
    if (canOfferBandageProduct(ctx)) {
      return {
        ok: true,
        userDisplay: "Não, preciso",
        patch: { regHasBandage: false },
        nextStepId: "post_reg_bandage_offer",
      };
    }
    return {
      ok: true,
      userDisplay: "Não, preciso",
      patch: { regHasBandage: false },
      nextStepId: "post_reg_bandage_tutorial",
    };
  }
  return { ok: false, error: "Escolha uma das opções." };
}

export const POST_REG_BANDAGE_QUESTION_TURNS: ScriptTurn[] = [
  {
    id: "post_reg_bandage_question",
    botMessage: (ctx) => {
      const firstName = registrationFirstName(ctx);
      const greeting = firstName
        ? `Parabéns, ${firstName}! 🎉 Sua matrícula foi registrada com sucesso. Seja muito bem-vindo(a) ao modalidades ativas!\n\n`
        : "Parabéns! 🎉 Sua matrícula foi registrada com sucesso. Seja muito bem-vindo(a) ao modalidades ativas!\n\n";
      return `${greeting}Você já tem bandagem para treinar?`;
    },
    inputMode: "quick_reply",
    quickReplies: [
      { label: "Sim, já tenho", value: "yes" },
      { label: "Não, preciso", value: "no" },
    ],
    validate: validateBandageQuestion,
    isLastInStep: true,
  },
];

export const POST_REG_BANDAGE_OFFER_TURNS: ScriptTurn[] = [
  {
    id: "post_reg_bandage_offer",
    botMessage: () => "Veja a bandagem disponível na loja do Unidade:",
    inputMode: "widget",
    widget: "bandage_offer",
    isLastInStep: true,
  },
];

export const POST_REG_BANDAGE_TUTORIAL_TURNS: ScriptTurn[] = [
  {
    id: "post_reg_bandage_tutorial",
    botMessage: (ctx) => {
      if (ctx.draft.regHasBandage === false && !canOfferBandageProduct(ctx)) {
        return "Sem problemas! Peça uma bandagem na recepção. Enquanto isso, veja como colocar corretamente:";
      }
      return "Veja como colocar a bandagem corretamente:";
    },
    inputMode: "widget",
    widget: "tutorials",
    isLastInStep: true,
  },
];

export function getPostRegTutorialId(ctx: PortalChatContext): Id<"ctTutorials"> | null {
  return ctx.portal.onboardingBandage?.tutorialId ?? null;
}

export function reconstructPostRegistrationReply(
  turnId: string,
  ctx: PortalChatContext,
  stepCompleted = false,
): string | null {
  switch (turnId) {
    case "post_reg_bandage_question":
      if (ctx.draft.regHasBandage === true) return "Sim, já tenho";
      if (ctx.draft.regHasBandage === false) return "Não, preciso";
      return stepCompleted ? "Respondido" : null;
    case "post_reg_bandage_offer":
      return stepCompleted ? "Oferta concluída" : null;
    case "post_reg_bandage_tutorial":
      return ctx.draft.postRegistrationComplete ? "Tutorial assistido" : null;
    default:
      return null;
  }
}
