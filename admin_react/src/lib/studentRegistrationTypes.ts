export type RegistrationCategory = {
  _id: string;
  name: string;
  schedule?: string;
  time?: string;
  startTime?: string;
  endTime?: string;
  days?: number[];
  modalities?: string[];
  targetAudience?: string[];
  gender?: string[];
  target?: string;
  isDefaultCatchAll?: boolean;
};

export const INITIAL_REGISTRATION_FORM_DATA = {
  name: "",
  email: "",
  phone: "",
  birthDate: "",
  guardianName: "",
  guardianPhone: "",
  categoryIds: [] as string[],
  planId: "",
  couponCode: "",
};

export type RegistrationStepKey =
  | "personal"
  | "paymentPlan"
  | "classModality"
  | "facial"
  | "pixPayment"
  | "pixProof"
  | "cashPayment"
  | "cashFinalize"
  | "security"
  | "payment";

export const REGISTRATION_STORAGE_KEYS = [
  "student_reg_form_data",
  "student_reg_step",
  "student_reg_is_success",
  "student_reg_result",
  "student_reg_pix_data",
  "student_reg_avatar_url",
  "student_reg_payment_method",
  "student_reg_is_partnership",
] as const;

export function clearRegistrationStorage() {
  for (const key of REGISTRATION_STORAGE_KEYS) {
    localStorage.removeItem(key);
  }
}

export function validateRegistrationEmail(email: string) {
  return String(email)
    .toLowerCase()
    .match(
      /^(([^<>()[\]\\.,;:\s@"]+(\.[^<>()[\]\\.,;:\s@"]+)*)|(".+"))@((\[[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\])|(([a-zA-Z\-0-9]+\.)+[a-zA-Z]{2,}))$/,
    );
}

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
