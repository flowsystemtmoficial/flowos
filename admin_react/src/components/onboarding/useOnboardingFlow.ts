/**
 * Constantes e metadados compartilhados do fluxo de onboarding.
 * A lógica de estado (mutations, autosave, handlers) está em OnboardingChatFlow.tsx.
 */
import { STEP_META } from "./onboardingConstants";
export {
  DAYS_OF_WEEK,
  GENDERS,
  LAST_STEP_IDX,
  SCROLLABLE_ONBOARDING_STEPS,
  STEPS_WITH_INTEGRATED_HEADER,
  STEP_META,
  TARGET_AUDIENCES,
  TIME_OPTIONS,
  TipLabel,
  type TurmaFormState,
} from "./onboardingConstants";

export type OnboardingStepId = (typeof STEP_META)[number]["id"];
