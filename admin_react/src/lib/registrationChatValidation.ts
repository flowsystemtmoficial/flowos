import { extractBrazilianPhoneDigits, formatBrazilianPhoneInput } from "@/lib/phone";
import type {
  PortalChatContext,
  PortalDraft,
  ValidationResult,
} from "@/components/portal/chat/portalTypes";

export const DUPLICATE_REGISTRATION_EMAIL_USER_MESSAGE =
  "Este e-mail já está cadastrado nesta academia. Por favor, informe outro endereço de e-mail.";

export function isDuplicateRegistrationEmailError(error: unknown): boolean {
  const message = error instanceof Error ? error.message : String(error ?? "");
  return (
    /e-mail já está cadastrado nesta academia/i.test(message) ||
    /e-mail já está vinculado a uma conta nesta academia/i.test(message) ||
    /e-mail já está em uso nesta academia/i.test(message)
  );
}

/** Ordem dos turnos de matrícula (exclui reg_resume / reg_edit_picker). */
export const REGISTRATION_DATA_TURN_ORDER = [
  "reg_name",
  "reg_phone",
  "reg_email",
  "reg_birth_day",
  "reg_birth_month",
  "reg_birth_year",
  "reg_guardian_name",
  "reg_guardian_phone",
  "reg_photo_widget",
  "reg_plan_widget",
  "reg_modality",
  "reg_class_widget",
  "reg_coupon_has",
  "reg_coupon_code",
  "reg_facial_widget",
  "reg_payment_method",
  "reg_pix_payment_widget",
  "reg_pix_proof_widget",
  "reg_cash_payment_widget",
  "reg_cash_finalize_widget",
  "reg_security_widget",
  "reg_payment_widget",
] as const;

const REGISTRATION_TURN_FIELD_PATCHES: Record<
  (typeof REGISTRATION_DATA_TURN_ORDER)[number],
  Partial<PortalDraft>
> = {
  reg_name: { regName: "" },
  reg_phone: { regPhone: "" },
  reg_email: { regEmail: "" },
  reg_birth_day: { regBirthDay: "", regBirthMonth: "", regBirthYear: "", regBirthDate: "" },
  reg_birth_month: { regBirthMonth: "", regBirthYear: "", regBirthDate: "" },
  reg_birth_year: { regBirthYear: "", regBirthDate: "" },
  reg_guardian_name: { regGuardianName: "" },
  reg_guardian_phone: { regGuardianPhone: "" },
  reg_photo_widget: { regAvatarUrl: "" },
  reg_plan_widget: {
    regPlanId: "",
    regSelectedModality: "",
    regCategoryIds: [],
    regHasCoupon: null,
    regCouponCode: "",
  },
  reg_modality: { regSelectedModality: "" },
  reg_class_widget: { regCategoryIds: [], regHasCoupon: null, regCouponCode: "" },
  reg_coupon_has: { regHasCoupon: null, regCouponCode: "" },
  reg_coupon_code: { regCouponCode: "" },
  reg_facial_widget: {},
  reg_payment_method: { regPaymentMethod: null, regIsPartnership: false },
  reg_pix_payment_widget: {},
  reg_pix_proof_widget: {},
  reg_cash_payment_widget: {},
  reg_cash_finalize_widget: {},
  reg_security_widget: {},
  reg_payment_widget: { registrationComplete: false },
};

export function hasRegistrationInProgress(draft: PortalDraft): boolean {
  if (draft.registrationComplete) return false;
  // Dados de widget/plano sem nome/e-mail/telefone são restos de sessão — ignorar.
  const hasIdentity =
    Boolean(draft.regName.trim()) ||
    Boolean(draft.regPhone.trim()) ||
    Boolean(draft.regEmail.trim());
  if (!hasIdentity) return false;
  return (
    Boolean(draft.regName.trim()) ||
    Boolean(draft.regPhone.trim()) ||
    Boolean(draft.regEmail.trim()) ||
    Boolean(draft.regBirthDate.trim()) ||
    Boolean(draft.regBirthDay.trim()) ||
    Boolean(draft.regBirthMonth.trim()) ||
    Boolean(draft.regBirthYear.trim()) ||
    Boolean(draft.regGuardianName.trim()) ||
    Boolean(draft.regGuardianPhone.trim()) ||
    Boolean(draft.regAvatarUrl.trim()) ||
    Boolean(draft.regPlanId) ||
    Boolean(draft.regSelectedModality.trim()) ||
    draft.regCategoryIds.length > 0 ||
    draft.regHasCoupon !== null ||
    Boolean(draft.regCouponCode.trim()) ||
    draft.regPaymentMethod !== null ||
    draft.regIsPartnership
  );
}

