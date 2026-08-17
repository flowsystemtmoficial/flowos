import { useCallback, useEffect, useMemo, useRef, useState, type ReactNode } from "react";
import { useConvex, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useSearch } from "wouter";
import { Button } from "@/components/ui/button";
import { ChatInput } from "@/components/chat/ChatInput";
import { ChatMessageList } from "@/components/chat/ChatMessageList";
import { ChatQuickReplies } from "@/components/chat/ChatQuickReplies";
import { formatCurrency } from "@/lib/utils";
import {
  DUPLICATE_REGISTRATION_EMAIL_USER_MESSAGE,
  validateRegCouponCodeInput,
  validateRegEmail,
} from "@/lib/registrationChatValidation";
import { clearInstructorDraftPatch, validateInstEmail } from "@/lib/instructorChatValidation";
import { createDefaultPortalDraft } from "./defaultPortalDraft";
import { useDailyPassCheckout } from "./hooks/useDailyPassCheckout";
import { useMonthlyCheckout } from "./hooks/useMonthlyCheckout";
import { usePortalSponsorCheckout } from "./hooks/usePortalSponsorCheckout";
import { usePortalInstructorRegistration } from "./hooks/usePortalInstructorRegistration";
import { usePortalStoreFlow } from "./hooks/usePortalStoreFlow";
import { ACTION_TO_STEP, getPortalStepIndex, PORTAL_STEP_META } from "./portalConstants";
import { getFirstTurnId, getNextTurnId, getTurn, resolveBotMessage } from "./portalScript";
import type {
  ChatMessage,
  PortalChatContext,
  PortalContextData,
  PortalDraft,
  PortalStepId,
  PortalWidgetType,
  ValidationResult,
} from "./portalTypes";
import type { SessionTurn } from "@/components/chat/types";
import {
  buildResumeMessages,
  nextMessageId,
  useChatEngineHelpers,
  useChatInputState,
} from "./usePortalChatEngine";
import {
  clearPortalChatSession,
  loadPortalChatSession,
  savePortalChatSession,
} from "./usePortalChatSession";
import { ChatDailyPassWidget } from "./widgets/ChatDailyPassWidget";
import { ChatInstructorWidget } from "./widgets/ChatInstructorWidget";
import { ChatPixCheckoutWidget } from "./widgets/ChatPixCheckoutWidget";
import { ChatRegistrationWidget } from "./widgets/ChatRegistrationWidget";
import { ChatSponsorWidget } from "./widgets/ChatSponsorWidget";
import { ChatStoreWidget } from "./widgets/ChatStoreWidget";
import { ChatBandageOfferWidget } from "./widgets/ChatBandageOfferWidget";
import { ChatStudentSearchWidget } from "./widgets/ChatStudentSearchWidget";
import { ChatTutorialsWidget } from "./widgets/ChatTutorialsWidget";
import { PortalChatOptionsMessage } from "./PortalChatOptionsMessage";
import { getActiveRegistrationTurns } from "./registrationChatTurns";
import { getActiveInstructorTurns } from "./instructorChatTurns";
import { getPostRegTutorialId } from "./postRegistrationChatTurns";

const TYPING_DELAY_MS = 400;

function trimInstructorSessionTurns(
  turns: SessionTurn[],
  targetTurnId: string,
  ctx: PortalChatContext,
): SessionTurn[] {
  const activeTurns = getActiveInstructorTurns(ctx);
  const targetIdx = activeTurns.findIndex((turn) => turn.id === targetTurnId);
  if (targetIdx < 0) return turns;

  const keepTurnIds = new Set(activeTurns.slice(0, targetIdx).map((turn) => turn.id));
  return turns.filter((turn) => {
    if (turn.stepId !== "instructor_form") return true;
    return keepTurnIds.has(turn.turnId);
  });
}

function trimRegistrationSessionTurns(
  turns: SessionTurn[],
  targetTurnId: string,
  ctx: PortalChatContext,
): SessionTurn[] {
  const activeTurns = getActiveRegistrationTurns(ctx);
  const targetIdx = activeTurns.findIndex((turn) => turn.id === targetTurnId);
  if (targetIdx < 0) return turns;

  const keepTurnIds = new Set(activeTurns.slice(0, targetIdx).map((turn) => turn.id));
  return turns.filter((turn) => {
    if (turn.stepId !== "registration") return true;
    return keepTurnIds.has(turn.turnId);
  });
}

function applyDraftPatch(draft: PortalDraft, patch?: Partial<PortalDraft>): PortalDraft {
  if (!patch) return draft;
  return { ...draft, ...patch };
}

type PortalChatFlowProps = {
  portal: PortalContextData;
  subdomain: string;
  isCustom: boolean;
  sessionDomain: string;
  ctSiteHref: string;
  ctSiteExternal: boolean;
  primaryColor: string;
  scrollHeader?: ReactNode;
  onPaymentSuccess?: () => void;
  onClearSession?: () => void;
};

