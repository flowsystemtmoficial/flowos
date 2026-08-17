import { extractBrazilianPhoneDigits, formatBrazilianPhoneInput } from "@/lib/phone";
import { formatCurrency } from "@/lib/utils";
import type {
  PortalChatContext,
  PortalSponsorPlan,
  ValidationResult,
} from "@/components/portal/chat/portalTypes";
import { validateRegistrationEmail } from "@/lib/registrationChatValidation";

export function getSelectedSponsorPlan(ctx: PortalChatContext): PortalSponsorPlan | undefined {
  return ctx.portal.sponsorPlans?.find((p) => p._id === ctx.draft.sponsorPlanId);
}

export function formatSponsorPlanLabel(plan: PortalSponsorPlan): string {
  return `${plan.name} — ${formatCurrency(plan.amount)}`;
}

export function formatSponsorPlansMessage(ctx: PortalChatContext): string {
  const plans = ctx.portal.sponsorPlans ?? [];
  if (plans.length === 0) {
    return "No momento não há planos de patrocínio disponíveis. Fale com a recepção da academia.";
  }

  const lines = plans.map((plan) => {
    const header = `• ${plan.name} — ${formatCurrency(plan.amount)}/mês`;
    const benefits =
      (plan.benefits?.length ?? 0) > 0
        ? plan.benefits!.map((b) => `  - ${b}`).join("\n")
        : plan.description
          ? `  - ${plan.description}`
          : "";
    return benefits ? `${header}\n${benefits}` : header;
  });

  return `Apoie a academia e apareça no site e no telão!\n\nPlanos disponíveis:\n\n${lines.join("\n\n")}\n\nQual plano você quer?`;
}

export function validateSponsorPlan(input: string, ctx: PortalChatContext): ValidationResult {
  if (input === "back") {
    return { ok: true, userDisplay: "Voltar", nextStepId: "main_menu" };
  }

  const plan = ctx.portal.sponsorPlans?.find((p) => p._id === input);
  if (!plan) {
    return { ok: false, error: "Escolha um dos planos disponíveis." };
  }

  return {
    ok: true,
    userDisplay: formatSponsorPlanLabel(plan),
    nextStepId: "sponsor_form",
    patch: { sponsorPlanId: plan._id, activeFlow: "sponsor_form" },
  };
}

export function validateSponsorName(input: string): ValidationResult {
  const name = input.trim().replace(/\s+/g, " ");
  if (name.length < 2) {
    return { ok: false, error: "Informe o nome da empresa ou marca (mínimo 2 caracteres)." };
  }
  return { ok: true, userDisplay: name, patch: { sponsorName: name } };
}

export function validateSponsorEmail(input: string): ValidationResult {
  const email = input.trim().toLowerCase();
  if (!validateRegistrationEmail(email)) {
    return { ok: false, error: "Informe um e-mail válido." };
  }
  return { ok: true, userDisplay: email, patch: { sponsorEmail: email } };
}

export function validateSponsorPhone(input: string): ValidationResult {
  const formatted = formatBrazilianPhoneInput(input);
  const digits = extractBrazilianPhoneDigits(formatted);
  if (digits.length < 10) {
    return { ok: false, error: "Informe um WhatsApp válido com DDD." };
  }
  return { ok: true, userDisplay: formatted, patch: { sponsorPhone: formatted } };
}

export function validateSponsorWebsiteChoice(input: string): ValidationResult {
  if (input === "skip") {
    return {
      ok: true,
      userDisplay: "Pular",
      patch: { sponsorWebsite: "" },
      nextSubStep: "sponsor_logo_widget",
    };
  }
  if (input === "provide") {
    return {
      ok: true,
      userDisplay: "Informar site",
      nextSubStep: "sponsor_website",
    };
  }
  return { ok: false, error: 'Escolha "Informar site" ou "Pular".' };
}

export function validateSponsorWebsite(input: string): ValidationResult {
  const website = input.trim();
  if (!website) {
    return { ok: false, error: "Informe o site ou escolha pular." };
  }
  const normalized = website.startsWith("http") ? website : `https://${website}`;
  return { ok: true, userDisplay: normalized, patch: { sponsorWebsite: normalized } };
}

export function reconstructSponsorReply(
  turnId: string,
  ctx: PortalChatContext,
  stepCompleted = false,
): string | null {
  const { draft } = ctx;
  switch (turnId) {
    case "sponsor_plan_intro": {
      const plan = getSelectedSponsorPlan(ctx);
      return plan ? formatSponsorPlanLabel(plan) : null;
    }
    case "sponsor_name":
      return draft.sponsorName.trim() || null;
    case "sponsor_email":
      return draft.sponsorEmail.trim() || null;
    case "sponsor_phone":
      return draft.sponsorPhone.trim() || null;
    case "sponsor_website_choice":
      return draft.sponsorWebsite.trim() ? "Informar site" : stepCompleted ? "Pular" : null;
    case "sponsor_website":
      return draft.sponsorWebsite.trim() || null;
    case "sponsor_logo_widget":
      return draft.sponsorLogoStorageId ? "Logo enviada" : stepCompleted ? "Logo enviada" : null;
    case "sponsor_checkout_widget":
      return stepCompleted ? "Pagamento visualizado" : null;
    default:
      return null;
  }
}
