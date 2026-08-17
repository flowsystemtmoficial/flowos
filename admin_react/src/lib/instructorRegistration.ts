import type { Id } from "@convex/_generated/dataModel";
import { validateRegistrationEmail } from "@/lib/registrationChatValidation";

export type InstructorRegistrationFields = {
  name: string;
  email: string;
  phone: string;
  specialty?: string;
  bio?: string;
  instagram?: string;
  imageStorageId?: Id<"_storage"> | string;
};

export type InstructorRegistrationValidateOptions = {
  /** Portal exige foto; página standalone permite opcional. */
  photoRequired?: boolean;
};

export function validateInstructorRegistrationFields(
  fields: InstructorRegistrationFields,
  options: InstructorRegistrationValidateOptions = {},
): string | null {
  const name = fields.name.trim();
  if (name.length < 3) return "Informe seu nome completo (mínimo 3 caracteres).";
  if (!name.includes(" ")) return "Informe nome e sobrenome.";

  const email = fields.email.trim();
  if (!validateRegistrationEmail(email)) return "Informe um e-mail válido.";

  if (!fields.phone.trim()) return "Informe um WhatsApp válido.";

  if (options.photoRequired && !fields.imageStorageId) {
    return "Envie uma foto de perfil antes de continuar.";
  }

  return null;
}

export function buildInstructorRegistrationMutationArgs(
  fields: InstructorRegistrationFields,
  domain: { subdomain: string; isCustom: boolean },
) {
  return {
    subdomain: domain.subdomain,
    isCustom: domain.isCustom,
    name: fields.name.trim(),
    email: fields.email.trim().toLowerCase(),
    phone: fields.phone.trim(),
    specialty: fields.specialty?.trim() || undefined,
    bio: fields.bio?.trim() || undefined,
    instagram: fields.instagram?.trim() || undefined,
    imageStorageId: fields.imageStorageId as Id<"_storage"> | undefined,
  };
}
