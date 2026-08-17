import {
  clearInstructorDraftPatch,
  hasInstructorInProgress,
  reconstructInstructorReply,
  validateInstBio,
  validateInstBioChoice,
  validateInstEmail,
  validateInstInstagram,
  validateInstInstagramChoice,
  validateInstName,
  validateInstPhone,
  validateInstSpecialty,
  validateInstSpecialtyChoice,
} from "@/lib/instructorChatValidation";
import type { PortalChatContext, ScriptTurn, ValidationResult } from "./portalTypes";

const INSTRUCTOR_META_TURN_IDS = new Set(["inst_resume"]);

export function getActiveInstructorTurns(ctx: PortalChatContext): ScriptTurn[] {
  return INSTRUCTOR_CHAT_TURNS.filter((turn) => !turn.skipIf?.(ctx));
}

export function getInstructorResumeTurnId(ctx: PortalChatContext): string {
  for (const turn of getActiveInstructorTurns(ctx)) {
    if (INSTRUCTOR_META_TURN_IDS.has(turn.id)) continue;
    const reply = reconstructInstructorReply(turn.id, ctx, false);
    if (!reply) return turn.id;
  }
  return "inst_name";
}

export const INSTRUCTOR_CHAT_TURNS: ScriptTurn[] = [
  {
    id: "inst_resume",
    botMessage: (ctx) => {
      const name = ctx.draft.instructorName.trim();
      return name
        ? `Encontramos um cadastro de instrutor em andamento para ${name}. O que deseja fazer?`
        : "Encontramos um cadastro de instrutor em andamento. O que deseja fazer?";
    },
    inputMode: "quick_reply",
    quickReplies: [
      { label: "Continuar de onde parei", value: "continue", primary: true },
      { label: "Começar do zero", value: "restart" },
    ],
    skipIf: (ctx) => !hasInstructorInProgress(ctx.draft),
    validate: (input, ctx): ValidationResult => {
      if (input === "continue") {
        return {
          ok: true,
          userDisplay: "Continuar de onde parei",
          nextSubStep: getInstructorResumeTurnId(ctx),
          registrationJump: true,
        };
      }
      if (input === "restart") {
        return {
          ok: true,
          userDisplay: "Começar do zero",
          nextSubStep: "inst_name",
          patch: clearInstructorDraftPatch(),
          registrationJump: true,
        };
      }
      return { ok: false, error: "Escolha uma das opções." };
    },
  },
  {
    id: "inst_name",
    botMessage: "Quer fazer parte da equipe? 🏆\n\nQual é o seu nome completo?",
    inputMode: "text",
    validate: validateInstName,
  },
  {
    id: "inst_email",
    botMessage:
      "Qual é o seu e-mail?\n\nApós a aprovação da academia, você criará sua senha no primeiro acesso pelo login.",
    inputMode: "text",
    validate: validateInstEmail,
  },
  {
    id: "inst_phone",
    botMessage: "Qual é o seu WhatsApp?",
    inputMode: "text",
    validate: validateInstPhone,
  },
  {
    id: "inst_specialty_choice",
    botMessage: "Quer informar sua especialidade? (Ex: Muay Thai, BJJ...)",
    inputMode: "quick_reply",
    quickReplies: [
      { label: "Informar especialidade", value: "provide" },
      { label: "Pular", value: "skip" },
    ],
    validate: validateInstSpecialtyChoice,
  },
  {
    id: "inst_specialty",
    botMessage: "Qual é a sua especialidade?",
    inputMode: "text",
    validate: validateInstSpecialty,
  },
  {
    id: "inst_instagram_choice",
    botMessage: "Quer informar seu Instagram? (opcional)",
    inputMode: "quick_reply",
    quickReplies: [
      { label: "Informar Instagram", value: "provide" },
      { label: "Pular", value: "skip" },
    ],
    validate: validateInstInstagramChoice,
  },
  {
    id: "inst_instagram",
    botMessage: "Qual é o seu @ no Instagram?",
    inputMode: "text",
    validate: validateInstInstagram,
  },
  {
    id: "inst_bio_choice",
    botMessage: "Quer contar um pouco sobre sua experiência? (opcional)",
    inputMode: "quick_reply",
    quickReplies: [
      { label: "Informar bio", value: "provide" },
      { label: "Pular", value: "skip" },
    ],
    validate: validateInstBioChoice,
  },
  {
    id: "inst_bio",
    botMessage: "Conte um pouco sobre sua experiência como instrutor.",
    inputMode: "text",
    validate: validateInstBio,
  },
  {
    id: "inst_photo_widget",
    botMessage: "Por último, envie uma foto de perfil para concluir seu cadastro. 📸",
    inputMode: "widget",
    widget: "instructor",
    isLastInStep: true,
  },
];
