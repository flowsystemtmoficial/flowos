import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { useLocation } from "wouter";
import { useQuery, useMutation, useAction } from "convex/react";
import { api } from "@convex/_generated/api";
import { Loader2 } from "lucide-react";
import { useAuth } from "@/hooks/use-auth";
import { useMyCTWithLanding } from "@/hooks/use-my-ct-landing";
import { useToast } from "@/hooks/use-toast";
import {
  applyModalitySectionHeaders,
  buildModalityEditorState,
  editorStateToPersistPayload,
  MODALITY_SECTION_SUBTITLE,
} from "@/lib/landingModalities";
import { validateFoundedYearInput } from "@/lib/landingStats";
import { seedLandingPageFromFoundedYear } from "@/lib/ctLandingDefaults";
import { DAYS_OF_WEEK, LAST_STEP_IDX, STEP_META } from "../useOnboardingFlow";
import { ChatMessageList } from "./ChatMessageList";
import { ChatInput } from "./ChatInput";
import { ChatProgressBar } from "@/components/chat/ChatProgressBar";
import { createDefaultDraft } from "./defaultDraft";
import {
  getActiveTurns,
  getFirstTurnId,
  getNextTurnId,
  getTurn,
  resolveBotMessage,
} from "./onboardingScript";
import type {
  ChatContext,
  ChatMessage,
  ChatWidgetType,
  OnboardingDraft,
  SessionTurn,
} from "./types";
import {
  buildResumeMessages,
  nextMessageId,
  useChatEngineHelpers,
  useChatInputState,
} from "./useChatEngine";
import { ChatNotificationsWidget } from "./widgets/ChatNotificationsWidget";
import { ChatModulesWidget } from "./widgets/ChatModulesWidget";
import { ChatPlanConfirmWidget } from "./widgets/ChatPlanConfirmWidget";
import { ChatModalitiesWidget } from "./widgets/ChatModalitiesWidget";
import { ChatTurmaWidget } from "./widgets/ChatTurmaWidget";
import { ChatUploadWidget } from "./widgets/ChatUploadWidget";
import { ChatShareWidget } from "./widgets/ChatShareWidget";

const TYPING_DELAY_MS = 400;

function applyDraftPatch(
  draft: OnboardingDraft,
  patch?: Partial<OnboardingDraft>,
): OnboardingDraft {
  if (!patch) return draft;
  return {
    ...draft,
    ...patch,
    settingsForm: patch.settingsForm
      ? { ...draft.settingsForm, ...patch.settingsForm }
      : draft.settingsForm,
    landingForm: patch.landingForm
      ? { ...draft.landingForm, ...patch.landingForm }
      : draft.landingForm,
    turmaForm: patch.turmaForm ? { ...draft.turmaForm, ...patch.turmaForm } : draft.turmaForm,
    notificationPrefs: patch.notificationPrefs ?? draft.notificationPrefs,
    modulePrefs: patch.modulePrefs
      ? { ...draft.modulePrefs, ...patch.modulePrefs }
      : draft.modulePrefs,
  };
}

