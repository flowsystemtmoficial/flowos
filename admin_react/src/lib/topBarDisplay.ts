import { formatTurmaTitle } from "@/lib/homeDisplay";

type UserRole = "admin" | "user" | "instructor" | undefined;

type StudentCategory =
  | {
      modalities?: string[];
      targetAudience?: string[];
      gender?: string[];
      target?: string;
      categoryName?: string;
      name?: string;
    }
  | null
  | undefined;

export function getRoleLabel(role: UserRole): string {
  if (role === "admin") return "Administrador";
  if (role === "instructor") return "Instrutor";
  if (role === "user") return "Aluno";
  return "Usuário";
}

export function getTopBarSubtitle(role: UserRole, category: StudentCategory): string {
  if (role === "user" && category) {
    const mods = category.modalities?.filter(Boolean).join(" + ");
    if (mods) return mods;
    return formatTurmaTitle(category);
  }
  return getRoleLabel(role);
}