export function clearRegistrationDraftPatch(): Partial<PortalDraft> {
  return {
    regName: "",
    regEmail: "",
    regPhone: "",
    regBirthDate: "",
    regBirthDay: "",
    regBirthMonth: "",
    regBirthYear: "",
    regGuardianName: "",
    regGuardianPhone: "",
    regAvatarUrl: "",
    regPlanId: "",
    regSelectedModality: "",
    regCategoryIds: [],
    regHasCoupon: null,
    regCouponCode: "",
    regPaymentMethod: null,
    regIsPartnership: false,
    registrationComplete: false,
    regEmailRetry: false,
  };
}

export function clearRegistrationFieldsAfterTurn(turnId: string): Partial<PortalDraft> {
  const idx = REGISTRATION_DATA_TURN_ORDER.indexOf(
    turnId as (typeof REGISTRATION_DATA_TURN_ORDER)[number],
  );
  if (idx < 0) return {};

  const patch: Partial<PortalDraft> = {};
  for (let i = idx + 1; i < REGISTRATION_DATA_TURN_ORDER.length; i++) {
    const turnKey = REGISTRATION_DATA_TURN_ORDER[i];
    const fieldPatch = REGISTRATION_TURN_FIELD_PATCHES[turnKey];
    Object.assign(patch, fieldPatch);
    if (fieldPatch.regCategoryIds) {
      patch.regCategoryIds = [];
    }
  }
  return patch;
}

