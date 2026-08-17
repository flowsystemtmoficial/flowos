import type { StepMetaItem } from "@/components/chat/types";
import type { PortalStepId } from "./portalTypes";

export const PORTAL_STEP_META: StepMetaItem[] = [
  {
    id: "welcome",
    short: "Boas-vindas",
    title: "Boas-vindas",
    progressLabel: "Autoatendimento",
    progressTotal: 1,
  },
  {
    id: "main_menu",
    short: "Menu",
    title: "Menu principal",
    progressLabel: "Menu",
    progressTotal: 1,
  },
  {
    id: "member_menu",
    short: "Membro",
    title: "Quero me tornar um membro",
    progressLabel: "Membro",
    progressTotal: 1,
  },
  {
    id: "student_menu",
    short: "Aluno",
    title: "Área do aluno",
    progressLabel: "Aluno",
    progressTotal: 1,
  },
  {
    id: "daily_audience",
    short: "Diária",
    title: "Diária",
    progressLabel: "Diária",
    progressTotal: 4,
  },
  { id: "daily_type", short: "Tipo diária", progressLabel: "Diária", progressTotal: 4 },
  { id: "daily_form", short: "Dados diária", progressLabel: "Diária", progressTotal: 4 },
  { id: "daily_search", short: "Busca diária", progressLabel: "Diária", progressTotal: 4 },
  { id: "daily_checkout", short: "Pagamento diária", progressLabel: "Diária", progressTotal: 4 },
  {
    id: "monthly_search",
    short: "Busca mensalidade",
    progressLabel: "Mensalidade",
    progressTotal: 3,
  },
  {
    id: "monthly_confirm",
    short: "Confirmar mensalidade",
    progressLabel: "Mensalidade",
    progressTotal: 3,
  },
  {
    id: "monthly_checkout",
    short: "Pagamento mensalidade",
    progressLabel: "Mensalidade",
    progressTotal: 3,
  },
  { id: "registration", short: "Matrícula", progressLabel: "Matrícula", progressTotal: 1 },
  {
    id: "post_reg_bandage_question",
    short: "Bandagem",
    progressLabel: "Pós-matrícula",
    progressTotal: 3,
  },
  {
    id: "post_reg_bandage_offer",
    short: "Oferta bandagem",
    progressLabel: "Pós-matrícula",
    progressTotal: 3,
  },
  {
    id: "post_reg_bandage_tutorial",
    short: "Tutorial bandagem",
    progressLabel: "Pós-matrícula",
    progressTotal: 3,
  },
  { id: "store_catalog", short: "Loja", progressLabel: "Loja", progressTotal: 4 },
  { id: "store_audience", short: "Loja — perfil", progressLabel: "Loja", progressTotal: 4 },
  { id: "store_buyer", short: "Loja — comprador", progressLabel: "Loja", progressTotal: 4 },
  { id: "store_payment", short: "Loja — pagamento", progressLabel: "Loja", progressTotal: 4 },
  { id: "instructor_form", short: "Instrutor", progressLabel: "Instrutor", progressTotal: 1 },
  { id: "sponsor_plans", short: "Patrocinador", progressLabel: "Patrocinador", progressTotal: 3 },
  {
    id: "sponsor_form",
    short: "Dados patrocinador",
    progressLabel: "Patrocinador",
    progressTotal: 3,
  },
  {
    id: "sponsor_checkout",
    short: "Pagamento patrocinador",
    progressLabel: "Patrocinador",
    progressTotal: 3,
  },
  { id: "tutorials_list", short: "Tutoriais", progressLabel: "Tutoriais", progressTotal: 1 },
  {
    id: "site_intro",
    short: "Site",
    title: "Site do Unidade",
    progressLabel: "Site",
    progressTotal: 1,
  },
];

export const ACTION_TO_STEP: Record<string, PortalStepId> = {
  aluno: "student_menu",
  matricula: "registration",
  diaria: "daily_audience",
  mensalidade: "monthly_search",
  loja: "store_catalog",
  instrutor: "instructor_form",
  apoiador: "sponsor_plans",
  tutoriais: "tutorials_list",
};

export function getPortalStepIndex(stepId: PortalStepId): number {
  return PORTAL_STEP_META.findIndex((s) => s.id === stepId);
}

export function getFlowProgress(
  stepId: PortalStepId,
  subStepId: string,
): { label: string; current: number; total: number } {
  const meta = PORTAL_STEP_META.find((s) => s.id === stepId);
  const label = meta?.progressLabel ?? "Autoatendimento";
  const total = meta?.progressTotal ?? 1;
  const flowSteps = PORTAL_STEP_META.filter((s) => s.progressLabel === label);
  const current = Math.max(1, flowSteps.findIndex((s) => s.id === stepId) + 1);
  if (subStepId && stepId.includes("daily")) {
    const turnMap: Record<string, number> = {
      daily_audience_intro: 1,
      daily_type_intro: 2,
      daily_form_widget: 3,
      daily_search_widget: 3,
      daily_checkout_widget: 4,
    };
    return { label, current: turnMap[subStepId] ?? current, total };
  }
  return { label, current, total };
}
