import type { NotificationPrefs } from "@/components/settings/NotificationPrefsPanel";
import type { ModalityEditorState } from "@/lib/landingModalities";
import type { OnboardingStepId } from "../useOnboardingFlow";
import type { TurmaFormState } from "../useOnboardingFlow";
import type {
  ChatMessage as BaseChatMessage,
  ChatRole,
  InputMode,
  ScriptTurn as BaseScriptTurn,
  SessionTurn,
  StepScript as BaseStepScript,
  ValidationResult as BaseValidationResult,
} from "@/components/chat/types";

export type { ChatRole, InputMode, SessionTurn };

export type ChatWidgetType =
  | "notifications"
  | "modules"
  | "plan_confirm"
  | "turma"
  | "modalities"
  | "logo_upload"
  | "share";

export type ModulePrefs = {
  storeEnabled: boolean;
  eventsEnabled: boolean;
  siteEnabled: boolean;
  sponsorsEnabled: boolean;
};

export type ChatMessage = BaseChatMessage<ChatWidgetType>;

export type OnboardingDraft = {
  notificationPrefs: NotificationPrefs;
  modulePrefs: ModulePrefs;
  draftPlanName: string;
  draftPlanDescription: string;
  draftPlanAmount: number;
  draftPlanType: "monthly" | "daily";
  createdPlanNames: string[];
  turmaForm: TurmaFormState;
  modalitiesEditor: ModalityEditorState;
  modalitiesList: string[];
  settingsForm: {
    phone: string;
    foundedYear: string;
    address: string;
    instagram: string;
    facebook: string;
    youtube: string;
    logo: string;
  };
  landingForm: {
    heroTitle: string;
    heroSubtitle: string;
    heroBackgroundImage: string;
    heroBackgroundImageId: string;
    heroStats: { label: string; value: string }[];
  };
  shareAck: boolean;
};

export type ChatContext = {
  stepId: OnboardingStepId;
  subStepId: string;
  draft: OnboardingDraft;
  ctName?: string;
  inferredDone: string[];
  mergedDone: string[];
  modalities: string[];
  inviteLink: string;
};

export type ValidationResult = BaseValidationResult<OnboardingDraft>;
export type ScriptTurn = BaseScriptTurn<ChatContext, OnboardingDraft, ChatWidgetType>;
export type StepScript = BaseStepScript<ChatContext>;