const EMAIL_REGEX =
  /^(([^<>()[\]\\.,;:\s@"]+(\.[^<>()[\]\\.,;:\s@"]+)*)|(".+"))@((\[[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\])|(([a-zA-Z\-0-9]+\.)+[a-zA-Z]{2,}))$/;

export function isMinorFromISODate(birthDate: string): boolean {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(birthDate.trim());
  if (!m) return false;
  const y = Number(m[1]);
  const mo = Number(m[2]) - 1;
  const d = Number(m[3]);
  const born = new Date(y, mo, d);
  if (Number.isNaN(born.getTime())) return false;
  const today = new Date();
  let age = today.getFullYear() - born.getFullYear();
  const monthDiff = today.getMonth() - born.getMonth();
  if (monthDiff < 0 || (monthDiff === 0 && today.getDate() < born.getDate())) {
    age--;
  }
  return age < 18;
}

export function validateRegistrationEmail(email: string): boolean {
  return EMAIL_REGEX.test(email.trim().toLowerCase());
}

const MIN_BIRTH_YEAR = 1950;

function getCurrentBirthYear(): number {
  return new Date().getFullYear();
}

function parseBirthDayInput(raw: string): number | null {
  const trimmed = raw.trim();
  if (!/^\d{1,2}$/.test(trimmed)) return null;
  const day = Number(trimmed);
  if (day < 1 || day > 31) return null;
  return day;
}

function parseBirthMonthInput(raw: string): number | null {
  const trimmed = raw.trim();
  if (!/^\d{1,2}$/.test(trimmed)) return null;
  const month = Number(trimmed);
  if (month < 1 || month > 12) return null;
  return month;
}

function parseBirthYearInput(raw: string): number | null {
  const trimmed = raw.trim();
  if (!/^\d{4}$/.test(trimmed)) return null;
  const year = Number(trimmed);
  if (year < MIN_BIRTH_YEAR || year > getCurrentBirthYear()) return null;
  return year;
}

function composeBirthDateIso(day: number, month: number, year: number): string | null {
  const date = new Date(year, month - 1, day);
  if (date.getFullYear() !== year || date.getMonth() !== month - 1 || date.getDate() !== day) {
    return null;
  }
  return `${year}-${String(month).padStart(2, "0")}-${String(day).padStart(2, "0")}`;
}

export function validateRegBirthDay(input: string): ValidationResult {
  const day = parseBirthDayInput(input);
  if (day === null) {
    return { ok: false, error: "Informe um dia válido (1 a 31)." };
  }
  return { ok: true, userDisplay: String(day), patch: { regBirthDay: String(day) } };
}

export function validateRegBirthMonth(input: string, ctx: PortalChatContext): ValidationResult {
  const month = parseBirthMonthInput(input);
  if (month === null) {
    return { ok: false, error: "Informe um mês válido (1 a 12)." };
  }

  const day = Number(ctx.draft.regBirthDay);
  if (!day) {
    return { ok: false, error: "Informe o dia primeiro." };
  }

  const maxDay = new Date(2000, month, 0).getDate();
  if (day > maxDay) {
    return { ok: false, error: `O dia ${day} não existe no mês ${month}.` };
  }

  return { ok: true, userDisplay: String(month), patch: { regBirthMonth: String(month) } };
}

export function validateRegBirthYear(input: string, ctx: PortalChatContext): ValidationResult {
  const year = parseBirthYearInput(input);
  if (year === null) {
    return {
      ok: false,
      error: `Informe um ano válido (${MIN_BIRTH_YEAR} a ${getCurrentBirthYear()}).`,
    };
  }

  const day = Number(ctx.draft.regBirthDay);
  const month = Number(ctx.draft.regBirthMonth);
  if (!day || !month) {
    return { ok: false, error: "Informe o dia e o mês primeiro." };
  }

  const iso = composeBirthDateIso(day, month, year);
  if (!iso) {
    return { ok: false, error: "Data inválida. Verifique dia, mês e ano." };
  }

  const display = `${String(day).padStart(2, "0")}/${String(month).padStart(2, "0")}/${year}`;
  return {
    ok: true,
    userDisplay: display,
    patch: { regBirthYear: String(year), regBirthDate: iso },
  };
}

export function validateRegName(input: string): ValidationResult {
  const name = input.trim().replace(/\s+/g, " ");
  if (name.length < 3) {
    return { ok: false, error: "Informe seu nome completo (mínimo 3 caracteres)." };
  }
  if (!name.includes(" ")) {
    return { ok: false, error: "Informe nome e sobrenome." };
  }
  return { ok: true, userDisplay: name, patch: { regName: name } };
}

export function validateRegPhone(input: string): ValidationResult {
  const formatted = formatBrazilianPhoneInput(input);
  const digits = extractBrazilianPhoneDigits(formatted);
  if (digits.length < 10) {
    return { ok: false, error: "Informe um WhatsApp válido com DDD." };
  }
  return { ok: true, userDisplay: formatted, patch: { regPhone: formatted } };
}

export function validateRegEmail(input: string): ValidationResult {
  const email = input.trim().toLowerCase();
  if (!validateRegistrationEmail(email)) {
    return { ok: false, error: "Informe um e-mail válido." };
  }
  return { ok: true, userDisplay: email, patch: { regEmail: email } };
}

export function validateRegGuardianName(input: string): ValidationResult {
  const name = input.trim().replace(/\s+/g, " ");
  if (name.length < 3) {
    return { ok: false, error: "Informe o nome completo do responsável (mínimo 3 caracteres)." };
  }
  if (!name.includes(" ")) {
    return { ok: false, error: "Informe nome e sobrenome do responsável." };
  }
  return { ok: true, userDisplay: name, patch: { regGuardianName: name } };
}

export function validateRegGuardianPhone(input: string): ValidationResult {
  const formatted = formatBrazilianPhoneInput(input);
  const digits = extractBrazilianPhoneDigits(formatted);
  if (digits.length < 10) {
    return { ok: false, error: "Informe o WhatsApp do responsável com DDD." };
  }
  return { ok: true, userDisplay: formatted, patch: { regGuardianPhone: formatted } };
}

const REG_PAYMENT_METHOD_LABELS: Record<
  "pix" | "cash" | "partnership",
  { label: string; patch: Partial<import("@/components/portal/chat/portalTypes").PortalDraft> }
> = {
  pix: {
    label: "Pix",
    patch: { regPaymentMethod: "pix", regIsPartnership: false },
  },
  cash: {
    label: "Dinheiro na recepção",
    patch: { regPaymentMethod: "cash", regIsPartnership: false },
  },
  partnership: {
    label: "Sou aluno de parceria",
    patch: { regPaymentMethod: null, regIsPartnership: true },
  },
};

export function validateRegPaymentMethod(input: string): ValidationResult {
  const item = REG_PAYMENT_METHOD_LABELS[input as keyof typeof REG_PAYMENT_METHOD_LABELS];
  if (!item) {
    return { ok: false, error: "Escolha uma forma de pagamento." };
  }
  return { ok: true, userDisplay: item.label, patch: item.patch };
}

export function getSelectedEnrollmentPlan(ctx: PortalChatContext) {
  return ctx.portal.enrollmentPlans?.find((p) => p._id === ctx.draft.regPlanId);
}

export function usesSplitPixRegistrationFlow(ctx: PortalChatContext): boolean {
  return ctx.draft.regPaymentMethod === "pix" && !ctx.draft.regIsPartnership;
}

export function usesSplitCashRegistrationFlow(ctx: PortalChatContext): boolean {
  return ctx.draft.regPaymentMethod === "cash" && !ctx.draft.regIsPartnership;
}

export function usesSplitPaymentRegistrationFlow(ctx: PortalChatContext): boolean {
  return usesSplitPixRegistrationFlow(ctx) || usesSplitCashRegistrationFlow(ctx);
}

export function getAvailableRegistrationModalities(ctx: PortalChatContext): string[] {
  const set = new Set<string>();
  for (const cat of ctx.portal.categories) {
    for (const m of cat.modalities ?? []) {
      if (m.trim()) set.add(m.trim());
    }
  }
  return Array.from(set).sort((a, b) => a.localeCompare(b, "pt-BR"));
}

export function hasDefaultCatchAllCategory(ctx: PortalChatContext): boolean {
  return ctx.portal.categories.some((c) => c.isDefaultCatchAll === true);
}

export function shouldAskRegistrationModality(ctx: PortalChatContext): boolean {
  const plan = getSelectedEnrollmentPlan(ctx);
  if (!plan || plan.maxModalities !== 1) return false;
  if (plan.allowsDefaultCatchAll && hasDefaultCatchAllCategory(ctx)) return false;
  return true;
}

export function validateRegModality(input: string, ctx: PortalChatContext): ValidationResult {
  const available = getAvailableRegistrationModalities(ctx);
  if (!available.includes(input)) {
    return { ok: false, error: "Escolha uma das modalidades listadas." };
  }
  return { ok: true, userDisplay: input, patch: { regSelectedModality: input } };
}

function normalizeCouponCode(code: string): string {
  return code.replace(/\s+/g, "").toUpperCase();
}

export function validateRegCouponHas(input: string, _ctx: PortalChatContext): ValidationResult {
  if (input === "yes") {
    return {
      ok: true,
      userDisplay: "Sim",
      patch: { regHasCoupon: true },
      nextSubStep: "reg_coupon_code",
    };
  }
  if (input === "no") {
    return {
      ok: true,
      userDisplay: "Não",
      patch: { regHasCoupon: false, regCouponCode: "" },
    };
  }
  return { ok: false, error: "Escolha Sim ou Não." };
}

export function validateRegCouponCodeInput(
  input: string,
  ctx: PortalChatContext,
): ValidationResult {
  const normalized = normalizeCouponCode(input);
  if (!normalized) {
    return { ok: false, error: "Informe o código do cupom." };
  }
  if (!ctx.draft.regPlanId) {
    return { ok: false, error: "Escolha o plano antes de aplicar o cupom." };
  }
  if (!ctx.draft.regCategoryIds[0]) {
    return { ok: false, error: "Escolha a turma antes de aplicar o cupom." };
  }
  return {
    ok: true,
    userDisplay: normalized,
    patch: { regCouponCode: normalized },
  };
}

export function draftToRegistrationFormData(draft: {
  regName: string;
  regEmail: string;
  regPhone: string;
  regBirthDate: string;
  regGuardianName: string;
  regGuardianPhone: string;
  regPlanId: string;
  regCategoryIds: string[];
  regCouponCode: string;
}) {
  return {
    name: draft.regName,
    email: draft.regEmail,
    phone: draft.regPhone,
    birthDate: draft.regBirthDate,
    guardianName: draft.regGuardianName,
    guardianPhone: draft.regGuardianPhone,
    categoryIds: draft.regCategoryIds,
    planId: draft.regPlanId,
    couponCode: draft.regCouponCode,
  };
}

export function registrationFormSnapshotToDraft(snapshot: {
  formData: {
    name: string;
    email: string;
    phone: string;
    birthDate: string;
    guardianName: string;
    guardianPhone: string;
    categoryIds: string[];
    planId: string;
    couponCode: string;
  };
  avatarUrl: string | null;
}): Partial<import("@/components/portal/chat/portalTypes").PortalDraft> {
  const birthMatch = /^(\d{4})-(\d{2})-(\d{2})$/.exec(snapshot.formData.birthDate.trim());
  return {
    regName: snapshot.formData.name,
    regEmail: snapshot.formData.email,
    regPhone: snapshot.formData.phone,
    regBirthDate: snapshot.formData.birthDate,
    regBirthDay: birthMatch ? String(Number(birthMatch[3])) : "",
    regBirthMonth: birthMatch ? String(Number(birthMatch[2])) : "",
    regBirthYear: birthMatch ? birthMatch[1] : "",
    regGuardianName: snapshot.formData.guardianName,
    regGuardianPhone: snapshot.formData.guardianPhone,
    regPlanId: snapshot.formData.planId,
    regCategoryIds: snapshot.formData.categoryIds,
    regCouponCode: snapshot.formData.couponCode,
    ...(snapshot.avatarUrl ? { regAvatarUrl: snapshot.avatarUrl } : {}),
  };
}
