import {
  clearRegistrationDraftPatch,
  clearRegistrationFieldsAfterTurn,
  getAvailableRegistrationModalities,
  getSelectedEnrollmentPlan,
  hasRegistrationInProgress,
  isMinorFromISODate,
  shouldAskRegistrationModality,
  validateRegBirthDay,
  validateRegBirthMonth,
  validateRegBirthYear,
  validateRegCouponCodeInput,
  validateRegCouponHas,
  validateRegEmail,
  validateRegGuardianName,
  validateRegGuardianPhone,
  validateRegModality,
  validateRegName,
  validateRegPaymentMethod,
  validateRegPhone,
  usesSplitCashRegistrationFlow,
  usesSplitPaymentRegistrationFlow,
  usesSplitPixRegistrationFlow,
} from "@/lib/registrationChatValidation";
import type { PortalChatContext, ScriptTurn, ValidationResult } from "./portalTypes";

const REGISTRATION_META_TURN_IDS = new Set(["reg_resume", "reg_edit_picker"]);

const REGISTRATION_TURN_LABELS: Record<string, string> = {
  reg_name: "Nome",
  reg_phone: "WhatsApp",
  reg_email: "E-mail",
  reg_birth_day: "Data de nascimento",
  reg_guardian_name: "Responsável",
  reg_guardian_phone: "WhatsApp do responsável",
  reg_photo_widget: "Foto de perfil",
  reg_plan_widget: "Plano",
  reg_modality: "Modalidade",
  reg_class_widget: "Turma",
  reg_coupon_has: "Cupom de desconto",
  reg_coupon_code: "Código do cupom",
  reg_facial_widget: "Biometria facial",
  reg_payment_method: "Forma de pagamento",
  reg_pix_payment_widget: "Pagamento Pix",
  reg_pix_proof_widget: "Comprovante Pix",
  reg_cash_payment_widget: "Pagamento em dinheiro",
  reg_cash_finalize_widget: "Finalização",
  reg_security_widget: "Termos e senha",
  reg_payment_widget: "Pagamento",
};

export function getActiveRegistrationTurns(ctx: PortalChatContext): ScriptTurn[] {
  return REGISTRATION_CHAT_TURNS.filter((turn) => {
    // reg_edit_picker.skipIf chama getRegistrationEditableFields — não avaliar aqui.
    if (turn.id === "reg_edit_picker") return false;
    return !turn.skipIf?.(ctx);
  });
}

export function getRegistrationResumeTurnId(ctx: PortalChatContext): string {
  for (const turn of getActiveRegistrationTurns(ctx)) {
    if (REGISTRATION_META_TURN_IDS.has(turn.id)) continue;
    const reply = reconstructRegistrationReply(turn.id, ctx, false);
    if (!reply) return turn.id;
  }
  return "reg_name";
}

export function getRegistrationEditableFields(
  ctx: PortalChatContext,
): { turnId: string; label: string }[] {
  const fields: { turnId: string; label: string }[] = [];
  const hasBirthProgress =
    Boolean(ctx.draft.regBirthDate.trim()) ||
    Boolean(ctx.draft.regBirthDay.trim()) ||
    Boolean(ctx.draft.regBirthMonth.trim()) ||
    Boolean(ctx.draft.regBirthYear.trim());

  for (const turn of REGISTRATION_CHAT_TURNS) {
    if (REGISTRATION_META_TURN_IDS.has(turn.id)) continue;
    if (turn.skipIf?.(ctx)) continue;
    if ((turn.id === "reg_birth_month" || turn.id === "reg_birth_year") && hasBirthProgress) {
      continue;
    }

    const label = REGISTRATION_TURN_LABELS[turn.id];
    if (!label) continue;

    const reply = reconstructRegistrationReply(turn.id, ctx, false);
    if (reply) {
      fields.push({ turnId: turn.id, label });
    }
  }

  return fields;
}