export function OnboardingChatFlow() {
  const [, setLocation] = useLocation();
  const { token, user } = useAuth();
  const { toast } = useToast();
  const myCT = useMyCTWithLanding();

  const dashboard = useQuery(api.onboarding.getDashboard, token ? { token } : "skip");
  const logoUrl = useQuery(
    api.auth.getFileUrl,
    dashboard?.row?.draftCtLogo &&
      !dashboard.row.draftCtLogo.startsWith("http") &&
      !dashboard.row.draftCtLogo.startsWith("data:")
      ? { storageId: dashboard.row.draftCtLogo }
      : "skip",
  );

  const ensureStarted = useMutation(api.onboarding.ensureStarted);
  const saveDraft = useMutation(api.onboarding.saveDraft);
  const markStepCompleted = useMutation(api.onboarding.markStepCompleted);
  const syncFromData = useMutation(api.onboarding.syncFromData);
  const completeFlow = useMutation(api.onboarding.completeFlow);
  const trackStepView = useMutation(api.onboarding.trackStepView);
  const createPlan = useAction(api.plans.createPlan);
  const createTurma = useMutation(api.categories.createCategory);
  const updateCT = useMutation(api.cts.updateCT);
  const generateUploadUrl = useMutation(api.cts.generateUploadUrl);

  const [stepIdx, setStepIdx] = useState(0);
  const [subStepId, setSubStepId] = useState("");
  const [draft, setDraft] = useState<OnboardingDraft>(createDefaultDraft);
  const [messages, setMessages] = useState<ChatMessage[]>([]);
  const [sessionTurns, setSessionTurns] = useState<SessionTurn[]>([]);
  const [inputValue, setInputValue] = useState("");
  const [isTyping, setIsTyping] = useState(false);
  const [savingBusy, setSavingBusy] = useState(false);
  const [finishedLocally, setFinishedLocally] = useState(false);
  const [uploadProgress, setUploadProgress] = useState(0);
  const [isUploading, setIsUploading] = useState(false);
  const [initialized, setInitialized] = useState(false);

  const lastDraftHashRef = useRef("");
  const lastAutosaveEventAt = useRef(0);
  const completedRef = useRef(false);
  const modalitiesEditorCtIdRef = useRef<string | null>(null);
  const sessionTurnsRef = useRef<SessionTurn[]>([]);
  sessionTurnsRef.current = sessionTurns;

  const recordSessionTurn = useCallback((stepId: string, turnId: string, userDisplay: string) => {
    setSessionTurns((prev) => {
      const idx = prev.findIndex((s) => s.stepId === stepId && s.turnId === turnId);
      if (idx >= 0) {
        const next = [...prev];
        next[idx] = { stepId, turnId, userDisplay };
        return next;
      }
      return [...prev, { stepId, turnId, userDisplay }];
    });
  }, []);

  const mergedDone = dashboard?.mergedCompletedStepIds ?? [];
  const inferredDone = dashboard?.inferredStepIds ?? [];
  const currentStepId = STEP_META[stepIdx]?.id ?? "welcome";

  const inviteLink = useMemo(() => {
    if (myCT?.customDomain) {
      return `${window.location.protocol}//${myCT.customDomain}/autoatendimento`;
    }
    if (!myCT?.subdomain) return `${window.location.origin}/autoatendimento`;
    const protocol = window.location.protocol;
    const hostname = window.location.hostname;
    const port = window.location.port;
    const baseDomain =
      hostname === "localhost" ? `localhost:${port}` : hostname.replace("admin.", "");
    return `${protocol}//${myCT.subdomain}.${baseDomain}/autoatendimento`;
  }, [myCT?.subdomain, myCT?.customDomain]);

  const modalities = useMemo(
    () =>
      draft.modalitiesList.length > 0
        ? draft.modalitiesList
        : (myCT?.modalities?.map((m) => m.name) ?? []),
    [draft.modalitiesList, myCT?.modalities],
  );

  const chatContext: ChatContext = useMemo(
    () => ({
      stepId: currentStepId as ChatContext["stepId"],
      subStepId,
      draft,
      ctName: myCT?.name,
      inferredDone,
      mergedDone,
      modalities,
      inviteLink,
    }),
    [currentStepId, subStepId, draft, myCT?.name, inferredDone, mergedDone, modalities, inviteLink],
  );

  const { inputMode, quickReplies, placeholder } = useChatInputState(chatContext);
  const { getInitialSubStep, shouldSkipStep } = useChatEngineHelpers();

  useEffect(() => {
    if (user && user.role !== "admin") setLocation("/");
  }, [user, setLocation]);

  useEffect(() => {
    if (!token) return;
    ensureStarted({ token }).catch(console.error);
  }, [ensureStarted, token]);

  useEffect(() => {
    if (!token) return;
    void syncFromData({ token }).catch(console.error);
  }, [syncFromData, token]);

  useEffect(() => {
    if (!dashboard?.row || initialized) return;
    let serverIdx = dashboard.row.currentStepIndex ?? 0;
    while (serverIdx <= LAST_STEP_IDX && mergedDone.includes(STEP_META[serverIdx]?.id ?? "")) {
      serverIdx += 1;
    }
    setStepIdx(serverIdx);

    const initialDraft = createDefaultDraft();
    if (dashboard.row.notificationPrefs) {
      initialDraft.notificationPrefs = dashboard.row.notificationPrefs;
    }
    if (dashboard.row.draftPlanName) initialDraft.draftPlanName = dashboard.row.draftPlanName;
    if (dashboard.row.draftPlanAmount) initialDraft.draftPlanAmount = dashboard.row.draftPlanAmount;
    if (dashboard.row.draftPlanType) initialDraft.draftPlanType = dashboard.row.draftPlanType;
    if (dashboard.row.draftCreatedPlanNames?.length) {
      initialDraft.createdPlanNames = dashboard.row.draftCreatedPlanNames;
    }
    const savedSessionTurns = dashboard.row.draftChatSessionTurns ?? [];
    setSessionTurns(savedSessionTurns);
    if (dashboard.row.draftCtPhone) initialDraft.settingsForm.phone = dashboard.row.draftCtPhone;
    if (dashboard.row.draftCtFoundedYear !== undefined) {
      initialDraft.settingsForm.foundedYear = String(dashboard.row.draftCtFoundedYear);
    }
    if (dashboard.row.draftCtAddress)
      initialDraft.settingsForm.address = dashboard.row.draftCtAddress;
    if (dashboard.row.draftCtInstagram)
      initialDraft.settingsForm.instagram = dashboard.row.draftCtInstagram;
    if (dashboard.row.draftCtLogo) initialDraft.settingsForm.logo = dashboard.row.draftCtLogo;
    if (mergedDone.includes("modules") && myCT) {
      initialDraft.modulePrefs = {
        storeEnabled: !!myCT.storeEnabled,
        eventsEnabled: !!myCT.eventsEnabled,
        siteEnabled: myCT.siteEnabled === true,
        sponsorsEnabled: myCT.sponsorsEnabled === true,
      };
    }
    if (dashboard.row.draftTurmaModalities?.length) {
      initialDraft.turmaForm = {
        ...initialDraft.turmaForm,
        name: dashboard.row.draftTurmaName ?? "",
        startTime: dashboard.row.draftTurmaStartTime ?? "19:00",
        endTime: dashboard.row.draftTurmaEndTime ?? "20:00",
        selectedDays: dashboard.row.draftTurmaDays ?? [],
        selectedModalities: dashboard.row.draftTurmaModalities ?? [],
        selectedTargets: (dashboard.row.draftTurmaTargetAudience ?? ["Adulto"]).slice(0, 1),
        selectedGenders: (dashboard.row.draftTurmaGender ?? ["Misto"]).slice(0, 1),
        iconType: dashboard.row.draftTurmaIcon ?? "karate",
        schedule: dashboard.row.draftTurmaSchedule ?? "",
        time: dashboard.row.draftTurmaTime ?? "",
        target: dashboard.row.draftTurmaTarget ?? "Adulto",
      };
    }
    setDraft(initialDraft);

    const stepId = STEP_META[serverIdx]?.id ?? "welcome";
    const ctx: ChatContext = {
      stepId: stepId as ChatContext["stepId"],
      subStepId: "",
      draft: initialDraft,
      ctName: myCT?.name,
      inferredDone,
      mergedDone,
      modalities: myCT?.modalities?.map((m) => m.name) ?? [],
      inviteLink,
    };
    const sub = getInitialSubStep(stepId, ctx, dashboard.row.draftChatSubStep);
    setSubStepId(sub);
    setMessages(buildResumeMessages(serverIdx, sub, { ...ctx, subStepId: sub }, savedSessionTurns));
    setInitialized(true);
  }, [dashboard?.row, initialized, myCT, inferredDone, mergedDone, inviteLink, getInitialSubStep]);

  useEffect(() => {
    if (!myCT?._id || !dashboard?.row) return;
    setDraft((prev) => ({
      ...prev,
      settingsForm: {
        phone: myCT.phone || dashboard.row?.draftCtPhone || prev.settingsForm.phone,
        foundedYear:
          myCT.foundedYear !== undefined ? String(myCT.foundedYear) : prev.settingsForm.foundedYear,
        address: myCT.address || prev.settingsForm.address,
        instagram: myCT.instagram || prev.settingsForm.instagram,
        facebook: myCT.facebook || prev.settingsForm.facebook,
        youtube: myCT.youtube || prev.settingsForm.youtube,
        logo: myCT.logo || prev.settingsForm.logo,
      },
    }));
    if (modalitiesEditorCtIdRef.current !== myCT._id) {
      modalitiesEditorCtIdRef.current = myCT._id;
      const editor = buildModalityEditorState(myCT.modalities, myCT.landingPage?.modalities);
      setDraft((prev) => ({
        ...prev,
        modalitiesEditor: editor,
        modalitiesList: editor.items.map((i) => i.name).filter(Boolean),
      }));
    }
  }, [myCT?._id, dashboard?.row]);

  useEffect(() => {
    if (!token || !initialized) return;
    const id = STEP_META[stepIdx]?.id;
    if (!id) return;
    void trackStepView({ token, stepId: id }).catch(console.error);
  }, [stepIdx, token, trackStepView, initialized]);

  const persistDraft = useCallback(
    async (extras?: {
      track?: boolean;
      stepIndexOverride?: number;
      subStepOverride?: string;
      force?: boolean;
    }) => {
      if (!token || !dashboard?.row || dashboard.row.status !== "in_progress") return;
      const now = Date.now();
      let track = extras?.track;
      if (track && now - lastAutosaveEventAt.current < 90_000) track = false;
      if (track) lastAutosaveEventAt.current = now;

      const effectiveStepIdx = extras?.stepIndexOverride ?? stepIdx;
      const effectiveSubStep = extras?.subStepOverride ?? subStepId;
      const mainTurma = draft.turmaForm;

      const turns = sessionTurnsRef.current;
      const draftHash = JSON.stringify({ effectiveStepIdx, effectiveSubStep, draft, turns });
      if (!extras?.force && draftHash === lastDraftHashRef.current) return;
      lastDraftHashRef.current = draftHash;

      try {
        await saveDraft({
          token,
          currentStepIndex: effectiveStepIdx,
          draftChatSubStep: effectiveSubStep,
          draftChatSessionTurns: turns,
          draftCreatedPlanNames: draft.createdPlanNames,
          notificationPrefs: draft.notificationPrefs,
          draftPlanName: draft.draftPlanName,
          draftPlanDescription: draft.draftPlanDescription,
          draftPlanAmount: draft.draftPlanAmount,
          draftPlanType: draft.draftPlanType,
          draftTurmaName: mainTurma.name,
          draftTurmaSchedule: mainTurma.schedule,
          draftTurmaTime: mainTurma.time,
          draftTurmaStartTime: mainTurma.startTime,
          draftTurmaEndTime: mainTurma.endTime,
          draftTurmaDays: mainTurma.selectedDays,
          draftTurmaModalities: mainTurma.selectedModalities,
          draftTurmaTargetAudience: mainTurma.selectedTargets,
          draftTurmaGender: mainTurma.selectedGenders,
          draftTurmaTarget: mainTurma.target,
          draftTurmaIcon: mainTurma.iconType,
          draftCtPhone: draft.settingsForm.phone,
          draftCtFoundedYear: draft.settingsForm.foundedYear
            ? Number.parseInt(draft.settingsForm.foundedYear, 10)
            : undefined,
          draftCtAddress: draft.settingsForm.address,
          draftCtInstagram: draft.settingsForm.instagram,
          draftCtFacebook: draft.settingsForm.facebook,
          draftCtYoutube: draft.settingsForm.youtube,
          draftCtLogo: draft.settingsForm.logo,
          trackAutosave: track,
        });
      } catch {
        /* silenciar autosave */
      }
    },
    [dashboard?.row, draft, saveDraft, stepIdx, subStepId, token],
  );

  useEffect(() => {
    const t = setTimeout(() => void persistDraft(), 4000);
    return () => clearTimeout(t);
  }, [persistDraft, sessionTurns]);

  useEffect(() => {
    const flush = () => void persistDraft({ force: true });
    const onVisibility = () => {
      if (document.visibilityState === "hidden") flush();
    };
    window.addEventListener("beforeunload", flush);
    document.addEventListener("visibilitychange", onVisibility);
    return () => {
      window.removeEventListener("beforeunload", flush);
      document.removeEventListener("visibilitychange", onVisibility);
    };
  }, [persistDraft]);

  const appendBotMessage = useCallback((stepId: string, turnId: string, ctx: ChatContext) => {
    const turn = getTurn(stepId, turnId);
    if (!turn || turn.skipIf?.(ctx)) return;
    setMessages((prev) => [
      ...prev,
      {
        id: nextMessageId(),
        role: "bot",
        content: resolveBotMessage(turn, ctx),
        timestamp: Date.now(),
        widget: turn.widget,
      },
    ]);
  }, []);

  const showTypingThen = useCallback((fn: () => void) => {
    setIsTyping(true);
    setTimeout(() => {
      setIsTyping(false);
      fn();
    }, TYPING_DELAY_MS);
  }, []);

  const advanceToStep = useCallback(
    (nextIdx: number, updatedDraft?: OnboardingDraft) => {
      const d = updatedDraft ?? draft;
      let idx = nextIdx;
      while (idx <= LAST_STEP_IDX) {
        const sid = STEP_META[idx]?.id;
        if (!sid) break;
        const ctx: ChatContext = {
          stepId: sid as ChatContext["stepId"],
          subStepId: "",
          draft: d,
          ctName: myCT?.name,
          inferredDone,
          mergedDone,
          modalities,
          inviteLink,
        };
        if (!shouldSkipStep(sid, ctx)) {
          const firstTurn = getFirstTurnId(sid, ctx);
          setStepIdx(idx);
          setSubStepId(firstTurn);
          showTypingThen(() => appendBotMessage(sid, firstTurn, { ...ctx, subStepId: firstTurn }));
          void persistDraft({ stepIndexOverride: idx, subStepOverride: firstTurn, force: true });
          return;
        }
        idx += 1;
      }
    },
    [
      draft,
      myCT?.name,
      inferredDone,
      mergedDone,
      modalities,
      inviteLink,
      shouldSkipStep,
      showTypingThen,
      appendBotMessage,
      persistDraft,
    ],
  );

  const completeCurrentStep = useCallback(
    async (stepId: string) => {
      if (!token) return;
      const nextIdx = Math.min(stepIdx + 1, LAST_STEP_IDX);
      await markStepCompleted({
        token,
        stepId,
        notificationPrefs: stepId === "notifications" ? draft.notificationPrefs : undefined,
        currentStepIndex: nextIdx,
      });
      await persistDraft({ track: true, stepIndexOverride: nextIdx, force: true });

      if (stepId === "share") {
        completedRef.current = true;
        setFinishedLocally(true);
        return;
      }

      if (nextIdx > stepIdx) {
        advanceToStep(nextIdx);
      }
    },
    [token, stepIdx, draft.notificationPrefs, markStepCompleted, persistDraft, advanceToStep],
  );

  const resetPlanDraftFields = useCallback(
    (base: OnboardingDraft): OnboardingDraft => ({
      ...base,
      draftPlanName: "",
      draftPlanDescription: "",
      draftPlanAmount: 99,
      draftPlanType: "monthly",
    }),
    [],
  );

  const handleFinishPlanStep = useCallback(async () => {
    if (!token) return;
    setSavingBusy(true);
    try {
      await syncFromData({ token });
      await completeCurrentStep("plan");
    } catch (e: unknown) {
      const message = e instanceof Error ? e.message : "Erro desconhecido";
      toast({ variant: "destructive", title: "Erro ao continuar", description: message });
    } finally {
      setSavingBusy(false);
    }
  }, [token, syncFromData, completeCurrentStep, toast]);

  const handleCreateSinglePlan = useCallback(async () => {
    if (!token) return;
    const name = draft.draftPlanName.trim();
    if (!name) {
      toast({ variant: "destructive", title: "Informe o nome do plano" });
      return;
    }

    setSavingBusy(true);
    try {
      await createPlan({
        token,
        name,
        description: draft.draftPlanDescription.trim() || undefined,
        amount: draft.draftPlanAmount,
        type: draft.draftPlanType,
      });
      await syncFromData({ token });

      const updatedDraft: OnboardingDraft = {
        ...draft,
        createdPlanNames: [...draft.createdPlanNames, name],
      };
      setDraft(updatedDraft);

      const nextSub = "plan_add_more";
      setSubStepId(nextSub);
      void persistDraft({ subStepOverride: nextSub, force: true });

      const ctx: ChatContext = {
        ...chatContext,
        draft: updatedDraft,
        subStepId: nextSub,
      };
      showTypingThen(() => appendBotMessage("plan", nextSub, ctx));

      toast({
        title: "Plano criado!",
        description: `${name} — ${new Intl.NumberFormat("pt-BR", { style: "currency", currency: "BRL" }).format(draft.draftPlanAmount)}`,
      });
    } catch (e: unknown) {
      const message = e instanceof Error ? e.message : "Erro desconhecido";
      toast({ variant: "destructive", title: "Erro ao criar plano", description: message });
    } finally {
      setSavingBusy(false);
    }
  }, [
    token,
    draft,
    createPlan,
    syncFromData,
    persistDraft,
    chatContext,
    showTypingThen,
    appendBotMessage,
    toast,
  ]);

  const handleStepPersistence = useCallback(
    async (stepId: string): Promise<boolean> => {
      if (!token) return false;
      setSavingBusy(true);
      try {
        if (stepId === "modules") {
          await updateCT({
            token,
            storeEnabled: draft.modulePrefs.storeEnabled,
            eventsEnabled: draft.modulePrefs.eventsEnabled,
            siteEnabled: draft.modulePrefs.siteEnabled,
            sponsorsEnabled: draft.modulePrefs.sponsorsEnabled,
          });
        } else if (stepId === "modalidades" && myCT) {
          const items = draft.modalitiesList.map((name) => ({
            name,
            description: "",
            image: undefined as string | undefined,
          }));
          const editor = applyModalitySectionHeaders({
            sectionTitle: "",
            sectionSubtitle: MODALITY_SECTION_SUBTITLE,
            items,
          });
          const payload = editorStateToPersistPayload(editor);
          await updateCT({
            token,
            modalities: payload.operational,
            landingPage: {
              ...myCT.landingPage,
              modalities: payload.landingSection,
            } as typeof myCT.landingPage,
          });
        } else if (stepId === "turma") {
          const turma = draft.turmaForm;
          const startNum = Number.parseInt(turma.startTime.replace(":", ""), 10);
          const endNum = Number.parseInt(turma.endTime.replace(":", ""), 10);
          if (endNum <= startNum) {
            toast({
              variant: "destructive",
              title: "Horário inválido",
              description: "A hora de fim deve ser posterior à hora de início.",
            });
            return false;
          }
          await createTurma({
            token,
            name: turma.selectedModalities.join(" + "),
            startTime: turma.startTime,
            endTime: turma.endTime,
            days: turma.selectedDays,
            modalities: turma.selectedModalities,
            targetAudience: turma.selectedTargets,
            gender: turma.selectedGenders,
            iconType: turma.iconType || undefined,
            schedule: DAYS_OF_WEEK.filter((d) => turma.selectedDays.includes(d.id))
              .map((d) => d.short)
              .join(", "),
            time: `${turma.startTime}-${turma.endTime}`,
            target: turma.selectedTargets[0],
          });
        } else if (stepId === "settings" && myCT) {
          const phone = draft.settingsForm.phone.trim();
          if (!phone) {
            toast({ variant: "destructive", title: "Telefone obrigatório" });
            return false;
          }
          const yearCheck = validateFoundedYearInput(draft.settingsForm.foundedYear);
          if (!yearCheck.ok) {
            toast({ variant: "destructive", title: yearCheck.message });
            return false;
          }
          const seededLanding = seedLandingPageFromFoundedYear(
            myCT.landingPage,
            yearCheck.year,
            myCT.name,
          );
          await updateCT({
            token,
            phone,
            foundedYear: yearCheck.year,
            address: draft.settingsForm.address.trim() || undefined,
            instagram: draft.settingsForm.instagram.trim() || undefined,
            facebook: draft.settingsForm.facebook.trim() || undefined,
            youtube: draft.settingsForm.youtube.trim() || undefined,
            logo: draft.settingsForm.logo || undefined,
            landingPage: {
              ...seededLanding,
              contact: {
                ...seededLanding.contact,
                ...myCT.landingPage?.contact,
                whatsapp: phone || undefined,
              },
            } as typeof myCT.landingPage,
          });
        } else if (stepId === "share") {
          await markStepCompleted({
            token,
            stepId: "share",
            shareConfirmedAt: Date.now(),
            currentStepIndex: LAST_STEP_IDX,
          });
          await completeFlow({ token });
          setMessages((prev) => [
            ...prev,
            {
              id: nextMessageId(),
              role: "bot",
              content: "Parabéns! Sua academia está configurada. Redirecionando para o painel...",
              timestamp: Date.now(),
            },
          ]);
          setTimeout(() => setLocation("/"), 2000);
          return true;
        }

        await syncFromData({ token });
        await completeCurrentStep(stepId);
        return true;
      } catch (e: unknown) {
        const message = e instanceof Error ? e.message : "Erro desconhecido";
        toast({ variant: "destructive", title: "Erro ao salvar", description: message });
        return false;
      } finally {
        setSavingBusy(false);
      }
    },
    [
      token,
      draft,
      myCT,
      updateCT,
      createTurma,
      syncFromData,
      completeCurrentStep,
      completeFlow,
      setLocation,
      toast,
      markStepCompleted,
    ],
  );

  const advanceTurn = useCallback(
    (nextSubStep: string | null, updatedDraft: OnboardingDraft, userDisplay: string) => {
      const turn = getTurn(currentStepId, subStepId);
      recordSessionTurn(currentStepId, subStepId, userDisplay);

      if (!nextSubStep) {
        if (turn?.isLastInStep) {
          if (turn.inputMode === "widget") {
            void handleStepPersistence(currentStepId);
          } else {
            void handleStepPersistence(currentStepId);
          }
        }
        return;
      }

      const ctx: ChatContext = {
        ...chatContext,
        draft: updatedDraft,
        subStepId: nextSubStep,
      };

      setSubStepId(nextSubStep);
      setDraft(updatedDraft);
      void persistDraft({ subStepOverride: nextSubStep, force: true });

      showTypingThen(() => appendBotMessage(currentStepId, nextSubStep, ctx));
    },
    [
      currentStepId,
      subStepId,
      chatContext,
      handleStepPersistence,
      persistDraft,
      showTypingThen,
      appendBotMessage,
      recordSessionTurn,
    ],
  );

  const handleUserInput = useCallback(
    (raw: string) => {
      const turn = getTurn(currentStepId, subStepId);
      if (!turn || turn.inputMode === "widget") return;

      if (subStepId === "plan_add_more") {
        const isAddAnother = raw === "add_another";
        const label = isAddAnother ? "Adicionar outro plano" : "Continuar";
        recordSessionTurn(currentStepId, subStepId, label);
        setMessages((prev) => [
          ...prev,
          { id: nextMessageId(), role: "user", content: label, timestamp: Date.now() },
        ]);

        void persistDraft({ force: true });

        if (isAddAnother) {
          const resetDraft = resetPlanDraftFields(draft);
          const nextSub = "plan_name";
          setDraft(resetDraft);
          setSubStepId(nextSub);
          void persistDraft({ subStepOverride: nextSub, force: true });
          showTypingThen(() =>
            appendBotMessage("plan", nextSub, {
              ...chatContext,
              draft: resetDraft,
              subStepId: nextSub,
            }),
          );
        } else {
          void handleFinishPlanStep();
        }
        return;
      }

      if (!turn.validate) {
        advanceTurn(null, draft, raw);
        return;
      }

      const result = turn.validate(raw, chatContext);
      if (!result.ok) {
        showTypingThen(() => {
          setMessages((prev) => [
            ...prev,
            {
              id: nextMessageId(),
              role: "bot",
              content: result.error,
              timestamp: Date.now(),
            },
          ]);
        });
        return;
      }

      const updatedDraft = applyDraftPatch(draft, result.patch);

      setMessages((prev) => [
        ...prev,
        { id: nextMessageId(), role: "user", content: result.userDisplay, timestamp: Date.now() },
      ]);
      setInputValue("");

      const nextId =
        result.nextSubStep ??
        getNextTurnId(currentStepId, subStepId, { ...chatContext, draft: updatedDraft });
      if (turn.isLastInStep && !nextId) {
        setDraft(updatedDraft);
        void handleStepPersistence(currentStepId);
        return;
      }
      advanceTurn(nextId, updatedDraft, result.userDisplay);
    },
    [
      currentStepId,
      subStepId,
      draft,
      chatContext,
      advanceTurn,
      showTypingThen,
      handleStepPersistence,
      handleFinishPlanStep,
      resetPlanDraftFields,
      persistDraft,
      appendBotMessage,
      recordSessionTurn,
    ],
  );

  const handleQuickReply = useCallback(
    (value: string, label: string) => {
      handleUserInput(value === label ? label : value);
    },
    [handleUserInput],
  );

  const handleUpload = useCallback(
    async (file: File) => {
      if (!token) return;
      const ALLOWED = ["image/jpeg", "image/png", "image/webp"];
      if (!ALLOWED.includes(file.type)) {
        toast({
          variant: "destructive",
          title: "Formato inválido",
          description: "Use JPG, PNG ou WebP.",
        });
        return;
      }
      setIsUploading(true);
      setUploadProgress(10);
      try {
        const uploadUrl = await generateUploadUrl({ token });
        setUploadProgress(30);
        const result = await fetch(uploadUrl, {
          method: "POST",
          headers: { "Content-Type": file.type },
          body: file,
        });
        if (!result.ok) throw new Error("Falha no upload");
        const { storageId } = await result.json();
        setUploadProgress(100);
        setDraft((prev) => ({
          ...prev,
          settingsForm: { ...prev.settingsForm, logo: storageId },
        }));
      } catch (e: unknown) {
        const message = e instanceof Error ? e.message : "Erro no upload";
        toast({ variant: "destructive", title: "Erro no upload", description: message });
      } finally {
        setIsUploading(false);
        setTimeout(() => setUploadProgress(0), 1000);
      }
    },
    [token, generateUploadUrl, toast],
  );

  const renderWidget = useCallback(
    (widget: ChatWidgetType) => {
      switch (widget) {
        case "notifications":
          return (
            <ChatNotificationsWidget
              prefs={draft.notificationPrefs}
              onPrefsChange={(p) => setDraft((prev) => ({ ...prev, notificationPrefs: p }))}
              onConfirm={() => {
                recordSessionTurn("notifications", "notifications_widget", "Preferências salvas");
                setMessages((prev) => [
                  ...prev,
                  {
                    id: nextMessageId(),
                    role: "user",
                    content: "Preferências salvas",
                    timestamp: Date.now(),
                  },
                ]);
                void persistDraft({ force: true });
                void handleStepPersistence("notifications");
              }}
              busy={savingBusy}
            />
          );
        case "modules":
          return (
            <ChatModulesWidget
              prefs={draft.modulePrefs}
              onPrefsChange={(p) => setDraft((prev) => ({ ...prev, modulePrefs: p }))}
              onConfirm={() => {
                const summary = [
                  draft.modulePrefs.storeEnabled && "Loja",
                  draft.modulePrefs.siteEnabled && "Site",
                  draft.modulePrefs.sponsorsEnabled && "Patrocinadores",
                  draft.modulePrefs.eventsEnabled && "Eventos",
                ]
                  .filter(Boolean)
                  .join(", ");
                const userDisplay = summary
                  ? `Módulos ativados: ${summary}`
                  : "Nenhum módulo opcional ativado";
                recordSessionTurn("modules", "modules_widget", userDisplay);
                setMessages((prev) => [
                  ...prev,
                  {
                    id: nextMessageId(),
                    role: "user",
                    content: userDisplay,
                    timestamp: Date.now(),
                  },
                ]);
                void persistDraft({ force: true });
                void handleStepPersistence("modules");
              }}
              busy={savingBusy}
            />
          );
        case "plan_confirm":
          return (
            <ChatPlanConfirmWidget
              onConfirm={() => {
                recordSessionTurn("plan", "plan_confirm", "Criar plano");
                setMessages((prev) => [
                  ...prev,
                  {
                    id: nextMessageId(),
                    role: "user",
                    content: "Criar plano",
                    timestamp: Date.now(),
                  },
                ]);
                void persistDraft({ force: true });
                void handleCreateSinglePlan();
              }}
              onEdit={() => {
                const firstTurn = getActiveTurns("plan", chatContext)[0]?.id ?? "plan_name";
                setSubStepId(firstTurn);
                showTypingThen(() =>
                  appendBotMessage("plan", firstTurn, { ...chatContext, subStepId: firstTurn }),
                );
              }}
              busy={savingBusy}
            />
          );
        case "modalities":
          return (
            <ChatModalitiesWidget
              modalities={draft.modalitiesList}
              onChange={(list) => setDraft((prev) => ({ ...prev, modalitiesList: list }))}
              onConfirm={() => {
                const label = draft.modalitiesList.join(", ");
                recordSessionTurn("modalidades", "modalities_widget", label);
                setMessages((prev) => [
                  ...prev,
                  {
                    id: nextMessageId(),
                    role: "user",
                    content: label,
                    timestamp: Date.now(),
                  },
                ]);
                void persistDraft({ force: true });
                void handleStepPersistence("modalidades");
              }}
              busy={savingBusy}
            />
          );
        case "turma":
          return (
            <ChatTurmaWidget
              turma={draft.turmaForm}
              modalities={modalities}
              onChange={(t) => setDraft((prev) => ({ ...prev, turmaForm: t }))}
              onConfirm={() => {
                const name = draft.turmaForm.selectedModalities.join(" + ");
                const label = `Turma: ${name}`;
                recordSessionTurn("turma", "turma_widget", label);
                setMessages((prev) => [
                  ...prev,
                  { id: nextMessageId(), role: "user", content: label, timestamp: Date.now() },
                ]);
                void persistDraft({ force: true });
                void handleStepPersistence("turma");
              }}
              busy={savingBusy}
            />
          );
        case "logo_upload":
          return (
            <ChatUploadWidget
              label="Enviar logo da academia"
              accept="image/jpeg,image/png,image/webp,image/svg+xml"
              previewUrl={logoUrl ?? undefined}
              uploadProgress={uploadProgress}
              isUploading={isUploading}
              onFileSelect={(f) => void handleUpload(f)}
              onSkip={() => {
                recordSessionTurn("settings", "settings_logo", "Pular");
                void persistDraft({ force: true });
                void handleStepPersistence("settings");
              }}
              onConfirm={() => {
                recordSessionTurn(
                  "settings",
                  "settings_logo",
                  draft.settingsForm.logo ? "Continuar" : "Pular",
                );
                void persistDraft({ force: true });
                void handleStepPersistence("settings");
              }}
              busy={savingBusy}
            />
          );
        case "share":
          return (
            <ChatShareWidget
              inviteLink={inviteLink}
              shareAck={draft.shareAck}
              onShareAckChange={(v) => setDraft((prev) => ({ ...prev, shareAck: v }))}
              onConfirm={() => {
                recordSessionTurn("share", "share_widget", "Concluir configuração");
                void persistDraft({ force: true });
                void handleStepPersistence("share");
              }}
              onCopied={() =>
                toast({ title: "Link copiado!", description: "Cole no grupo dos alunos." })
              }
              busy={savingBusy}
            />
          );
        default:
          return null;
      }
    },
    [
      draft,
      savingBusy,
      handleStepPersistence,
      handleCreateSinglePlan,
      chatContext,
      showTypingThen,
      appendBotMessage,
      modalities,
      logoUrl,
      uploadProgress,
      isUploading,
      handleUpload,
      inviteLink,
      toast,
      recordSessionTurn,
      persistDraft,
    ],
  );

  useEffect(() => {
    if (!initialized || savingBusy || isTyping) return;
    const sid = STEP_META[stepIdx]?.id;
    if (!sid || !mergedDone.includes(sid)) return;
    advanceToStep(stepIdx + 1);
  }, [initialized, stepIdx, mergedDone, savingBusy, isTyping, advanceToStep]);

  if (!user || user.role !== "admin") {
    return (
      <div className="flex h-full items-center justify-center">
        <Loader2 className="h-8 w-8 animate-spin text-orange-400" />
      </div>
    );
  }

  if (!dashboard || !initialized) {
    return (
      <div className="flex h-full flex-col items-center justify-center gap-3">
        <Loader2 className="h-8 w-8 animate-spin text-orange-400" />
        <p className="text-sm text-muted-foreground">Carregando assistente...</p>
      </div>
    );
  }

  if (finishedLocally || dashboard.row?.status === "completed") {
    return (
      <div className="flex h-full flex-col items-center justify-center gap-4 p-6 text-center">
        <p className="text-2xl font-black text-foreground">Configuração concluída!</p>
        <p className="text-muted-foreground">Redirecionando para o painel...</p>
        <Loader2 className="h-6 w-6 animate-spin text-orange-400" />
      </div>
    );
  }

  const completedCount = new Set(mergedDone).size;
  const showTextInput =
    inputMode === "text" ||
    (inputMode === "quick_reply" && getTurn(currentStepId, subStepId)?.allowTextWithQuickReplies);

  return (
    <div className="flex h-full min-h-0 flex-col bg-background">
      <ChatProgressBar
        completedCount={completedCount}
        total={STEP_META.length}
        label="Configuração do Unidade"
      />
      <ChatMessageList
        messages={messages}
        isTyping={isTyping}
        renderWidget={renderWidget}
        quickReplies={
          inputMode === "quick_reply" ||
          getTurn(currentStepId, subStepId)?.allowTextWithQuickReplies
            ? quickReplies
            : []
        }
        onQuickReply={handleQuickReply}
        quickRepliesDisabled={savingBusy || isTyping}
      />
      {showTextInput && (
        <ChatInput
          value={inputValue}
          onChange={setInputValue}
          onSubmit={() => handleUserInput(inputValue)}
          disabled={savingBusy || isTyping}
          busy={savingBusy}
          placeholder={placeholder}
          focusTrigger={`${messages.length}-${isTyping}-${currentStepId}-${subStepId}`}
        />
      )}
    </div>
  );
}
