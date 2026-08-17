import { extractBrazilianPhoneDigits, formatBrazilianPhoneInput } from "@/lib/phone";
import type {
  PortalChatContext,
  PortalDraft,
  ValidationResult,
} from "@/components/portal/chat/portalTypes";
import { validateRegistrationEmail } from "@/lib/registrationChatValidation";

export function hasInstructorInProgress(draft: PortalDraft): boolean {
  if (draft.instructorComplete) return false;
  const hasIdentity =
    Boolean(draft.instructorName.trim()) ||
    Boolean(draft.instructorPhone.trim()) ||
    Boolean(draft.instructorEmail.trim());
  if (!hasIdentity) return false;
  return (
    Boolean(draft.instructorName.trim()) ||
    Boolean(draft.instructorPhone.trim()) ||
    Boolean(draft.instructorEmail.trim()) ||
    Boolean(draft.instructorSpecialty.trim()) ||
    Boolean(draft.instructorInstagram.trim()) ||
    Boolean(draft.instructorBio.trim()) ||
    Boolean(draft.instructorImageStorageId)
  );
}

export function clearInstructorDraftPatch(): Partial<PortalDraft> {
  return {
    instructorName: "",
    instructorEmail: "",
    instructorPhone: "",
    instructorSpecialty: "",
    instructorInstagram: "",
    instructorBio: "",
    instructorImageStorageId: "",
    instructorComplete: false,
  };
}

export function validateInstName(input: string): ValidationResult {
  const name = input.trim().replace(/\s+/g, " ");
  if (name.length < 3) {
    return { ok: false, error: "Informe seu nome completo (mínimo 3 caracteres)." };
  }
  if (!name.includes(" ")) {
    return { ok: false, error: "Informe nome e sobrenome." };
  }
  return { ok: true, userDisplay: name, patch: { instructorName: name } };
}

export function validateInstEmail(input: string): ValidationResult {
  const email = input.trim().toLowerCase();
  if (!validateRegistrationEmail(email)) {
    return { ok: false, error: "Informe um e-mail válido." };
  }
  return { ok: true, userDisplay: email, patch: { instructorEmail: email } };
}

export function validateInstPhone(input: string): ValidationResult {
  const formatted = formatBrazilianPhoneInput(input);
  const digits = extractBrazilianPhoneDigits(formatted);
  if (digits.length < 10) {
    return { ok: false, error: "Informe um WhatsApp válido com DDD." };
  }
  return { ok: true, userDisplay: formatted, patch: { instructorPhone: formatted } };
}

export function validateInstSpecialtyChoice(input: string): ValidationResult {
  if (input === "skip") {
    return {
      ok: true,
      userDisplay: "Pular",
      patch: { instructorSpecialty: "" },
      nextSubStep: "inst_instagram_choice",
    };
  }
  if (input === "provide") {
    return { ok: true, userDisplay: "Informar especialidade", nextSubStep: "inst_specialty" };
  }
  return { ok: false, error: 'Escolha "Informar especialidade" ou "Pular".' };
}

export function validateInstSpecialty(input: string): ValidationResult {
  const specialty = input.trim();
  if (specialty.length < 2) {
    return { ok: false, error: "Informe sua especialidade (mínimo 2 caracteres)." };
  }
  return { ok: true, userDisplay: specialty, patch: { instructorSpecialty: specialty } };
}

export function validateInstInstagramChoice(input: string): ValidationResult {
  if (input === "skip") {
    return {
      ok: true,
      userDisplay: "Pular",
      patch: { instructorInstagram: "" },
      nextSubStep: "inst_bio_choice",
    };
  }
  if (input === "provide") {
    return { ok: true, userDisplay: "Informar Instagram", nextSubStep: "inst_instagram" };
  }
  return { ok: false, error: 'Escolha "Informar Instagram" ou "Pular".' };
}

export function validateInstInstagram(input: string): ValidationResult {
  const instagram = input.trim();
  if (!instagram) {
    return { ok: false, error: "Informe seu @ do Instagram ou escolha pular." };
  }
  const normalized = instagram.startsWith("@") ? instagram : `@${instagram}`;
  return { ok: true, userDisplay: normalized, patch: { instructorInstagram: normalized } };
}

export function validateInstBioChoice(input: string): ValidationResult {
  if (input === "skip") {
    return {
      ok: true,
      userDisplay: "Pular",
      patch: { instructorBio: "" },
      nextSubStep: "inst_photo_widget",
    };
  }
  if (input === "provide") {
    return { ok: true, userDisplay: "Informar bio", nextSubStep: "inst_bio" };
  }
  return { ok: false, error: 'Escolha "Informar bio" ou "Pular".' };
}

export function validateInstBio(input: string): ValidationResult {
  const bio = input.trim();
  if (bio.length < 10) {
    return { ok: false, error: "Conte um pouco sobre você (mínimo 10 caracteres)." };
  }
  return { ok: true, userDisplay: bio, patch: { instructorBio: bio } };
}

export function reconstructInstructorReply(
  turnId: string,
  ctx: PortalChatContext,
  stepCompleted = false,
): string | null {
  const { draft } = ctx;
  switch (turnId) {
    case "inst_name":
      return draft.instructorName.trim() || null;
    case "inst_email":
      return draft.instructorEmail.trim() || null;
    case "inst_phone":
      return draft.instructorPhone.trim() || null;
    case "inst_specialty_choice":
      return draft.instructorSpecialty.trim()
        ? "Informar especialidade"
        : stepCompleted
          ? "Pular"
          : null;
    case "inst_specialty":
      return draft.instructorSpecialty.trim() || null;
    case "inst_instagram_choice":
      return draft.instructorInstagram.trim()
        ? "Informar Instagram"
        : stepCompleted
          ? "Pular"
          : null;
    case "inst_instagram":
      return draft.instructorInstagram.trim() || null;
    case "inst_bio_choice":
      return draft.instructorBio.trim() ? "Informar bio" : stepCompleted ? "Pular" : null;
    case "inst_bio":
      return draft.instructorBio.trim() || null;
    case "inst_photo_widget":
      return draft.instructorImageStorageId
        ? "Cadastro enviado"
        : stepCompleted
          ? "Cadastro enviado"
          : null;
    default:
      return null;
  }
}