export const REGISTRATION_CHAT_TURNS: ScriptTurn[] = [
  {
    id: "reg_resume",
    botMessage: (ctx) => {
      const name = ctx.draft.regName.trim();
      return name
        ? `Encontramos uma matrícula em andamento para ${name}. O que deseja fazer?`
        : "Encontramos uma matrícula em andamento. O que deseja fazer?";
    },
    inputMode: "quick_reply",
    quickReplies: [
      { label: "Continuar de onde parei", value: "continue", primary: true },
      { label: "Alterar dados", value: "edit" },
      { label: "Começar do zero", value: "restart" },
    ],
    skipIf: (ctx) => !hasRegistrationInProgress(ctx.draft),
    validate: (input, ctx): ValidationResult => {
      if (input === "continue") {
        return {
          ok: true,
          userDisplay: "Continuar de onde parei",
          nextSubStep: getRegistrationResumeTurnId(ctx),
          registrationJump: true,
        };
      }
      if (input === "edit") {
        return { ok: true, userDisplay: "Alterar dados", nextSubStep: "reg_edit_picker" };
      }
      if (input === "restart") {
        return {
          ok: true,
          userDisplay: "Começar do zero",
          nextSubStep: "reg_name",
          patch: clearRegistrationDraftPatch(),
          registrationJump: true,
        };
      }
      return { ok: false, error: "Escolha uma das opções." };
    },
  },
  {
    id: "reg_edit_picker",
    botMessage: "Qual informação você quer alterar?",
    inputMode: "quick_reply",
    quickReplies: (ctx) =>
      getRegistrationEditableFields(ctx).map((field) => ({
        label: field.label,
        value: field.turnId,
      })),
    // Só acessível via "Alterar dados" no reg_resume — nunca como primeiro passo.
    skipIf: () => true,
    validate: (input, ctx): ValidationResult => {
      const field = getRegistrationEditableFields(ctx).find((item) => item.turnId === input);
      if (!field) {
        return { ok: false, error: "Escolha um campo da lista." };
      }
      return {
        ok: true,
        userDisplay: field.label,
        nextSubStep: field.turnId,
        patch: clearRegistrationFieldsAfterTurn(field.turnId),
        registrationJump: true,
      };
    },
  },
  {
    id: "reg_name",
    botMessage: "Vamos fazer sua matrícula! 📝\n\nQual é o seu nome completo?",
    inputMode: "text",
    validate: validateRegName,
  },
  {
    id: "reg_phone",
    botMessage: "Qual é o seu WhatsApp?",
    inputMode: "text",
    validate: validateRegPhone,
  },
  {
    id: "reg_email",
    botMessage: "Qual é o seu e-mail?",
    inputMode: "text",
    validate: validateRegEmail,
  },
  {
    id: "reg_birth_day",
    botMessage: "Em que dia você nasceu?",
    inputMode: "text",
    validate: validateRegBirthDay,
  },
  {
    id: "reg_birth_month",
    botMessage: "Em que mês você nasceu?",
    inputMode: "text",
    validate: validateRegBirthMonth,
  },
  {
    id: "reg_birth_year",
    botMessage: "Em que ano você nasceu?",
    inputMode: "text",
    validate: validateRegBirthYear,
  },
  {
    id: "reg_guardian_name",
    botMessage:
      "Como você é menor de 18 anos, precisamos dos dados do responsável.\n\nQual o nome completo do responsável?",
    inputMode: "text",
    skipIf: (ctx) => !isMinorFromISODate(ctx.draft.regBirthDate),
    validate: validateRegGuardianName,
  },
  {
    id: "reg_guardian_phone",
    botMessage: "Qual o WhatsApp do responsável?",
    inputMode: "text",
    skipIf: (ctx) => !isMinorFromISODate(ctx.draft.regBirthDate),
    validate: validateRegGuardianPhone,
  },
  {
    id: "reg_photo_widget",
    botMessage: "Envie uma foto de perfil para continuar. 📸",
    inputMode: "widget",
    widget: "registration",
  },
  {
    id: "reg_plan_widget",
    botMessage: "Escolha o plano de pagamento da sua mensalidade.",
    inputMode: "widget",
    widget: "registration",
  },
  {
    id: "reg_modality",
    botMessage: (ctx) => {
      const plan = getSelectedEnrollmentPlan(ctx);
      return `Seu plano ${plan?.name ?? "selecionado"} inclui 1 modalidade.\n\nQual modalidade você quer treinar?`;
    },
    inputMode: "quick_reply",
    quickReplies: (ctx) =>
      getAvailableRegistrationModalities(ctx).map((m) => ({ label: m, value: m })),
    skipIf: (ctx) => !shouldAskRegistrationModality(ctx),
    validate: validateRegModality,
  },
  {
    id: "reg_class_widget",
    botMessage: (ctx) => {
      if (ctx.draft.regSelectedModality) {
        return `Escolha a turma de ${ctx.draft.regSelectedModality}.`;
      }
      const plan = getSelectedEnrollmentPlan(ctx);
      if (plan?.maxModalities === 1) {
        return "Escolha a modalidade e a turma onde você vai treinar.";
      }
      return "Escolha a turma e modalidade onde você vai treinar.";
    },
    inputMode: "widget",
    widget: "registration",
  },
  {
    id: "reg_coupon_has",
    botMessage: "Você tem um cupom de desconto?",
    inputMode: "quick_reply",
    quickReplies: [
      { label: "Sim", value: "yes" },
      { label: "Não", value: "no" },
    ],
    skipIf: (ctx) => !ctx.couponsEnabled,
    validate: validateRegCouponHas,
  },
  {
    id: "reg_coupon_code",
    botMessage: "Digite o código do cupom:",
    inputMode: "text",
    skipIf: (ctx) => !ctx.couponsEnabled || !ctx.draft.regHasCoupon,
    validate: validateRegCouponCodeInput,
  },
  {
    id: "reg_facial_widget",
    botMessage: "Vamos cadastrar sua biometria facial para presença no Unidade.",
    inputMode: "widget",
    widget: "registration",
    skipIf: (ctx) => !ctx.facialAttendanceEnabled,
  },
  {
    id: "reg_payment_method",
    botMessage: "Como você prefere pagar a matrícula?",
    inputMode: "quick_reply",
    quickReplies: [
      { label: "Pix", value: "pix" },
      { label: "Dinheiro na recepção", value: "cash" },
      { label: "Sou aluno de parceria", value: "partnership" },
    ],
    validate: validateRegPaymentMethod,
  },
  {
    id: "reg_pix_payment_widget",
    botMessage:
      'Faça o Pix com os dados abaixo. Quando o pagamento aparecer no seu banco, toque em "Já fiz o pagamento".',
    inputMode: "widget",
    widget: "registration",
    skipIf: (ctx) => !usesSplitPixRegistrationFlow(ctx),
  },
  {
    id: "reg_pix_proof_widget",
    botMessage: "Perfeito! Agora envie o comprovante do Pix para concluirmos sua matrícula.",
    inputMode: "widget",
    widget: "registration",
    skipIf: (ctx) => !usesSplitPixRegistrationFlow(ctx),
  },
  {
    id: "reg_cash_payment_widget",
    botMessage: "Dirija-se à recepção para pagar em dinheiro. Confira o valor da matrícula abaixo.",
    inputMode: "widget",
    widget: "registration",
    skipIf: (ctx) => !usesSplitCashRegistrationFlow(ctx),
  },
  {
    id: "reg_cash_finalize_widget",
    botMessage: "Aceite os termos e finalize seu cadastro.",
    inputMode: "widget",
    widget: "registration",
    skipIf: (ctx) => !usesSplitCashRegistrationFlow(ctx),
  },
  {
    id: "reg_security_widget",
    botMessage: "Agora aceite os termos e finalize seu cadastro.",
    inputMode: "widget",
    widget: "registration",
    skipIf: usesSplitPaymentRegistrationFlow,
  },
  {
    id: "reg_payment_widget",
    botMessage: "Conclua o pagamento para ativar sua matrícula.",
    inputMode: "widget",
    widget: "registration",
    skipIf: usesSplitPaymentRegistrationFlow,
    isLastInStep: true,
  },
];

