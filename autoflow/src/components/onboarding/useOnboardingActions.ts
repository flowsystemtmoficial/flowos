import { useCallback } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useToast } from "@/hooks/use-toast";
import { LAST_STEP_IDX, type OnboardingStepId } from "./onboardingConstants";
import type { VehicleDraft } from "./onboardingChatScript";

type UseOnboardingActionsArgs = {
  token: string | null;
  stepIdx: number;
  setStepIdx: (idx: number | ((prev: number) => number)) => void;
  setFinishedLocally: (v: boolean) => void;
};

export function useOnboardingActions({
  token,
  stepIdx,
  setStepIdx,
  setFinishedLocally,
}: UseOnboardingActionsArgs) {
  const { toast } = useToast();

  const markStepCompleted = useMutation(api.onboarding.markStepCompleted);
  const completeFlow = useMutation(api.onboarding.completeFlow);
  const createVehicle = useMutation(api.vehicles.create);
  const syncFromData = useMutation(api.onboarding.syncFromData);

  const advanceStep = useCallback(
    async (stepId: OnboardingStepId) => {
      if (!token) return;
      const nextIdx = Math.min(stepIdx + 1, LAST_STEP_IDX);
      await markStepCompleted({
        token,
        stepId,
        currentStepIndex: nextIdx,
      });
      setStepIdx(nextIdx);
    },
    [token, stepIdx, markStepCompleted, setStepIdx],
  );

  const completeWelcome = useCallback(async () => {
    await advanceStep("welcome");
  }, [advanceStep]);

  const createVehicleFromDraft = useCallback(
    async (draft: VehicleDraft) => {
      if (!token) {
        toast({
          variant: "destructive",
          title: "Sessão expirada",
          description: "Faça login novamente para continuar.",
        });
        return false;
      }

      const { vehicleType, name, plateOrChassis, sourceType, sourceName, fipeValue } = draft;
      if (!vehicleType || !name || !plateOrChassis || !sourceType || !sourceName) {
        toast({
          variant: "destructive",
          title: "Dados incompletos",
          description: "Preencha todos os campos obrigatórios.",
        });
        return false;
      }

      if (fipeValue === undefined || !Number.isFinite(fipeValue) || fipeValue <= 0) {
        toast({
          variant: "destructive",
          title: "Consulta FIPE obrigatória",
          description: "Busque o valor na Tabela FIPE antes de confirmar.",
        });
        return false;
      }

      try {
        await createVehicle({
          token,
          name: name.trim(),
          vehicleType,
          plateOrChassis: plateOrChassis.trim(),
          sourceType,
          sourceName: sourceName.trim(),
          status: "em_estoque",
          fipeValue,
          salePrice: draft.salePrice,
          fipeBrandCode: draft.fipeBrandCode,
          fipeModelCode: draft.fipeModelCode,
          fipeYearCode: draft.fipeYearCode,
          photoStorageId: draft.photoStorageId,
        });

        setFinishedLocally(true);

        try {
          await syncFromData({ token });
          await markStepCompleted({
            token,
            stepId: "first_vehicle",
            currentStepIndex: LAST_STEP_IDX,
          });
          await completeFlow({ token });
        } catch (followUpError: unknown) {
          console.error("Onboarding follow-up failed after vehicle create:", followUpError);
        }

        return true;
      } catch (e: unknown) {
        const message = e instanceof Error ? e.message : "Erro desconhecido";
        toast({
          variant: "destructive",
          title: "Erro ao cadastrar veículo",
          description: message,
        });
        return false;
      }
    },
    [
      token,
      createVehicle,
      syncFromData,
      markStepCompleted,
      completeFlow,
      setFinishedLocally,
      toast,
    ],
  );

  const skipVehicleStep = useCallback(async () => {
    if (!token) return false;
    try {
      await markStepCompleted({
        token,
        stepId: "first_vehicle",
        currentStepIndex: LAST_STEP_IDX,
      });
      await completeFlow({ token });
      setFinishedLocally(true);
      return true;
    } catch (e: unknown) {
      const message = e instanceof Error ? e.message : "Erro desconhecido";
      toast({ variant: "destructive", title: "Erro ao finalizar", description: message });
      return false;
    }
  }, [token, markStepCompleted, completeFlow, setFinishedLocally, toast]);

  return {
    completeWelcome,
    createVehicleFromDraft,
    skipVehicleStep,
  };
}
