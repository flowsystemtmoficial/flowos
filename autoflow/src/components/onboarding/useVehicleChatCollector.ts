import { useCallback, useState, type ReactNode } from "react";
import type { ChatThreadMessage } from "@/components/chat/ChatThread";
import type { QuickReply } from "@/components/chat/ChatQuickReplies";
import {
  formatBrlWholeReaisInput,
  parseBrlWholeReaisInput,
} from "@/lib/currencyInput";
import type { FipeLookupResult } from "@/components/vehicles/FipeLookupFields";
import type { Id } from "@convex/_generated/dataModel";
import type { FipeDisambiguationStep } from "./useFipeOnboardingLookup";
import {
  buildVehicleSummary,
  formatVehicleAnswerLabel,
  VEHICLE_ONBOARDING_QUESTIONS,
  type VehicleDraft,
  type VehicleQuestionField,
} from "./onboardingChatScript";

const EMPTY_DRAFT: VehicleDraft = {};

export type PendingFipeDisambiguation = {
  step: FipeDisambiguationStep;
  options: QuickReply[];
};

export function useVehicleChatCollector() {
  const [questionIdx, setQuestionIdx] = useState(0);
  const [draft, setDraft] = useState<VehicleDraft>(EMPTY_DRAFT);
  const [vehicleMessages, setVehicleMessages] = useState<ChatThreadMessage[]>([]);
  const [composerValue, setComposerValue] = useState("");
  const [pendingFipeDisambiguation, setPendingFipeDisambiguation] =
    useState<PendingFipeDisambiguation | null>(null);

  const currentQuestion = VEHICLE_ONBOARDING_QUESTIONS[questionIdx] ?? null;
  const isComplete = questionIdx >= VEHICLE_ONBOARDING_QUESTIONS.length;

  const appendAssistant = useCallback((content: ReactNode) => {
    setVehicleMessages((prev) => [
      ...prev,
      { id: `a-${Date.now()}-${Math.random()}`, role: "assistant", content },
    ]);
  }, []);

  const appendUser = useCallback((content: string) => {
    setVehicleMessages((prev) => [
      ...prev,
      { id: `u-${Date.now()}-${Math.random()}`, role: "user", content },
    ]);
  }, []);

  const resetDraft = useCallback(() => {
    setDraft(EMPTY_DRAFT);
    setQuestionIdx(0);
    setVehicleMessages([]);
    setComposerValue("");
    setPendingFipeDisambiguation(null);
  }, []);

  const validateAnswer = useCallback(
    (
      field: VehicleQuestionField,
      rawValue: string,
      optional: boolean,
    ): { ok: true; value: string; draftPatch?: Partial<VehicleDraft> } | { ok: false; error: string } => {
      const trimmed = rawValue.trim();

      if (field === "confirm") {
        if (trimmed === "confirm" || trimmed === "restart") {
          return { ok: true, value: trimmed };
        }
        return { ok: false, error: "Escolha uma opção." };
      }

      if (optional && (trimmed === "skip" || trimmed === "Pular" || trimmed === "")) {
        return { ok: true, value: "skip", draftPatch: {} };
      }

      if (!optional && !trimmed) {
        return { ok: false, error: "Informe uma resposta para continuar." };
      }

      switch (field) {
        case "vehicleType":
          if (trimmed !== "moto" && trimmed !== "carro") {
            return { ok: false, error: "Escolha Moto ou Carro." };
          }
          return { ok: true, value: trimmed, draftPatch: { vehicleType: trimmed } };

        case "name":
          if (trimmed.length < 2) {
            return { ok: false, error: "O nome precisa ter pelo menos 2 caracteres." };
          }
          return { ok: true, value: trimmed, draftPatch: { name: trimmed } };

        case "plateOrChassis":
          if (trimmed.length < 3) {
            return { ok: false, error: "Informe placa ou chassi válido." };
          }
          return { ok: true, value: trimmed, draftPatch: { plateOrChassis: trimmed } };

        case "sourceType":
          if (trimmed !== "leilao" && trimmed !== "fornecedor") {
            return { ok: false, error: "Escolha Leilão ou Fornecedor." };
          }
          return { ok: true, value: trimmed, draftPatch: { sourceType: trimmed } };

        case "sourceName":
          if (trimmed.length < 2) {
            return { ok: false, error: "Informe o nome do leilão ou fornecedor." };
          }
          return { ok: true, value: trimmed, draftPatch: { sourceName: trimmed } };

        case "salePrice": {
          if (optional && (trimmed === "skip" || trimmed === "Pular")) {
            return { ok: true, value: "skip" };
          }
          const num = parseBrlWholeReaisInput(trimmed);
          if (!Number.isFinite(num) || num <= 0) {
            return { ok: false, error: "Informe um valor válido ou pule esta etapa." };
          }
          return {
            ok: true,
            value: formatBrlWholeReaisInput(String(num)),
            draftPatch: { salePrice: num },
          };
        }

        case "photoStorageId": {
          if (optional && (trimmed === "skip" || trimmed === "Pular")) {
            return { ok: true, value: "skip" };
          }
          if (trimmed === "continue") {
            return { ok: true, value: "continue" };
          }
          return { ok: false, error: "Envie uma foto ou pule esta etapa." };
        }

        default:
          return { ok: true, value: trimmed };
      }
    },
    [],
  );

  const applyAnswer = useCallback(
    (
      rawValue: string,
    ): {
      ok: boolean;
      error?: string;
      isConfirm?: boolean;
      isRestart?: boolean;
      nextQuestionIdx?: number;
      draft?: VehicleDraft;
    } => {
      if (!currentQuestion) return { ok: false, error: "Nenhuma pergunta ativa." };

      const result = validateAnswer(
        currentQuestion.field,
        rawValue,
        currentQuestion.optional ?? false,
      );
      if (!result.ok) return { ok: false, error: result.error };

      const nextDraft = result.draftPatch
        ? { ...draft, ...result.draftPatch }
        : draft;

      if (result.draftPatch) {
        setDraft(nextDraft);
      }

      const displayLabel = formatVehicleAnswerLabel(
        currentQuestion.field,
        result.value,
        nextDraft,
      );
      appendUser(displayLabel);

      if (currentQuestion.field === "confirm") {
        if (result.value === "restart") {
          resetDraft();
          return { ok: true, isRestart: true, nextQuestionIdx: 0, draft: EMPTY_DRAFT };
        }
        return { ok: true, isConfirm: true, draft: nextDraft };
      }

      const nextIdx = questionIdx + 1;
      setQuestionIdx(nextIdx);
      setComposerValue("");
      return { ok: true, nextQuestionIdx: nextIdx, draft: nextDraft };
    },
    [appendUser, currentQuestion, draft, questionIdx, resetDraft, validateAnswer],
  );

  const applyFipeBrandAnswer = useCallback(
    (code: string, name: string): { nextIdx: number; draft: VehicleDraft } => {
      const nextDraft: VehicleDraft = {
        ...draft,
        fipeBrandCode: code,
        fipeBrandName: name,
        fipeModelCode: undefined,
        fipeModelName: undefined,
        fipeYearCode: undefined,
        fipeYearLabel: undefined,
        fipeValue: undefined,
      };
      setDraft(nextDraft);
      appendUser(name);
      setPendingFipeDisambiguation(null);
      const nextIdx = questionIdx + 1;
      setQuestionIdx(nextIdx);
      setComposerValue("");
      return { nextIdx, draft: nextDraft };
    },
    [appendUser, draft, questionIdx],
  );

  const applyFipeModelAnswer = useCallback(
    (code: string, name: string): { nextIdx: number; draft: VehicleDraft } => {
      const nextDraft: VehicleDraft = {
        ...draft,
        fipeModelCode: code,
        fipeModelName: name,
        fipeYearCode: undefined,
        fipeYearLabel: undefined,
        fipeValue: undefined,
      };
      setDraft(nextDraft);
      appendUser(name);
      setPendingFipeDisambiguation(null);
      const nextIdx = questionIdx + 1;
      setQuestionIdx(nextIdx);
      setComposerValue("");
      return { nextIdx, draft: nextDraft };
    },
    [appendUser, draft, questionIdx],
  );

  const applyFipeYearAnswer = useCallback(
    (code: string, label: string): VehicleDraft => {
      const nextDraft: VehicleDraft = {
        ...draft,
        fipeYearCode: code,
        fipeYearLabel: label,
      };
      setDraft(nextDraft);
      appendUser(label);
      setPendingFipeDisambiguation(null);
      setComposerValue("");
      return nextDraft;
    },
    [appendUser, draft],
  );

  const applyFipeLookupResult = useCallback(
    (
      result: FipeLookupResult,
      photoStorageId?: Id<"_storage">,
    ): { nextIdx: number; draft: VehicleDraft } => {
      const nextDraft: VehicleDraft = {
        ...draft,
        vehicleType: result.vehicleType,
        name: result.name,
        fipeValue: result.fipeValue,
        fipeBrandCode: result.fipeBrandCode,
        fipeModelCode: result.fipeModelCode,
        fipeYearCode: result.fipeYearCode,
        fipeBrandName: result.brandName,
        fipeModelName: result.modelName,
        fipeYearLabel: result.yearLabel,
        photoStorageId,
      };
      setDraft(nextDraft);
      const nextIdx = questionIdx + 1;
      setQuestionIdx(nextIdx);
      setComposerValue(result.name);
      return { nextIdx, draft: nextDraft };
    },
    [draft, questionIdx],
  );

  const applyPhotoAnswer = useCallback(
    (
      storageId: Id<"_storage">,
      uploadedByUser: boolean,
    ): { nextIdx: number; draft: VehicleDraft } => {
      const nextDraft: VehicleDraft = {
        ...draft,
        photoStorageId: storageId,
        photoUploadedByUser: uploadedByUser,
      };
      setDraft(nextDraft);
      appendUser(
        formatVehicleAnswerLabel(
          "photoStorageId",
          uploadedByUser ? "upload" : "continue",
          nextDraft,
        ),
      );
      const nextIdx = questionIdx + 1;
      setQuestionIdx(nextIdx);
      return { nextIdx, draft: nextDraft };
    },
    [appendUser, draft, questionIdx],
  );

  const applyPhotoSkip = useCallback((): {
    ok: boolean;
    error?: string;
    nextQuestionIdx?: number;
    draft?: VehicleDraft;
  } => {
    return applyAnswer("skip");
  }, [applyAnswer]);

  const applyPhotoContinue = useCallback((): {
    ok: boolean;
    error?: string;
    nextQuestionIdx?: number;
    draft?: VehicleDraft;
  } => {
    if (!draft.photoStorageId) {
      return { ok: false, error: "Envie uma foto ou pule esta etapa." };
    }
    return applyAnswer("continue");
  }, [applyAnswer, draft.photoStorageId]);

  const setFipeDisambiguation = useCallback(
    (step: FipeDisambiguationStep, options: QuickReply[]) => {
      setPendingFipeDisambiguation({ step, options });
    },
    [],
  );

  const clearFipeDisambiguation = useCallback(() => {
    setPendingFipeDisambiguation(null);
  }, []);

  const handleChipSelect = useCallback(
    (option: QuickReply) => {
      return applyAnswer(option.id);
    },
    [applyAnswer],
  );

  const handleTextSubmit = useCallback(() => {
    if (!composerValue.trim()) return { ok: false, error: "Digite uma resposta." };
    return applyAnswer(composerValue);
  }, [applyAnswer, composerValue]);

  const handleComposerChange = useCallback(
    (value: string) => {
      if (currentQuestion?.field === "salePrice") {
        setComposerValue(formatBrlWholeReaisInput(value));
        return;
      }
      setComposerValue(value);
    },
    [currentQuestion?.field],
  );

  const getConfirmMessage = useCallback((vehicleDraft: VehicleDraft) => {
    return `Confira os dados do veículo:\n\n${buildVehicleSummary(vehicleDraft)}\n\nEstá tudo certo?`;
  }, []);

  const buildResumeMessages = useCallback(
    (upToIdx: number, vehicleDraft: VehicleDraft): ChatThreadMessage[] => {
      const thread: ChatThreadMessage[] = [];
      for (let i = 0; i < upToIdx; i++) {
        const q = VEHICLE_ONBOARDING_QUESTIONS[i];
        if (!q) continue;
        const msg =
          q.field === "confirm"
            ? getConfirmMessage(vehicleDraft)
            : q.message;
        thread.push({
          id: `resume-a-${q.id}`,
          role: "assistant",
          content: msg,
        });
        const answer = getAnswerForQuestion(q.field, vehicleDraft);
        if (answer) {
          thread.push({
            id: `resume-u-${q.id}`,
            role: "user",
            content: answer,
          });
        }
      }
      return thread;
    },
    [getConfirmMessage],
  );

  return {
    questionIdx,
    setQuestionIdx,
    draft,
    setDraft,
    vehicleMessages,
    setVehicleMessages,
    composerValue,
    setComposerValue,
    currentQuestion,
    isComplete,
    pendingFipeDisambiguation,
    appendAssistant,
    appendUser,
    resetDraft,
    validateAnswer,
    applyAnswer,
    applyFipeBrandAnswer,
    applyFipeModelAnswer,
    applyFipeYearAnswer,
    applyFipeLookupResult,
    applyPhotoAnswer,
    applyPhotoSkip,
    applyPhotoContinue,
    setFipeDisambiguation,
    clearFipeDisambiguation,
    handleChipSelect,
    handleTextSubmit,
    handleComposerChange,
    getConfirmMessage,
    buildResumeMessages,
    VEHICLE_ONBOARDING_QUESTIONS,
  };
}

function getAnswerForQuestion(field: VehicleQuestionField, draft: VehicleDraft): string | null {
  switch (field) {
    case "vehicleType":
      return draft.vehicleType
        ? formatVehicleAnswerLabel("vehicleType", draft.vehicleType, draft)
        : null;
    case "fipeBrand":
      return draft.fipeBrandName ?? null;
    case "fipeModel":
      return draft.fipeModelName ?? null;
    case "fipeYear":
      return draft.fipeYearLabel ?? null;
    case "name":
      return draft.name ?? null;
    case "plateOrChassis":
      return draft.plateOrChassis ?? null;
    case "sourceType":
      return draft.sourceType
        ? formatVehicleAnswerLabel("sourceType", draft.sourceType, draft)
        : null;
    case "sourceName":
      return draft.sourceName ?? null;
    case "salePrice":
      return draft.salePrice !== undefined
        ? formatVehicleAnswerLabel("salePrice", String(draft.salePrice), draft)
        : "Pular";
    case "photoStorageId":
      if (draft.photoStorageId) {
        return formatVehicleAnswerLabel(
          "photoStorageId",
          draft.photoUploadedByUser ? "upload" : "continue",
          draft,
        );
      }
      return "Pular";
    default:
      return null;
  }
}