export const REGISTRATION_PLACEHOLDERS: Record<string, string> = {
  reg_name: "Seu nome completo",
  reg_phone: "(88) 99999-9999",
  reg_email: "seu@email.com",
  reg_birth_day: "15",
  reg_birth_month: "3",
  reg_birth_year: "1990",
  reg_guardian_name: "Nome do responsável",
  reg_guardian_phone: "(88) 99999-9999",
  reg_coupon_code: "Ex.: VERAO2026",
};

export function reconstructRegistrationReply(
  turnId: string,
  ctx: PortalChatContext,
  stepCompleted = false,
): string | null {
  const { draft } = ctx;
  switch (turnId) {
    case "reg_name":
      return draft.regName.trim() || null;
    case "reg_phone":
      return draft.regPhone.trim() || null;
    case "reg_email":
      return draft.regEmail.trim() || null;
    case "reg_birth_day":
      return draft.regBirthDay.trim() || null;
    case "reg_birth_month":
      return draft.regBirthMonth.trim() || null;
    case "reg_birth_year":
      return draft.regBirthDate
        ? draft.regBirthDate.split("-").reverse().join("/")
        : draft.regBirthYear.trim() || null;
    case "reg_guardian_name":
      return draft.regGuardianName.trim() || null;
    case "reg_guardian_phone":
      return draft.regGuardianPhone.trim() || null;
    case "reg_photo_widget":
      return draft.regAvatarUrl ? "Foto enviada" : stepCompleted ? "Foto enviada" : null;
    case "reg_plan_widget":
      return draft.regPlanId ? "Plano escolhido" : stepCompleted ? "Plano escolhido" : null;
    case "reg_modality":
      return draft.regSelectedModality?.trim() || null;
    case "reg_class_widget":
      return draft.regCategoryIds.length > 0
        ? "Turma escolhida"
        : stepCompleted
          ? "Turma escolhida"
          : null;
    case "reg_coupon_has":
      if (draft.regHasCoupon === true) return "Sim";
      if (draft.regHasCoupon === false) return "Não";
      return null;
    case "reg_coupon_code":
      return draft.regCouponCode.trim() || null;
    case "reg_facial_widget":
      return stepCompleted ? "Biometria concluída" : null;
    case "reg_payment_method":
      if (draft.regIsPartnership) return "Sou aluno de parceria";
      if (draft.regPaymentMethod === "pix") return "Pix";
      if (draft.regPaymentMethod === "cash") return "Dinheiro na recepção";
      return null;
    case "reg_pix_payment_widget":
      return stepCompleted ? "Já fiz o pagamento" : null;
    case "reg_pix_proof_widget":
      return stepCompleted ? "Comprovante enviado" : null;
    case "reg_cash_payment_widget":
      return stepCompleted ? "Vou pagar na recepção" : null;
    case "reg_cash_finalize_widget":
      return stepCompleted ? "Cadastro enviado" : null;
    case "reg_security_widget":
      return stepCompleted ? "Cadastro enviado" : null;
    case "reg_payment_widget":
      return draft.registrationComplete ? "Matrícula concluída" : null;
    case "reg_resume":
      return stepCompleted ? "Opção selecionada" : null;
    case "reg_edit_picker":
      return stepCompleted ? "Campo selecionado" : null;
    default:
      return null;
  }
}
