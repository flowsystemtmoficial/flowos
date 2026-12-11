import { useCallback, useEffect, useLayoutEffect, useRef, useState } from "react";
import { useLocation } from "wouter";
import { useConvex, useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { Loader2 } from "lucide-react";
import { PlatformLogo } from "@/components/brand/PlatformLogo";
import { motion } from "framer-motion";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { useToast } from "@/hooks/use-toast";
import { Button } from "@/components/ui/button";
import { ChatThread, type ChatThreadMessage } from "@/components/chat/ChatThread";
import { ChatQuickReplies } from "@/components/chat/ChatQuickReplies";
import type { QuickReply } from "@/components/chat/ChatQuickReplies";
import { ChatComposer } from "@/components/chat/ChatComposer";
import { ChatPhotoUpload } from "@/components/chat/ChatPhotoUpload";
import { STEP_META, type OnboardingStepId } from "./onboardingConstants";
import {
  formatBrlDisplay,
  getStepConfig,
  VEHICLE_ONBOARDING_QUESTIONS,
  type VehicleQuestionField,
} from "./onboardingChatScript";
import { useOnboardingActions } from "./useOnboardingActions";
import { useVehicleChatCollector } from "./useVehicleChatCollector";
import { useFipeOnboardingLookup } from "./useFipeOnboardingLookup";

const TYPING_DELAY_MS = 500;

const FIPE_DISAMBIGUATION_MESSAGE = "Encontrei mais de uma opção. Qual delas?";

const FIPE_NOT_FOUND: Record<"fipeBrand" | "fipeModel" | "fipeYear", string> = {
  fipeBrand: "Marca não encontrada. Tente outro nome.",
  fipeModel: "Modelo não encontrado. Tente outro nome.",
  fipeYear: "Ano não encontrado. Tente outro valor.",
};

function isFipeField(
  field: VehicleQuestionField | undefined,
): field is "fipeBrand" | "fipeModel" | "fipeYear" {
  return field === "fipeBrand" || field === "fipeModel" || field === "fipeYear";
}

export function OnboardingChatFlow() {
  const [, setLocation] = useLocation();
  const { token, user } = useAuth();
  const { myCT } = useCt();
  const { toast } = useToast();
  const convex = useConvex();

  const dashboard = useQuery(
    api.onboarding.getDashboard,
    token ? { token } : "skip",
  );

  const ensureStarted = useMutation(api.onboarding.ensureStarted);
  const syncFromData = useMutation(api.onboarding.syncFromData);
  const trackStepView = useMutation(api.onboarding.trackStepView);

  const [stepIdx, setStepIdx] = useState(0);
  const [finishedLocally, setFinishedLocally] = useState(false);
  const [messages, setMessages] = useState<ChatThreadMessage[]>([]);
  const [busy, setBusy] = useState(false);
  const [submittingOptionId, setSubmittingOptionId] = useState<string | null>(null);
  const [isTyping, setIsTyping] = useState(false);
  const [vehicleFlowStarted, setVehicleFlowStarted] = useState(false);

  const loadedThreadKeyRef = useRef<string | null>(null);
  const fipeSubmittingRef = useRef(false);
  const [vehicleIntroShown, setVehicleIntroShown] = useState(false);

  const mergedDone = dashboard?.mergedCompletedStepIds ?? [];
  const inferredDone = dashboard?.inferredStepIds ?? [];

  const collector = useVehicleChatCollector();
  const fipeLookup = useFipeOnboardingLookup(collector.draft.vehicleType);
  const actions = useOnboardingActions({
    token,
    stepIdx,
    setStepIdx,
    setFinishedLocally,
  });

  const currentStep = STEP_META[stepIdx];
  const stepConfig = currentStep
    ? getStepConfig(currentStep.id as OnboardingStepId)
    : null;

  const stepIsDone = useCallback(
    (id: OnboardingStepId) =>
      (mergedDone as string[]).includes(id) ||
      (inferredDone as string[]).includes(id),
    [mergedDone, inferredDone],
  );

  const formatChatContent = useCallback((content: string) => {
    return content.includes("\n") ? (
      <span className="whitespace-pre-line">{content}</span>
    ) : (
      content
    );
  }, []);

  const appendAssistantWithDelay = useCallback(
    async (content: string, target: "main" | "vehicle" = "main") => {
      setIsTyping(true);
      await new Promise((r) => setTimeout(r, TYPING_DELAY_MS));
      setIsTyping(false);
      const formatted = formatChatContent(content);
      if (target === "vehicle") {
        collector.appendAssistant(formatted);
      } else {
        setMessages((prev) => [
          ...prev,
          { id: `a-${Date.now()}-${Math.random()}`, role: "assistant", content: formatted },
        ]);
      }
    },
    [collector, formatChatContent],
  );

  const buildWelcomeThread = useCallback((): ChatThreadMessage[] => {
    const welcomeCfg = getStepConfig("welcome");
    const ctName = myCT?.name;
    const intro = welcomeCfg.introMessages.map((text, idx) => {
      if (idx === 1 && ctName) {
        return `Em poucas mensagens vamos deixar ${ctName} pronta: cadastro de veículos, custos e acompanhamento de lucro.`;
      }
      return text;
    });

    const thread: ChatThreadMessage[] = intro.map((text, idx) => ({
      id: `welcome-a-${idx}`,
      role: "assistant" as const,
      content: text,
    }));

    if (stepIsDone("welcome")) {
      thread.push({
        id: "welcome-u",
        role: "user",
        content: "Vamos lá!",
      });
    }

    return thread;
  }, [myCT?.name, stepIsDone]);

  useEffect(() => {
    if (!token) return;
    void ensureStarted({ token }).catch(console.error);
  }, [ensureStarted, token]);

  useEffect(() => {
    if (!token) return;
    void syncFromData({ token }).catch(console.error);
  }, [syncFromData, token]);

  useLayoutEffect(() => {
    const row = dashboard?.row;
    if (!row) return;
    setStepIdx((current) => {
      const serverIdx = row.currentStepIndex ?? 0;
      if (vehicleFlowStarted && !finishedLocally && serverIdx < current) {
        return current;
      }
      return serverIdx !== current ? serverIdx : current;
    });
  }, [
    dashboard?.row?._id,
    dashboard?.row?.currentStepIndex,
    vehicleFlowStarted,
    finishedLocally,
  ]);

  useEffect(() => {
    if (dashboard?.row?.status === "completed" && !finishedLocally) {
      setFinishedLocally(true);
    }
  }, [dashboard?.row?.status, finishedLocally]);

  useEffect(() => {
    const id = STEP_META[stepIdx]?.id;
    if (!token || !id) return;
    void trackStepView({ token, stepId: id }).catch(console.error);
  }, [stepIdx, token, trackStepView]);

  useEffect(() => {
    if (user && user.role !== "admin") {
      setLocation("/");
    }
  }, [user, setLocation]);

  useEffect(() => {
    if (finishedLocally) return;
    if (stepIdx > 1) return;
    const key = `welcome:${stepIsDone("welcome")}:${stepIdx}`;
    if (loadedThreadKeyRef.current === key) return;
    loadedThreadKeyRef.current = key;
    setMessages(buildWelcomeThread());
  }, [finishedLocally, stepIdx, stepIsDone, buildWelcomeThread]);

  useEffect(() => {
    if (finishedLocally || stepIdx !== 1 || vehicleFlowStarted) return;

    const vehicleAlreadyDone = stepIsDone("first_vehicle");
    if (vehicleAlreadyDone) {
      setFinishedLocally(true);
      return;
    }

    setVehicleFlowStarted(true);
    setVehicleIntroShown(false);
    collector.resetDraft();
    fipeLookup.resetCache();

    const vehicleCfg = getStepConfig("first_vehicle");
    const introMsgs = [...vehicleCfg.introMessages];

    void (async () => {
      for (const msg of introMsgs) {
        await appendAssistantWithDelay(msg, "vehicle");
      }
      const firstQ = VEHICLE_ONBOARDING_QUESTIONS[0];
      if (firstQ) {
        await appendAssistantWithDelay(firstQ.message, "vehicle");
      }
      setVehicleIntroShown(true);
    })();
  }, [
    finishedLocally,
    stepIdx,
    vehicleFlowStarted,
    stepIsDone,
    collector,
    fipeLookup,
    appendAssistantWithDelay,
  ]);

  useEffect(() => {
    const field = collector.currentQuestion?.field;
    const vehicleType = collector.draft.vehicleType;
    if (field !== "fipeBrand" || !vehicleType) return;
    void fipeLookup.loadBrands(vehicleType).catch(console.error);
  }, [collector.currentQuestion?.field, collector.draft.vehicleType, fipeLookup]);

  const handleWelcomeChip = async (option: QuickReply) => {
    if (busy || stepIdx !== 0) return;
    setBusy(true);
    setMessages((prev) => [
      ...prev,
      { id: `u-${Date.now()}`, role: "user", content: option.label },
    ]);
    try {
      await actions.completeWelcome();
    } catch (e: unknown) {
      const message = e instanceof Error ? e.message : "Tente novamente.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setBusy(false);
    }
  };

  const showNextVehicleQuestion = useCallback(
    async (nextIdx: number, draftOverride?: typeof collector.draft) => {
      const q = VEHICLE_ONBOARDING_QUESTIONS[nextIdx];
      if (!q) return;

      const draft = draftOverride ?? collector.draft;

      if (q.field === "confirm") {
        await appendAssistantWithDelay(collector.getConfirmMessage(draft), "vehicle");
      } else {
        await appendAssistantWithDelay(q.message, "vehicle");
      }
    },
    [appendAssistantWithDelay, collector],
  );

  const completeFipeYearAndFetch = useCallback(
    async (yearCode: string, yearLabel: string) => {
      if (fipeSubmittingRef.current) {
        throw new Error("Consulta FIPE já em andamento. Aguarde.");
      }
      if (!token) {
        throw new Error("Sessão expirada. Faça login novamente.");
      }

      const { vehicleType, fipeBrandCode, fipeModelCode, fipeBrandName, fipeModelName } =
        collector.draft;
      if (!vehicleType || !fipeBrandCode || !fipeModelCode || !fipeBrandName || !fipeModelName) {
        throw new Error("Dados FIPE incompletos. Recomece a consulta.");
      }

      fipeSubmittingRef.current = true;
      setBusy(true);
      try {
        collector.applyFipeYearAnswer(yearCode, yearLabel);

        const result = await fipeLookup.fetchDetailAndBuildResult({
          vehicleType,
          brandCode: fipeBrandCode,
          modelCode: fipeModelCode,
          yearCode,
          brandName: fipeBrandName,
          modelName: fipeModelName,
          yearLabel,
        });

        const { nextIdx, draft: fipeDraft } = collector.applyFipeLookupResult(result);
        await appendAssistantWithDelay(
          `Valor FIPE encontrado: ${formatBrlDisplay(result.fipeValue)} para ${result.name}.`,
          "vehicle",
        );
        await showNextVehicleQuestion(nextIdx, fipeDraft);

        void (async () => {
          try {
            const catalog = await convex.query(api.vehicleModelPhotos.getByFipeModel, {
              token,
              vehicleType: result.vehicleType,
              fipeBrandCode: result.fipeBrandCode,
              fipeModelCode: result.fipeModelCode,
            });
            if (catalog?.photoStorageId) {
              collector.setDraft((draft) => ({
                ...draft,
                photoStorageId: catalog.photoStorageId as Id<"_storage">,
              }));
            }
          } catch {
            /* foto do catálogo é opcional */
          }
        })();

      } finally {
        fipeSubmittingRef.current = false;
        setBusy(false);
      }
    },
    [appendAssistantWithDelay, collector, convex, fipeLookup, showNextVehicleQuestion, token],
  );

  const applyFipeSelection = useCallback(
    async (step: "brand" | "model" | "year", code: string, label: string) => {
      collector.clearFipeDisambiguation();

      if (step === "brand") {
        const { nextIdx, draft } = collector.applyFipeBrandAnswer(code, label);
        if (draft.vehicleType) {
          await fipeLookup.loadModels(draft.vehicleType, code);
        }
        await showNextVehicleQuestion(nextIdx, draft);
        return;
      }

      if (step === "model") {
        const { nextIdx, draft } = collector.applyFipeModelAnswer(code, label);
        const { vehicleType, fipeBrandCode } = draft;
        if (vehicleType && fipeBrandCode) {
          await fipeLookup.loadYears(vehicleType, fipeBrandCode, code);
        }
        await showNextVehicleQuestion(nextIdx, draft);
        return;
      }

      await completeFipeYearAndFetch(code, label);
    },
    [collector, completeFipeYearAndFetch, fipeLookup, showNextVehicleQuestion],
  );

  const handleFipeTextAnswer = useCallback(
    async (field: "fipeBrand" | "fipeModel" | "fipeYear", text: string) => {
      const trimmed = text.trim();
      if (!trimmed) {
        toast({ variant: "destructive", title: "Digite uma resposta." });
        return;
      }

      collector.appendUser(trimmed);
      collector.setComposerValue("");
      setBusy(true);

      try {
        if (field === "fipeBrand") {
          const match = await fipeLookup.resolveBrand(trimmed);
          if (match.type === "none") {
            toast({ variant: "destructive", title: FIPE_NOT_FOUND.fipeBrand });
            return;
          }
          if (match.type === "single") {
            await applyFipeSelection("brand", match.option.code, match.option.name);
            return;
          }
          collector.setFipeDisambiguation(
            "brand",
            match.options.map((o) => ({ id: o.code, label: o.name })),
          );
          if (collector.draft.vehicleType) {
            for (const option of match.options) {
              void fipeLookup.loadModels(collector.draft.vehicleType, option.code).catch(console.error);
            }
          }
          await appendAssistantWithDelay(FIPE_DISAMBIGUATION_MESSAGE, "vehicle");
          return;
        }

        if (field === "fipeModel") {
          const brandCode = collector.draft.fipeBrandCode;
          if (!brandCode) {
            toast({ variant: "destructive", title: "Selecione a marca primeiro." });
            return;
          }
          const match = await fipeLookup.resolveModel(trimmed, brandCode);
          if (match.type === "none") {
            const brandMatch = await fipeLookup.resolveBrand(trimmed);
            if (
              brandMatch.type === "multiple" ||
              (brandMatch.type === "single" && brandMatch.option.code !== brandCode)
            ) {
              toast({
                variant: "destructive",
                title: "Isso é uma marca, não um modelo",
                description: `Informe o modelo do veículo (ex.: CG 160). Marca atual: ${collector.draft.fipeBrandName ?? "—"}.`,
              });
              return;
            }
            toast({ variant: "destructive", title: FIPE_NOT_FOUND.fipeModel });
            return;
          }
          if (match.type === "single") {
            await applyFipeSelection("model", match.option.code, match.option.name);
            return;
          }
          collector.setFipeDisambiguation(
            "model",
            match.options.map((o) => ({ id: o.code, label: o.name })),
          );
          await appendAssistantWithDelay(FIPE_DISAMBIGUATION_MESSAGE, "vehicle");
          return;
        }

        const { fipeBrandCode, fipeModelCode } = collector.draft;
        if (!fipeBrandCode || !fipeModelCode) {
          toast({ variant: "destructive", title: "Selecione marca e modelo primeiro." });
          return;
        }
        const match = await fipeLookup.resolveYear(trimmed, fipeBrandCode, fipeModelCode);
        if (match.type === "none") {
          toast({ variant: "destructive", title: FIPE_NOT_FOUND.fipeYear });
          return;
        }
        if (match.type === "single") {
          await completeFipeYearAndFetch(match.option.code, match.option.name);
          return;
        }
        collector.setFipeDisambiguation(
          "year",
          match.options.map((o) => ({ id: o.code, label: o.name })),
        );
        await appendAssistantWithDelay(FIPE_DISAMBIGUATION_MESSAGE, "vehicle");
      } catch (e: unknown) {
        const message =
          e instanceof Error ? e.message : "Não foi possível consultar a Tabela FIPE.";
        toast({ variant: "destructive", title: "Erro na consulta FIPE", description: message });
      } finally {
        setBusy(false);
      }
    },
    [
      appendAssistantWithDelay,
      applyFipeSelection,
      collector,
      completeFipeYearAndFetch,
      fipeLookup,
      toast,
    ],
  );

  const handleVehicleChip = async (option: QuickReply) => {
    if (busy || stepIdx !== 1) return;

    const pendingFipe = collector.pendingFipeDisambiguation;
    if (pendingFipe) {
      setBusy(true);
      setSubmittingOptionId(option.id);
      try {
        await applyFipeSelection(pendingFipe.step, option.id, option.label);
      } catch (e: unknown) {
        const message = e instanceof Error ? e.message : "Erro inesperado.";
        toast({ variant: "destructive", title: "Erro", description: message });
      } finally {
        setSubmittingOptionId(null);
        setBusy(false);
      }
      return;
    }

    const q = collector.currentQuestion;
    if (!q) return;

    if (option.id === "skip" && q.optional) {
      setBusy(true);
      try {
        const skipResult = collector.applyAnswer("skip");
        if (!skipResult.ok) {
          toast({ variant: "destructive", title: skipResult.error ?? "Erro" });
          return;
        }
        const nextIdx = skipResult.nextQuestionIdx ?? collector.questionIdx;
        await showNextVehicleQuestion(nextIdx, skipResult.draft);
      } finally {
        setBusy(false);
      }
      return;
    }

    setBusy(true);
    setSubmittingOptionId(option.id);
    try {
      const result = collector.handleChipSelect(option);

      if (!result.ok) {
        toast({ variant: "destructive", title: result.error ?? "Erro" });
        return;
      }

      if (result.isRestart) {
        fipeLookup.resetCache();
        const firstQ = VEHICLE_ONBOARDING_QUESTIONS[0];
        if (firstQ) {
          await appendAssistantWithDelay("Sem problemas! Vamos recomeçar.", "vehicle");
          await appendAssistantWithDelay(firstQ.message, "vehicle");
        }
        return;
      }

      if (result.isConfirm) {
        const ok = await actions.createVehicleFromDraft(result.draft ?? collector.draft);
        if (ok) {
          await appendAssistantWithDelay(
            "Veículo cadastrado com sucesso! Seu estoque está começando a tomar forma.",
            "vehicle",
          );
        } else {
          await appendAssistantWithDelay(
            "Não foi possível concluir o cadastro. Verifique os dados e tente novamente.",
            "vehicle",
          );
        }
        return;
      }

      if (result.nextQuestionIdx !== undefined) {
        await showNextVehicleQuestion(result.nextQuestionIdx, result.draft);
      }
    } catch (e: unknown) {
      const message = e instanceof Error ? e.message : "Erro inesperado.";
      toast({ variant: "destructive", title: "Erro", description: message });
      await appendAssistantWithDelay(
        `Ocorreu um erro: ${message}. Tente confirmar novamente.`,
        "vehicle",
      );
    } finally {
      setSubmittingOptionId(null);
      setBusy(false);
    }
  };

  const handlePhotoChange = useCallback(
    (storageId: string) => {
      collector.setDraft((draft) => ({
        ...draft,
        photoStorageId: storageId as Id<"_storage">,
        photoUploadedByUser: true,
      }));
    },
    [collector],
  );

  const handlePhotoConfirm = async () => {
    if (busy || stepIdx !== 1) return;
    setBusy(true);
    try {
      const result = collector.applyPhotoContinue();
      if (!result.ok) {
        toast({ variant: "destructive", title: result.error ?? "Erro" });
        return;
      }
      if (result.nextQuestionIdx !== undefined) {
        await showNextVehicleQuestion(result.nextQuestionIdx, result.draft);
      }
    } finally {
      setBusy(false);
    }
  };

  const handleVehicleTextSubmit = async () => {
    if (busy || stepIdx !== 1) return;

    const field = collector.currentQuestion?.field;
    if (isFipeField(field)) {
      await handleFipeTextAnswer(field, collector.composerValue);
      return;
    }

    setBusy(true);
    try {
      const result = collector.handleTextSubmit();
      if (!result.ok) {
        toast({ variant: "destructive", title: result.error ?? "Erro" });
        return;
      }
      if (result.nextQuestionIdx !== undefined) {
        await showNextVehicleQuestion(result.nextQuestionIdx, result.draft);
      }
    } finally {
      setBusy(false);
    }
  };

  const allMessages: ChatThreadMessage[] =
    stepIdx === 0 ? messages : [...messages, ...collector.vehicleMessages];

  const showWelcomeChips =
    stepIdx === 0 &&
    stepConfig?.inputMode === "chips" &&
    !stepIsDone("welcome") &&
    !busy;

  const vehicleQuestion = collector.currentQuestion;

  const vehicleChipOptions: QuickReply[] = (() => {
    if (collector.pendingFipeDisambiguation) {
      return collector.pendingFipeDisambiguation.options;
    }
    if (!vehicleQuestion) return [];
    if (vehicleQuestion.inputMode === "chips") {
      return vehicleQuestion.chipOptions ?? [];
    }
    if (vehicleQuestion.optional && vehicleQuestion.chipOptions) {
      return vehicleQuestion.chipOptions;
    }
    return [];
  })();

  const showVehicleChips =
    stepIdx === 1 &&
    vehicleChipOptions.length > 0 &&
    (collector.pendingFipeDisambiguation !== null ||
      vehicleQuestion?.inputMode === "chips" ||
      vehicleQuestion?.optional === true) &&
    !finishedLocally &&
    vehicleIntroShown;

  const showVehiclePhotoUpload =
    stepIdx === 1 &&
    vehicleQuestion?.inputMode === "photo" &&
    collector.pendingFipeDisambiguation === null &&
    !finishedLocally &&
    vehicleIntroShown;

  const showVehicleComposer =
    stepIdx === 1 &&
    (vehicleQuestion?.inputMode === "text" || isFipeField(vehicleQuestion?.field)) &&
    collector.pendingFipeDisambiguation === null &&
    !finishedLocally &&
    vehicleIntroShown;

  if (user?.role !== "admin") return null;

  if (!dashboard) {
    return (
      <div className="flex h-full min-h-[50vh] items-center justify-center">
        <Loader2 className="h-8 w-8 animate-spin text-primary" />
      </div>
    );
  }

  if (finishedLocally) {
    return (
      <div className="flex h-full min-h-0 flex-col items-center justify-center px-6">
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          className="max-w-md space-y-6 text-center"
        >
          <div className="mx-auto flex justify-center">
            <PlatformLogo variant="mark" height={72} />
          </div>
          <h2 className="text-2xl font-black text-foreground sm:text-3xl">
            Tudo pronto!
          </h2>
          <p className="text-sm leading-relaxed text-muted-foreground sm:text-base">
            Sua operação está configurada. Agora é cadastrar veículos, registrar custos e
            acompanhar o lucro no painel.
          </p>
          <Button
            className="bg-gradient-gold hover:brightness-110 rounded-xl px-10 font-black uppercase tracking-widest"
            onClick={() => setLocation("/")}
          >
            Ir para o painel
          </Button>
        </motion.div>
      </div>
    );
  }

  return (
    <div className="flex h-full min-h-0 flex-col bg-background">
      <div className="mx-auto flex w-full max-w-2xl flex-1 min-h-0 flex-col">
        <ChatThread
          messages={allMessages}
          className="min-h-0 flex-1"
          isTyping={isTyping || fipeLookup.loading}
          footer={
            showWelcomeChips && stepConfig?.chipOptions ? (
              <ChatQuickReplies
                options={stepConfig.chipOptions}
                onSelect={(option) => void handleWelcomeChip(option)}
                disabled={busy}
              />
            ) : undefined
          }
        />
        {showVehiclePhotoUpload && (
          <ChatPhotoUpload
            value={(collector.draft.photoStorageId as string) || ""}
            onChange={handlePhotoChange}
            onConfirm={() => void handlePhotoConfirm()}
            disabled={busy}
            hasCatalogPhoto={
              Boolean(collector.draft.photoStorageId) &&
              !collector.draft.photoUploadedByUser
            }
          />
        )}
        {showVehicleComposer && (
          <ChatComposer
            value={collector.composerValue}
            onChange={collector.handleComposerChange}
            onSubmit={() => void handleVehicleTextSubmit()}
            placeholder={vehicleQuestion?.placeholder ?? "Digite sua resposta..."}
            disabled={busy || fipeLookup.loading}
            prefix={vehicleQuestion?.field === "salePrice" ? "R$" : undefined}
            inputMode={vehicleQuestion?.field === "salePrice" ? "numeric" : "text"}
          />
        )}
        {showVehicleChips && vehicleChipOptions.length > 0 && (
          <div className="shrink-0 border-t border-border bg-background/95 px-4 py-3 backdrop-blur-md sm:px-6">
            <ChatQuickReplies
              options={vehicleChipOptions}
              onSelect={(option) => void handleVehicleChip(option)}
              disabled={busy || fipeLookup.loading}
              loadingOptionId={submittingOptionId}
            />
          </div>
        )}
      </div>
    </div>
  );
}
