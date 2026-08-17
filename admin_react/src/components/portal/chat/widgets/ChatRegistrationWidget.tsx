import { useMemo } from "react";
import {
  draftToRegistrationFormData,
  registrationFormSnapshotToDraft,
} from "@/lib/registrationChatValidation";
import type { PortalDraft } from "../portalTypes";

type RegistrationWidgetPhase =
  | "photo"
  | "paymentPlan"
  | "classModality"
  | "facial"
  | "pixPayment"
  | "pixProof"
  | "cashPayment"
  | "cashFinalize"
  | "security"
  | "payment";

const SUB_STEP_TO_PHASE: Record<string, RegistrationWidgetPhase> = {
  reg_photo_widget: "photo",
  reg_plan_widget: "paymentPlan",
  reg_class_widget: "classModality",
  reg_facial_widget: "facial",
  reg_pix_payment_widget: "pixPayment",
  reg_pix_proof_widget: "pixProof",
  reg_cash_payment_widget: "cashPayment",
  reg_cash_finalize_widget: "cashFinalize",
  reg_security_widget: "security",
  reg_payment_widget: "payment",
};

const STEP_LABELS: Record<RegistrationWidgetPhase, string> = {
  photo: "Foto enviada",
  paymentPlan: "Plano escolhido",
  classModality: "Turma escolhida",
  facial: "Biometria concluída",
  pixPayment: "Já fiz o pagamento",
  pixProof: "Comprovante enviado",
  cashPayment: "Vou pagar na recepção",
  cashFinalize: "Cadastro enviado",
  security: "Cadastro enviado",
  payment: "Matrícula concluída",
};

type ChatRegistrationWidgetProps = {
  subStepId: string;
  draft: PortalDraft;
  primaryColor: string;
  onStepComplete: (userDisplay: string, patch: Partial<PortalDraft>) => void;
  onRegistrationComplete?: (result: { studentId: string; paymentId: string; ctId: string }) => void;
  onDuplicateEmailError?: () => void;
};

export function ChatRegistrationWidget({
  subStepId,
  draft,
  primaryColor,
  onStepComplete,
  onRegistrationComplete,
  onDuplicateEmailError,
}: ChatRegistrationWidgetProps) {
  const phase = SUB_STEP_TO_PHASE[subStepId];

  const externalFormData = useMemo(() => draftToRegistrationFormData(draft), [draft]);

  if (!phase) return null;

  return (
    <ChatRegistrationWidgetInner
      phase={phase}
      externalFormData={externalFormData}
      externalAvatarUrl={draft.regAvatarUrl || null}
      externalSelectedModality={draft.regSelectedModality || undefined}
      externalPaymentMethod={draft.regIsPartnership ? null : draft.regPaymentMethod}
      externalIsPartnership={draft.regIsPartnership}
      chatPaymentPreselected={
        phase === "security" ||
        phase === "pixPayment" ||
        phase === "pixProof" ||
        phase === "cashPayment" ||
        phase === "cashFinalize"
      }
      primaryColor={primaryColor}
      onStepComplete={onStepComplete}
      onRegistrationComplete={onRegistrationComplete}
      onDuplicateEmailError={onDuplicateEmailError}
    />
  );
}

function ChatRegistrationWidgetInner({
  phase,
  externalFormData,
  externalAvatarUrl,
  externalSelectedModality,
  externalPaymentMethod,
  externalIsPartnership,
  chatPaymentPreselected,
  primaryColor,
  onStepComplete,
  onRegistrationComplete,
  onDuplicateEmailError,
}: {
  phase: RegistrationWidgetPhase;
  externalFormData: ReturnType<typeof draftToRegistrationFormData>;
  externalAvatarUrl: string | null;
  externalSelectedModality?: string;
  externalPaymentMethod: "pix" | "cash" | null;
  externalIsPartnership: boolean;
  chatPaymentPreselected: boolean;
  primaryColor: string;
  onStepComplete: (userDisplay: string, patch: Partial<PortalDraft>) => void;
  onRegistrationComplete?: (result: { studentId: string; paymentId: string; ctId: string }) => void;
  onDuplicateEmailError?: () => void;
}) {
  return null;
}