export function PortalChatFlow({
  portal,
  subdomain,
  isCustom,
  sessionDomain,
  ctSiteHref,
  ctSiteExternal,
  primaryColor,
  scrollHeader,
  onPaymentSuccess,
  onClearSession,
}: PortalChatFlowProps) {
  const searchString = useSearch();

  const [stepIdx, setStepIdx] = useState(0);
  const [subStepId, setSubStepId] = useState("welcome_intro");
  const [draft, setDraft] = useState<PortalDraft>(createDefaultPortalDraft);
  const [messages, setMessages] = useState<ChatMessage[]>([]);
  const [sessionTurns, setSessionTurns] = useState<SessionTurn[]>([]);
  const [inputValue, setInputValue] = useState("");
  const [isTyping, setIsTyping] = useState(false);
  const [busy, setBusy] = useState(false);
  const [initialized, setInitialized] = useState(false);

  const sessionTurnsRef = useRef<SessionTurn[]>([]);
  sessionTurnsRef.current = sessionTurns;

  const currentStepId = (PORTAL_STEP_META[stepIdx]?.id ?? "welcome") as PortalStepId;

  const ctData = useQuery(
    api.members.getCTDataByDomain,
    subdomain ? { subdomain, isCustom } : "skip",
  );

  const convex = useConvex();

  const facialAttendanceEnabled =
    !!ctData?.facialAttendanceEnabled && !!ctData?.facialPublicRegistrationEnabled;

  const couponsEnabled = ctData?.couponsEnabled !== false;

  const chatContext: PortalChatContext = useMemo(
    () => ({
      stepId: currentStepId,
      subStepId,
      draft,
      portal,
      subdomain,
      isCustom,
      ctSiteHref,
      ctSiteExternal,
      facialAttendanceEnabled,
      couponsEnabled,
    }),
    [
      currentStepId,
      subStepId,
      draft,
      portal,
      subdomain,
      isCustom,
      ctSiteHref,
      ctSiteExternal,
      facialAttendanceEnabled,
      couponsEnabled,
    ],
  );

  const { inputMode, quickReplies, placeholder } = useChatInputState(chatContext);
  const { getInitialSubStep } = useChatEngineHelpers();

  const dailyCheckoutHook = useDailyPassCheckout({
    portal,
    subdomain,
    isCustom,
    lookupMode: draft.dailyLookupMode,
    mode: draft.dailyMode,
    name: draft.dailyName,
    phone: draft.dailyPhone,
    categoryId: draft.dailyCategoryId,
    packDates: draft.packDates,
    searchName: draft.dailySearchName,
    submittedName: draft.dailySubmittedName,
    selectedMatchId: draft.dailySelectedMatchId,
  });

  const monthlyCheckoutHook = useMonthlyCheckout({
    portal,
    subdomain,
    isCustom,
    searchName: draft.monthlySearchName,
    submittedName: draft.monthlySubmittedName,
    selectedMatchId: draft.monthlySelectedMatchId,
  });

  const sponsorCheckoutHook = usePortalSponsorCheckout({ portal, draft });

  const instructorRegistrationHook = usePortalInstructorRegistration({
    draft,
    subdomain,
    isCustom,
  });

  const storeFlow = usePortalStoreFlow(portal);

  const hasPostRegFlow = Boolean(portal.onboardingBandage?.tutorialId);
  const flowFinished =
    draft.instructorComplete ||
    draft.postRegistrationComplete ||
    (draft.registrationComplete && !hasPostRegFlow);

  const persistSession = useCallback(() => {
    savePortalChatSession(sessionDomain, {
      stepIdx,
      subStepId,
      messages,
      sessionTurns: sessionTurnsRef.current,
      draft,
    });
  }, [sessionDomain, stepIdx, subStepId, messages, draft]);

  useEffect(() => {
    if (!initialized) return;
    persistSession();
  }, [initialized, stepIdx, subStepId, sessionTurns, draft, persistSession]);

  useEffect(() => {
    if (currentStepId !== "post_reg_bandage_tutorial") return;
    const tutorialId = portal.onboardingBandage?.tutorialId;
    if (!tutorialId) return;
    setDraft((prev) =>
      prev.selectedTutorialId === tutorialId ? prev : { ...prev, selectedTutorialId: tutorialId },
    );
  }, [currentStepId, portal.onboardingBandage?.tutorialId]);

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

  const showTypingThen = useCallback((fn: () => void) => {
    setIsTyping(true);
    setTimeout(() => {
      setIsTyping(false);
      fn();
    }, TYPING_DELAY_MS);
  }, []);

  const appendBotMessage = useCallback(
    (stepId: PortalStepId, turnId: string, ctx: PortalChatContext) => {
      const turn = getTurn(stepId, turnId);
      if (!turn || turn.skipIf?.(ctx)) return;
      setMessages((prev) => [
        ...prev,
        {
          id: nextMessageId(),
          role: "bot",
          content: resolveBotMessage(turn, ctx),
          timestamp: Date.now(),
          turnId,
          widget:
            turn.inputMode === "widget" ? (turn.widget as PortalWidgetType | undefined) : undefined,
        },
      ]);
    },
    [],
  );

  const advanceToStepById = useCallback(
    (targetStepId: PortalStepId, updatedDraft?: PortalDraft) => {
      const d = updatedDraft ?? draft;
      const idx = getPortalStepIndex(targetStepId);
      if (idx < 0) return;

      const ctx: PortalChatContext = {
        ...chatContext,
        stepId: targetStepId,
        subStepId: "",
        draft: d,
      };
      const firstTurn = getFirstTurnId(targetStepId, ctx);
      setStepIdx(idx);
      setSubStepId(firstTurn);
      showTypingThen(() =>
        appendBotMessage(targetStepId, firstTurn, { ...ctx, subStepId: firstTurn }),
      );
    },
    [draft, chatContext, showTypingThen, appendBotMessage],
  );

  const advanceTurn = useCallback(
    (nextSubStep: string, updatedDraft?: PortalDraft) => {
      const d = updatedDraft ?? draft;
      const ctx: PortalChatContext = { ...chatContext, draft: d, subStepId: nextSubStep };
      setDraft(d);
      setSubStepId(nextSubStep);
      showTypingThen(() => appendBotMessage(currentStepId, nextSubStep, ctx));
    },
    [draft, chatContext, currentStepId, showTypingThen, appendBotMessage],
  );

  const goToMainMenu = useCallback(
    (updatedDraft?: PortalDraft) => {
      advanceToStepById("main_menu", updatedDraft);
    },
    [advanceToStepById],
  );

  const jumpToRegistrationTurn = useCallback(
    (targetTurnId: string, updatedDraft?: PortalDraft) => {
      const d = updatedDraft ?? draft;
      const regStepIdx = getPortalStepIndex("registration");
      if (regStepIdx < 0) return;

      const ctx: PortalChatContext = {
        ...chatContext,
        stepId: "registration",
        subStepId: targetTurnId,
        draft: d,
      };

      const trimmedTurns = trimRegistrationSessionTurns(sessionTurnsRef.current, targetTurnId, ctx);

      setSessionTurns(trimmedTurns);
      setDraft(d);
      setStepIdx(regStepIdx);
      setSubStepId(targetTurnId);
      setMessages(buildResumeMessages(regStepIdx, targetTurnId, ctx, trimmedTurns));
    },
    [draft, chatContext],
  );

  const jumpToInstructorTurn = useCallback(
    (targetTurnId: string, updatedDraft?: PortalDraft) => {
      const d = updatedDraft ?? draft;
      const stepIndex = getPortalStepIndex("instructor_form");
      if (stepIndex < 0) return;

      const ctx: PortalChatContext = {
        ...chatContext,
        stepId: "instructor_form",
        subStepId: targetTurnId,
        draft: d,
      };

      const trimmedTurns = trimInstructorSessionTurns(sessionTurnsRef.current, targetTurnId, ctx);

      setSessionTurns(trimmedTurns);
      setDraft(d);
      setStepIdx(stepIndex);
      setSubStepId(targetTurnId);
      setMessages(buildResumeMessages(stepIndex, targetTurnId, ctx, trimmedTurns));
    },
    [draft, chatContext],
  );

  const handleDuplicateEmailError = useCallback(() => {
    const targetTurnId = "reg_email";
    const updatedDraft: PortalDraft = {
      ...draft,
      regEmail: "",
      regEmailRetry: true,
    };
    const regStepIdx = getPortalStepIndex("registration");
    if (regStepIdx < 0) return;

    const ctx: PortalChatContext = {
      ...chatContext,
      stepId: "registration",
      subStepId: targetTurnId,
      draft: updatedDraft,
    };

    const trimmedTurns = trimRegistrationSessionTurns(sessionTurnsRef.current, targetTurnId, ctx);
    const resumed = buildResumeMessages(regStepIdx, targetTurnId, ctx, trimmedTurns);
    const withError =
      resumed.length > 0
        ? [
            ...resumed.slice(0, -1),
            {
              id: nextMessageId(),
              role: "bot" as const,
              content: DUPLICATE_REGISTRATION_EMAIL_USER_MESSAGE,
              timestamp: Date.now(),
            },
            ...resumed.slice(-1),
          ]
        : [
            ...resumed,
            {
              id: nextMessageId(),
              role: "bot" as const,
              content: DUPLICATE_REGISTRATION_EMAIL_USER_MESSAGE,
              timestamp: Date.now(),
            },
          ];

    setSessionTurns(trimmedTurns);
    setDraft(updatedDraft);
    setStepIdx(regStepIdx);
    setSubStepId(targetTurnId);
    setMessages(withError);
  }, [draft, chatContext]);

  const handleRestart = useCallback(() => {
    const fresh = createDefaultPortalDraft();
    setDraft(fresh);
    dailyCheckoutHook.resetCheckout();
    monthlyCheckoutHook.resetCheckout();
    sponsorCheckoutHook.resetCheckout();
    storeFlow.resetStore();
    clearPortalChatSession(sessionDomain);
    onClearSession?.();
    setStepIdx(0);
    setSubStepId("welcome_intro");
    setSessionTurns([]);
    setMessages([]);
    showTypingThen(() => {
      appendBotMessage("welcome", "welcome_intro", {
        ...chatContext,
        stepId: "welcome",
        subStepId: "welcome_intro",
        draft: fresh,
      });
    });
  }, [
    sessionDomain,
    dailyCheckoutHook,
    monthlyCheckoutHook,
    sponsorCheckoutHook,
    storeFlow,
    onClearSession,
    showTypingThen,
    appendBotMessage,
    chatContext,
  ]);

  useEffect(() => {
    if (initialized) return;

    const params = new URLSearchParams(searchString);
    const action = params.get("action");
    const deepLinkStep = action ? ACTION_TO_STEP[action] : null;

    const saved = loadPortalChatSession(sessionDomain);
    const initialDraft = saved?.draft ?? createDefaultPortalDraft();

    if (portal.categories.length === 1 && !initialDraft.dailyCategoryId) {
      initialDraft.dailyCategoryId = portal.categories[0]._id;
    }

    setDraft(initialDraft);
    if (saved?.sessionTurns) setSessionTurns(saved.sessionTurns);

    let startIdx = 0;
    let startStepId: PortalStepId = "welcome";
    let startSub = "welcome_intro";

    if (deepLinkStep) {
      startStepId = deepLinkStep;
      startIdx = getPortalStepIndex(deepLinkStep);
      const ctx: PortalChatContext = {
        stepId: startStepId,
        subStepId: "",
        draft: { ...initialDraft, activeFlow: startStepId },
        portal,
        subdomain,
        isCustom,
        ctSiteHref,
        ctSiteExternal,
      };
      startSub = getInitialSubStep(startStepId, ctx);
    } else if (saved && saved.messages.length > 0) {
      startIdx = saved.stepIdx;
      startSub = saved.subStepId;
      startStepId = (PORTAL_STEP_META[startIdx]?.id ?? "welcome") as PortalStepId;
      setMessages(saved.messages);
      setStepIdx(startIdx);
      setSubStepId(startSub);
      setInitialized(true);
      return;
    }

    setStepIdx(startIdx);
    setSubStepId(startSub);

    const ctx: PortalChatContext = {
      stepId: startStepId,
      subStepId: startSub,
      draft: initialDraft,
      portal,
      subdomain,
      isCustom,
      ctSiteHref,
      ctSiteExternal,
    };

    if (deepLinkStep || !saved) {
      setMessages(buildResumeMessages(startIdx, startSub, ctx, saved?.sessionTurns ?? []));
    }

    setInitialized(true);
  }, [
    initialized,
    searchString,
    sessionDomain,
    portal,
    subdomain,
    isCustom,
    ctSiteHref,
    ctSiteExternal,
    getInitialSubStep,
  ]);

  const handleCouponCodeInput = useCallback(
    async (raw: string) => {
      const result = validateRegCouponCodeInput(raw.trim(), chatContext);
      if (!result.ok) {
        setMessages((prev) => [
          ...prev,
          {
            id: nextMessageId(),
            role: "bot",
            content: result.error,
            timestamp: Date.now(),
          },
        ]);
        return;
      }

      const code = result.userDisplay;
      const planId = draft.regPlanId as Id<"plans">;
      const categoryId = draft.regCategoryIds[0] as Id<"categories">;

      setBusy(true);
      try {
        const couponResult = await convex.query(api.discountCoupons.validateCouponForDomain, {
          subdomain,
          isCustom,
          code,
          planId,
          categoryId,
        });

        if (!couponResult.valid) {
          setMessages((prev) => [
            ...prev,
            {
              id: nextMessageId(),
              role: "bot",
              content: couponResult.reason,
              timestamp: Date.now(),
            },
          ]);
          return;
        }

        const updatedDraft = applyDraftPatch(draft, { regCouponCode: code });
        setInputValue("");
        recordSessionTurn("registration", "reg_coupon_code", code);
        setMessages((prev) => [
          ...prev,
          { id: nextMessageId(), role: "user", content: code, timestamp: Date.now() },
          {
            id: nextMessageId(),
            role: "bot",
            content: `Cupom aplicado! Valor final: ${formatCurrency(couponResult.finalAmount)}`,
            timestamp: Date.now(),
          },
        ]);
        setDraft(updatedDraft);

        const nextTurn = getNextTurnId("registration", "reg_coupon_code", {
          ...chatContext,
          draft: updatedDraft,
        });
        if (nextTurn) {
          advanceTurn(nextTurn, updatedDraft);
        }
      } finally {
        setBusy(false);
      }
    },
    [chatContext, draft, subdomain, isCustom, convex, recordSessionTurn, advanceTurn],
  );

  const handleRegistrationEmailInput = useCallback(
    async (raw: string) => {
      const result = validateRegEmail(raw.trim());
      if (!result.ok) {
        setMessages((prev) => [
          ...prev,
          {
            id: nextMessageId(),
            role: "bot",
            content: result.error,
            timestamp: Date.now(),
          },
        ]);
        return;
      }

      const email = result.userDisplay;
      if (!ctData?._id) {
        setMessages((prev) => [
          ...prev,
          {
            id: nextMessageId(),
            role: "bot",
            content: "Não foi possível validar o e-mail agora. Tente novamente.",
            timestamp: Date.now(),
          },
        ]);
        return;
      }

      setBusy(true);
      try {
        const check = await convex.query(api.members.checkEmailAvailability, {
          email,
          ctId: ctData._id as Id<"unidades">,
        });

        if (!check.available) {
          setMessages((prev) => [
            ...prev,
            {
              id: nextMessageId(),
              role: "bot",
              content: check.message ?? DUPLICATE_REGISTRATION_EMAIL_USER_MESSAGE,
              timestamp: Date.now(),
            },
          ]);
          return;
        }

        const retryAfterDuplicate = draft.regEmailRetry;
        const finalDraft = applyDraftPatch(draft, {
          regEmail: email,
          ...(retryAfterDuplicate ? { regEmailRetry: false } : {}),
        });

        setInputValue("");
        recordSessionTurn("registration", "reg_email", email);
        setMessages((prev) => [
          ...prev,
          { id: nextMessageId(), role: "user", content: email, timestamp: Date.now() },
        ]);
        setDraft(finalDraft);

        if (retryAfterDuplicate) {
          jumpToRegistrationTurn("reg_security_widget", finalDraft);
          return;
        }

        const nextTurn = getNextTurnId("registration", "reg_email", {
          ...chatContext,
          draft: finalDraft,
        });
        if (nextTurn) {
          advanceTurn(nextTurn, finalDraft);
        }
      } finally {
        setBusy(false);
      }
    },
    [
      chatContext,
      draft,
      ctData?._id,
      convex,
      recordSessionTurn,
      advanceTurn,
      jumpToRegistrationTurn,
    ],
  );

  const handleInstructorEmailInput = useCallback(
    async (raw: string) => {
      const result = validateInstEmail(raw.trim());
      if (!result.ok) {
        setMessages((prev) => [
          ...prev,
          {
            id: nextMessageId(),
            role: "bot",
            content: result.error,
            timestamp: Date.now(),
          },
        ]);
        return;
      }

      const email = result.userDisplay;
      if (!ctData?._id) {
        setMessages((prev) => [
          ...prev,
          {
            id: nextMessageId(),
            role: "bot",
            content: "Não foi possível validar o e-mail agora. Tente novamente.",
            timestamp: Date.now(),
          },
        ]);
        return;
      }

      setBusy(true);
      try {
        const check = await convex.query(api.members.checkEmailAvailability, {
          email,
          ctId: ctData._id as Id<"unidades">,
        });

        if (!check.available) {
          setMessages((prev) => [
            ...prev,
            {
              id: nextMessageId(),
              role: "bot",
              content: check.message ?? DUPLICATE_REGISTRATION_EMAIL_USER_MESSAGE,
              timestamp: Date.now(),
            },
          ]);
          return;
        }

        const finalDraft = applyDraftPatch(draft, { instructorEmail: email });

        setInputValue("");
        recordSessionTurn("instructor_form", "inst_email", email);
        setMessages((prev) => [
          ...prev,
          { id: nextMessageId(), role: "user", content: email, timestamp: Date.now() },
        ]);
        setDraft(finalDraft);

        const nextTurn = getNextTurnId("instructor_form", "inst_email", {
          ...chatContext,
          draft: finalDraft,
        });
        if (nextTurn) {
          advanceTurn(nextTurn, finalDraft);
        }
      } finally {
        setBusy(false);
      }
    },
    [chatContext, draft, ctData?._id, convex, recordSessionTurn, advanceTurn],
  );

  const handleUserInput = useCallback(
    (raw: string) => {
      if (currentStepId === "registration" && subStepId === "reg_coupon_code") {
        void handleCouponCodeInput(raw);
        return;
      }

      if (currentStepId === "registration" && subStepId === "reg_email") {
        void handleRegistrationEmailInput(raw);
        return;
      }

      if (currentStepId === "instructor_form" && subStepId === "inst_email") {
        void handleInstructorEmailInput(raw);
        return;
      }

      const turn = getTurn(currentStepId, subStepId);
      if (!turn?.validate) return;

      const result = turn.validate(raw.trim(), chatContext);
      if (!result.ok) {
        setMessages((prev) => [
          ...prev,
          {
            id: nextMessageId(),
            role: "bot",
            content: result.error,
            timestamp: Date.now(),
          },
        ]);
        return;
      }

      const updatedDraft = applyDraftPatch(draft, result.patch);
      setInputValue("");
      recordSessionTurn(currentStepId, subStepId, result.userDisplay);
      setMessages((prev) => [
        ...prev,
        { id: nextMessageId(), role: "user", content: result.userDisplay, timestamp: Date.now() },
      ]);
      setDraft(updatedDraft);

      const okResult = result as Extract<ValidationResult, { ok: true }>;

      if (raw.trim() === "restart" || okResult.userDisplay === "Começar de novo") {
        handleRestart();
        return;
      }

      if (okResult.nextStepId) {
        advanceToStepById(okResult.nextStepId as PortalStepId, updatedDraft);
        return;
      }

      if (okResult.registrationJump && okResult.nextSubStep) {
        if (currentStepId === "registration") {
          jumpToRegistrationTurn(okResult.nextSubStep, updatedDraft);
        } else if (currentStepId === "instructor_form") {
          jumpToInstructorTurn(okResult.nextSubStep, updatedDraft);
        }
        return;
      }

      if (okResult.nextSubStep) {
        advanceTurn(okResult.nextSubStep, updatedDraft);
        return;
      }

      const nextTurn = getNextTurnId(currentStepId, subStepId, {
        ...chatContext,
        draft: updatedDraft,
      });
      if (nextTurn) {
        advanceTurn(nextTurn, updatedDraft);
      } else if (turn.isLastInStep) {
        goToMainMenu(updatedDraft);
      }
    },
    [
      currentStepId,
      subStepId,
      chatContext,
      draft,
      recordSessionTurn,
      handleRestart,
      advanceToStepById,
      advanceTurn,
      goToMainMenu,
      jumpToRegistrationTurn,
      handleCouponCodeInput,
      handleRegistrationEmailInput,
      handleInstructorEmailInput,
      jumpToInstructorTurn,
    ],
  );

  const handleQuickReply = useCallback(
    (value: string, label: string) => {
      handleUserInput(value || label);
    },
    [handleUserInput],
  );

  const handleDailyFormConfirm = useCallback(async () => {
    setBusy(true);
    try {
      const result =
        draft.dailyMode === "pack"
          ? await dailyCheckoutHook.handlePackCheckout()
          : await dailyCheckoutHook.handleSingleCheckout();
      if (result) {
        recordSessionTurn(currentStepId, subStepId, `Pagamento: ${draft.dailyName.trim()}`);
        setMessages((prev) => [
          ...prev,
          {
            id: nextMessageId(),
            role: "user",
            content: `Pagamento: ${draft.dailyName.trim()}`,
            timestamp: Date.now(),
          },
        ]);
        advanceToStepById("daily_checkout");
      }
    } finally {
      setBusy(false);
    }
  }, [draft, dailyCheckoutHook, recordSessionTurn, currentStepId, subStepId, advanceToStepById]);

  const handleDailySearchConfirm = useCallback(async () => {
    setBusy(true);
    try {
      const result = await dailyCheckoutHook.handleSingleCheckout();
      if (result) {
        recordSessionTurn(currentStepId, subStepId, draft.dailySubmittedName);
        setMessages((prev) => [
          ...prev,
          {
            id: nextMessageId(),
            role: "user",
            content: draft.dailySubmittedName,
            timestamp: Date.now(),
          },
        ]);
        advanceToStepById("daily_checkout");
      }
    } finally {
      setBusy(false);
    }
  }, [dailyCheckoutHook, draft, recordSessionTurn, currentStepId, subStepId, advanceToStepById]);

  const handleMonthlyCheckout = useCallback(
    async (match: Parameters<typeof monthlyCheckoutHook.handleCheckout>[0]) => {
      setBusy(true);
      try {
        const result = await monthlyCheckoutHook.handleCheckout(match);
        if (result) {
          recordSessionTurn(currentStepId, subStepId, match.displayName);
          setMessages((prev) => [
            ...prev,
            {
              id: nextMessageId(),
              role: "user",
              content: match.displayName,
              timestamp: Date.now(),
            },
          ]);
          advanceToStepById("monthly_checkout");
        }
      } finally {
        setBusy(false);
      }
    },
    [monthlyCheckoutHook, recordSessionTurn, currentStepId, subStepId, advanceToStepById],
  );

  const handleSponsorLogoConfirm = useCallback(async () => {
    setBusy(true);
    try {
      const success = await sponsorCheckoutHook.submitRegistration();
      if (success) {
        recordSessionTurn("sponsor_form", "sponsor_logo_widget", "Logo enviada");
        setMessages((prev) => [
          ...prev,
          {
            id: nextMessageId(),
            role: "user",
            content: "Logo enviada",
            timestamp: Date.now(),
          },
        ]);
        advanceToStepById("sponsor_checkout");
      }
    } finally {
      setBusy(false);
    }
  }, [sponsorCheckoutHook, recordSessionTurn, advanceToStepById]);

  const handleInstructorPhotoConfirm = useCallback(async () => {
    setBusy(true);
    try {
      const success = await instructorRegistrationHook.submitRegistration();
      if (success) {
        const updated = { ...draft, instructorComplete: true };
        recordSessionTurn("instructor_form", "inst_photo_widget", "Cadastro enviado");
        setMessages((prev) => [
          ...prev,
          {
            id: nextMessageId(),
            role: "user",
            content: "Cadastro enviado",
            timestamp: Date.now(),
          },
          {
            id: nextMessageId(),
            role: "bot",
            content:
              "Cadastro enviado! A academia analisará seu perfil. Após aprovação, acesse o login para criar sua senha.\n\nToque em Voltar ao menu abaixo para continuar.",
            timestamp: Date.now(),
          },
        ]);
        setDraft(updated);
      }
    } finally {
      setBusy(false);
    }
  }, [draft, instructorRegistrationHook, recordSessionTurn]);

  const handleRegistrationComplete = useCallback(
    (result?: { studentId: string; paymentId: string; ctId: string }) => {
      const updated = {
        ...draft,
        registrationComplete: true,
        regStudentId: result?.studentId ?? draft.regStudentId,
        regPaymentId: result?.paymentId ?? draft.regPaymentId,
      };
      setDraft(updated);
      const completedTurnId =
        updated.regPaymentMethod === "pix" && !updated.regIsPartnership
          ? "reg_pix_proof_widget"
          : updated.regPaymentMethod === "cash" && !updated.regIsPartnership
            ? "reg_cash_finalize_widget"
            : "reg_payment_widget";
      recordSessionTurn("registration", completedTurnId, "Matrícula concluída");

      if (portal.onboardingBandage?.tutorialId) {
        advanceToStepById("post_reg_bandage_question", updated);
        return;
      }

      const firstName = updated.regName.trim().split(/\s+/)[0] ?? "";
      const welcomeMessage = firstName
        ? `Parabéns, ${firstName}! 🎉 Sua matrícula foi registrada com sucesso. Seja muito bem-vindo(a) ao modalidades ativas!`
        : "Parabéns! 🎉 Sua matrícula foi registrada com sucesso. Seja muito bem-vindo(a) ao modalidades ativas!";
      setMessages((prev) => [
        ...prev,
        {
          id: nextMessageId(),
          role: "bot",
          content: welcomeMessage,
          timestamp: Date.now(),
        },
      ]);
    },
    [draft, recordSessionTurn, portal.onboardingBandage?.tutorialId, advanceToStepById],
  );

  const handleAdvanceToBandageTutorial = useCallback(() => {
    const tutorialId = getPostRegTutorialId(chatContext);
    const updatedDraft = {
      ...draft,
      selectedTutorialId: tutorialId ?? draft.selectedTutorialId,
    };
    setDraft(updatedDraft);
    if (currentStepId === "post_reg_bandage_offer") {
      recordSessionTurn("post_reg_bandage_offer", "post_reg_bandage_offer", "Oferta concluída");
    }
    advanceToStepById("post_reg_bandage_tutorial", updatedDraft);
  }, [chatContext, draft, currentStepId, recordSessionTurn, advanceToStepById]);

  const handlePostRegistrationComplete = useCallback(() => {
    const updated = { ...draft, postRegistrationComplete: true };
    setDraft(updated);
    recordSessionTurn(
      "post_reg_bandage_tutorial",
      "post_reg_bandage_tutorial",
      "Tutorial assistido",
    );
    setMessages((prev) => [
      ...prev,
      {
        id: nextMessageId(),
        role: "user",
        content: "Concluir",
        timestamp: Date.now(),
      },
    ]);
  }, [draft, recordSessionTurn]);

  const handleRegistrationStepComplete = useCallback(
    (userDisplay: string, patch?: Partial<PortalDraft>) => {
      const updatedDraft = applyDraftPatch(draft, patch);
      setDraft(updatedDraft);
      recordSessionTurn("registration", subStepId, userDisplay);
      setMessages((prev) => [
        ...prev,
        {
          id: nextMessageId(),
          role: "user",
          content: userDisplay,
          timestamp: Date.now(),
        },
      ]);

      const nextTurn = getNextTurnId("registration", subStepId, {
        ...chatContext,
        draft: updatedDraft,
      });
      if (nextTurn) {
        advanceTurn(nextTurn, updatedDraft);
      }
    },
    [draft, subStepId, chatContext, recordSessionTurn, advanceTurn],
  );

  const lastBotMessageId = useMemo(() => {
    for (let i = messages.length - 1; i >= 0; i--) {
      if (messages[i].role === "bot") return messages[i].id;
    }
    return null;
  }, [messages]);

  const isActiveWidgetMessage = useCallback(
    (messageId: string, messageTurnId?: string) =>
      messageId === lastBotMessageId && messageTurnId === subStepId,
    [lastBotMessageId, subStepId],
  );

  const renderWidget = useCallback(
    (widgetType: PortalWidgetType, messageId: string, messageTurnId?: string) => {
      if (!isActiveWidgetMessage(messageId, messageTurnId)) return null;

      switch (widgetType) {
        case "student_search":
          if (currentStepId === "daily_search" || draft.dailyLookupMode === "existing") {
            return (
              <ChatStudentSearchWidget
                mode="daily"
                primaryColor={primaryColor}
                portal={portal}
                searchName={draft.dailySearchName}
                submittedName={draft.dailySubmittedName}
                onSearchNameChange={(v) => setDraft((p) => ({ ...p, dailySearchName: v }))}
                onSearch={() => {
                  if (dailyCheckoutHook.handleSearch(draft.dailySearchName)) {
                    setDraft((p) => ({
                      ...p,
                      dailySubmittedName: p.dailySearchName.trim(),
                      dailySelectedMatchId: null,
                    }));
                  }
                }}
                onClearSearch={() =>
                  setDraft((p) => ({
                    ...p,
                    dailySearchName: "",
                    dailySubmittedName: "",
                    dailySelectedMatchId: null,
                  }))
                }
                lookupLoading={dailyCheckoutHook.lookupResult === undefined}
                lookupError={
                  dailyCheckoutHook.lookupResult
                    ? ((dailyCheckoutHook.lookupResult as { error?: string }).error ?? null)
                    : null
                }
                matches={dailyCheckoutHook.matches.map((m) => ({
                  studentId: m.studentId,
                  displayName: m.displayName,
                  categoryLabel: m.categoryLabel,
                  studentStatus: "active",
                  paymentState: "daily_plan",
                  referenceMonth: "",
                  amount: 0,
                }))}
                selectedMatch={
                  dailyCheckoutHook.selectedMatch
                    ? {
                        studentId: dailyCheckoutHook.selectedMatch.studentId,
                        displayName: dailyCheckoutHook.selectedMatch.displayName,
                        categoryLabel: dailyCheckoutHook.selectedMatch.categoryLabel,
                        studentStatus: "active",
                        paymentState: "daily_plan",
                        referenceMonth: "",
                        amount: dailyCheckoutHook.dailyPlan?.amount ?? 0,
                      }
                    : null
                }
                onSelectMatch={(m) =>
                  setDraft((p) => ({
                    ...p,
                    dailySelectedMatchId: m?.studentId ?? null,
                    dailyName: m?.displayName ?? "",
                  }))
                }
                onConfirm={handleDailySearchConfirm}
                busy={busy}
              />
            );
          }
          return (
            <ChatStudentSearchWidget
              mode="monthly"
              primaryColor={primaryColor}
              portal={portal}
              searchName={draft.monthlySearchName}
              submittedName={draft.monthlySubmittedName}
              onSearchNameChange={(v) => setDraft((p) => ({ ...p, monthlySearchName: v }))}
              onSearch={() => {
                if (monthlyCheckoutHook.handleSearch(draft.monthlySearchName)) {
                  setDraft((p) => ({
                    ...p,
                    monthlySubmittedName: p.monthlySearchName.trim(),
                    monthlySelectedMatchId: null,
                  }));
                }
              }}
              onClearSearch={() =>
                setDraft((p) => ({
                  ...p,
                  monthlySearchName: "",
                  monthlySubmittedName: "",
                  monthlySelectedMatchId: null,
                }))
              }
              lookupLoading={monthlyCheckoutHook.lookupResult === undefined}
              lookupError={
                monthlyCheckoutHook.lookupResult
                  ? ((monthlyCheckoutHook.lookupResult as { error?: string }).error ?? null)
                  : null
              }
              matches={monthlyCheckoutHook.matches}
              selectedMatch={monthlyCheckoutHook.selectedMatch}
              onSelectMatch={(m) =>
                setDraft((p) => ({ ...p, monthlySelectedMatchId: m?.studentId ?? null }))
              }
              onStartCheckout={handleMonthlyCheckout}
              isCheckoutLoading={monthlyCheckoutHook.isLoading}
              busy={busy}
            />
          );

        case "daily_pass":
          return (
            <ChatDailyPassWidget
              primaryColor={primaryColor}
              mode={draft.dailyMode}
              name={draft.dailyName}
              phone={draft.dailyPhone}
              categoryId={draft.dailyCategoryId}
              packDates={draft.packDates}
              categories={dailyCheckoutHook.categories}
              dailyAmount={dailyCheckoutHook.dailyPlan?.amount ?? 0}
              packTotalAmount={dailyCheckoutHook.packTotalAmount}
              packSessionMinDate={dailyCheckoutHook.packSessionMinDate}
              onNameChange={(v) => setDraft((p) => ({ ...p, dailyName: v }))}
              onPhoneChange={(v) => setDraft((p) => ({ ...p, dailyPhone: v }))}
              onCategoryChange={(v) => setDraft((p) => ({ ...p, dailyCategoryId: v }))}
              onPackDatesChange={(dates) => setDraft((p) => ({ ...p, packDates: dates }))}
              onConfirm={handleDailyFormConfirm}
              busy={busy}
            />
          );

        case "pix_checkout": {
          const checkout =
            currentStepId === "monthly_checkout"
              ? monthlyCheckoutHook.checkout
              : currentStepId === "sponsor_checkout"
                ? sponsorCheckoutHook.checkout
                : dailyCheckoutHook.checkout;
          return (
            <ChatPixCheckoutWidget
              checkout={checkout}
              primaryColor={primaryColor}
              onBack={() => {
                if (currentStepId === "monthly_checkout") {
                  monthlyCheckoutHook.resetCheckout();
                  advanceToStepById("monthly_search");
                } else if (currentStepId === "sponsor_checkout") {
                  sponsorCheckoutHook.resetCheckout();
                  goToMainMenu();
                } else {
                  dailyCheckoutHook.resetCheckout();
                  advanceToStepById(
                    draft.dailyLookupMode === "existing" ? "daily_search" : "daily_form",
                  );
                }
              }}
              onDone={() => {
                onPaymentSuccess?.();
                handleRestart();
              }}
            />
          );
        }

        case "registration": {
          if (!messageTurnId?.endsWith("_widget")) return null;
          return (
            <ChatRegistrationWidget
              subStepId={messageTurnId}
              draft={draft}
              primaryColor={primaryColor}
              onStepComplete={handleRegistrationStepComplete}
              onRegistrationComplete={handleRegistrationComplete}
              onDuplicateEmailError={handleDuplicateEmailError}
            />
          );
        }

        case "store":
          return (
            <ChatStoreWidget
              primaryColor={primaryColor}
              portal={portal}
              storeFlow={storeFlow}
              onBackToMenu={() => goToMainMenu()}
            />
          );

        case "bandage_offer":
          if (currentStepId !== "post_reg_bandage_offer") return null;
          return (
            <ChatBandageOfferWidget
              portal={portal}
              draft={draft}
              subdomain={subdomain}
              isCustom={isCustom}
              primaryColor={primaryColor}
              onSkip={handleAdvanceToBandageTutorial}
              onComplete={handleAdvanceToBandageTutorial}
            />
          );

        case "instructor":
          if (messageTurnId !== "inst_photo_widget") return null;
          return (
            <ChatInstructorWidget
              primaryColor={primaryColor}
              subdomain={subdomain}
              isCustom={isCustom}
              imageStorageId={draft.instructorImageStorageId}
              onPhotoChange={(storageId) =>
                setDraft((p) => ({ ...p, instructorImageStorageId: storageId }))
              }
              onConfirm={handleInstructorPhotoConfirm}
              busy={busy || instructorRegistrationHook.isLoading}
            />
          );

        case "sponsor":
          if (messageTurnId !== "sponsor_logo_widget") return null;
          return (
            <ChatSponsorWidget
              primaryColor={primaryColor}
              subdomain={subdomain}
              isCustom={isCustom}
              logoStorageId={draft.sponsorLogoStorageId}
              onLogoChange={(storageId) =>
                setDraft((p) => ({ ...p, sponsorLogoStorageId: storageId }))
              }
              onConfirm={handleSponsorLogoConfirm}
              busy={busy || sponsorCheckoutHook.isLoading}
            />
          );

        case "tutorials":
          if (currentStepId === "post_reg_bandage_tutorial") {
            return (
              <div className="space-y-3">
                <ChatTutorialsWidget
                  primaryColor={primaryColor}
                  subdomain={subdomain}
                  isCustom={isCustom}
                  selectedId={draft.selectedTutorialId}
                  onSelect={(id) => setDraft((p) => ({ ...p, selectedTutorialId: id }))}
                />
                <Button
                  type="button"
                  className="w-full rounded-xl"
                  style={{ backgroundColor: primaryColor }}
                  onClick={handlePostRegistrationComplete}
                >
                  Concluir
                </Button>
              </div>
            );
          }
          return (
            <ChatTutorialsWidget
              primaryColor={primaryColor}
              subdomain={subdomain}
              isCustom={isCustom}
              selectedId={draft.selectedTutorialId}
              onSelect={(id) => setDraft((p) => ({ ...p, selectedTutorialId: id }))}
              onBackToMenu={() => goToMainMenu()}
            />
          );

        default:
          return null;
      }
    },
    [
      currentStepId,
      draft,
      primaryColor,
      portal,
      dailyCheckoutHook,
      monthlyCheckoutHook,
      sponsorCheckoutHook,
      handleDailyFormConfirm,
      handleDailySearchConfirm,
      handleMonthlyCheckout,
      handleSponsorLogoConfirm,
      handleInstructorPhotoConfirm,
      instructorRegistrationHook,
      handleRegistrationComplete,
      handleRegistrationStepComplete,
      handleAdvanceToBandageTutorial,
      handlePostRegistrationComplete,
      isActiveWidgetMessage,
      storeFlow,
      subdomain,
      isCustom,
      busy,
      advanceToStepById,
      goToMainMenu,
      onPaymentSuccess,
      handleRestart,
    ],
  );

  const showTextInput =
    !flowFinished &&
    (inputMode === "text" ||
      (inputMode === "quick_reply" &&
        getTurn(currentStepId, subStepId)?.allowTextWithQuickReplies));

  const activeQuickReplies =
    inputMode === "quick_reply" || getTurn(currentStepId, subStepId)?.allowTextWithQuickReplies
      ? quickReplies
      : [];

  const showOptionsModal =
    !flowFinished &&
    inputMode === "quick_reply" &&
    activeQuickReplies.length > 0 &&
    !isTyping &&
    !busy;

  const registrationBackChip =
    currentStepId === "registration" && !draft.registrationComplete && !isTyping && !busy ? (
      <ChatQuickReplies
        options={[{ label: "Voltar ao menu", value: "back_menu" }]}
        onSelect={() => goToMainMenu()}
        disabled={busy || isTyping}
        primaryColor={primaryColor}
      />
    ) : null;

  if (!initialized) {
    return (
      <div className="flex flex-1 items-center justify-center p-6">
        <p className="text-sm text-muted-foreground">Carregando assistente...</p>
      </div>
    );
  }

  return (
    <div className="flex min-h-0 flex-1 flex-col">
      <ChatMessageList
        messages={messages}
        isTyping={isTyping}
        renderWidget={renderWidget}
        quickReplies={[]}
        onQuickReply={handleQuickReply}
        quickRepliesDisabled={busy || isTyping}
        primaryColor={primaryColor}
        layout="scroll"
        hideScrollbar
        scrollHeader={scrollHeader}
        optionsMessage={
          showOptionsModal
            ? {
                options: activeQuickReplies,
                onSelect: handleQuickReply,
                disabled: busy || isTyping,
                primaryColor,
              }
            : undefined
        }
        renderOptionsMessage={(props) => <PortalChatOptionsMessage {...props} />}
        messageFooter={registrationBackChip}
      />
      {showTextInput && (
        <ChatInput
          value={inputValue}
          onChange={setInputValue}
          onSubmit={() => handleUserInput(inputValue)}
          disabled={busy || isTyping}
          busy={busy}
          placeholder={placeholder}
          primaryColor={primaryColor}
          focusTrigger={`${messages.length}-${isTyping}-${currentStepId}-${subStepId}`}
        />
      )}
      {flowFinished && (
        <div className="border-t border-white/10 bg-background p-4">
          <Button
            type="button"
            variant="outline"
            className="h-auto min-h-[44px] w-full rounded-xl border-white/10 text-sm font-semibold hover:border-white/20 hover:bg-white/[0.06]"
            style={{
              borderColor: `${primaryColor}40`,
              backgroundColor: `${primaryColor}0D`,
            }}
            onClick={() => {
              if (draft.instructorComplete) {
                goToMainMenu(applyDraftPatch(draft, clearInstructorDraftPatch()));
                return;
              }
              handleRestart();
            }}
          >
            {draft.instructorComplete ? "Voltar ao menu" : "Voltar ao início"}
          </Button>
        </div>
      )}
    </div>
  );
}
