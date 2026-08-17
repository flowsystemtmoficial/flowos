import { useCallback, useMemo } from "react";
import type { ScriptHelpers } from "./scriptHelpers";
import type {
  ChatMessage,
  ChatQuickReply,
  InputMode,
  ScriptTurn,
  SessionTurn,
  StepMetaItem,
} from "./types";

let messageCounter = 0;
export function nextMessageId(): string {
  messageCounter += 1;
  return `msg-${Date.now()}-${messageCounter}`;
}

function findSessionReply(
  sessionTurns: SessionTurn[],
  stepId: string,
  turnId: string,
): string | null {
  return sessionTurns.find((s) => s.stepId === stepId && s.turnId === turnId)?.userDisplay ?? null;
}

export function createBuildResumeMessages<TContext extends { stepId: string; subStepId: string }>(
  stepMeta: StepMetaItem[],
  helpers: ScriptHelpers<TContext>,
  reconstructUserReply: (turnId: string, ctx: TContext, stepCompleted?: boolean) => string | null,
) {
  const { getActiveTurns, getCompletedSummary, isStepSkippable, resolveBotMessage } = helpers;

  function appendTurnPair(
    messages: ChatMessage[],
    turn: ScriptTurn<TContext>,
    stepId: string,
    ctx: TContext,
    sessionTurns: SessionTurn[],
    stepCompleted: boolean,
    includeUser: boolean,
  ) {
    messages.push({
      id: nextMessageId(),
      role: "bot",
      content: resolveBotMessage(turn, ctx),
      timestamp: Date.now(),
      turnId: turn.id,
      widget: turn.inputMode === "widget" ? turn.widget : undefined,
    });

    if (!includeUser) return;

    const userDisplay =
      findSessionReply(sessionTurns, stepId, turn.id) ??
      reconstructUserReply(turn.id, ctx, stepCompleted);

    if (userDisplay) {
      messages.push({
        id: nextMessageId(),
        role: "user",
        content: userDisplay,
        timestamp: Date.now(),
      });
    }
  }

  function appendStepConversation(
    messages: ChatMessage[],
    stepId: string,
    ctx: TContext,
    sessionTurns: SessionTurn[],
    options: { stepCompleted: boolean; upToTurnId?: string },
  ) {
    const stepCtx = { ...ctx, stepId } as TContext;

    if (isStepSkippable(stepId, stepCtx)) {
      messages.push({
        id: nextMessageId(),
        role: "bot",
        content: getCompletedSummary(stepId, stepCtx),
        timestamp: Date.now(),
        isSummary: true,
      });
      return;
    }

    const turns = getActiveTurns(stepId, stepCtx);
    const endIdx =
      options.upToTurnId !== undefined
        ? Math.max(
            0,
            turns.findIndex((t) => t.id === options.upToTurnId),
          )
        : turns.length;

    for (let t = 0; t < endIdx; t++) {
      appendTurnPair(
        messages,
        turns[t],
        stepId,
        stepCtx,
        sessionTurns,
        options.stepCompleted,
        true,
      );
    }
  }

  return function buildResumeMessages(
    stepIdx: number,
    subStepId: string,
    ctx: TContext,
    sessionTurns: SessionTurn[],
  ): ChatMessage[] {
    const messages: ChatMessage[] = [];

    for (let i = 0; i < stepIdx; i++) {
      const stepId = stepMeta[i]?.id;
      if (!stepId) continue;
      appendStepConversation(messages, stepId, ctx, sessionTurns, { stepCompleted: true });
    }

    const currentStepId = stepMeta[stepIdx]?.id;
    if (!currentStepId) return messages;

    if (isStepSkippable(currentStepId, ctx)) {
      messages.push({
        id: nextMessageId(),
        role: "bot",
        content: getCompletedSummary(currentStepId, { ...ctx, stepId: currentStepId } as TContext),
        timestamp: Date.now(),
        isSummary: true,
      });
      return messages;
    }

    appendStepConversation(messages, currentStepId, ctx, sessionTurns, {
      stepCompleted: false,
      upToTurnId: subStepId,
    });

    const currentCtx = { ...ctx, stepId: currentStepId, subStepId } as TContext;
    const activeTurns = getActiveTurns(currentStepId, currentCtx);
    const currentTurn = activeTurns.find((t) => t.id === subStepId);

    if (currentTurn) {
      messages.push({
        id: nextMessageId(),
        role: "bot",
        content: resolveBotMessage(currentTurn, currentCtx),
        timestamp: Date.now(),
        turnId: currentTurn.id,
        widget: currentTurn.inputMode === "widget" ? currentTurn.widget : undefined,
      });
    }

    return messages;
  };
}

export function createUseChatInputState<TContext extends { subStepId: string; stepId: string }>(
  helpers: ScriptHelpers<TContext>,
  getPlaceholder?: (turnId: string) => string,
) {
  const { getTurn, resolveQuickReplies } = helpers;

  return function useChatInputState(ctx: TContext): {
    inputMode: InputMode;
    quickReplies: ChatQuickReply[];
    placeholder: string;
  } {
    return useMemo(() => {
      const turn = getTurn(ctx.stepId, ctx.subStepId);
      if (!turn || turn.skipIf?.(ctx)) {
        return { inputMode: "none" as InputMode, quickReplies: [], placeholder: "" };
      }

      const inputMode = turn.inputMode;
      const quickReplies =
        inputMode === "quick_reply" || turn.allowTextWithQuickReplies
          ? resolveQuickReplies(turn, ctx)
          : [];

      const placeholder = getPlaceholder?.(turn.id) ?? "Digite sua resposta...";

      return { inputMode, quickReplies, placeholder };
    }, [ctx]);
  };
}

export function createUseChatEngineHelpers<TContext>(helpers: ScriptHelpers<TContext>) {
  const { getFirstTurnId, getTurn, getStepScript, getCompletedSummary, isStepSkippable } = helpers;

  return function useChatEngineHelpers() {
    const getInitialSubStep = useCallback((stepId: string, ctx: TContext, saved?: string) => {
      if (saved && getTurn(stepId, saved) && !getTurn(stepId, saved)?.skipIf?.(ctx)) {
        return saved;
      }
      return getFirstTurnId(stepId, ctx);
    }, []);

    const shouldSkipStep = useCallback((stepId: string, ctx: TContext) => {
      return isStepSkippable(stepId, ctx);
    }, []);

    const getStepSummary = useCallback((stepId: string, ctx: TContext) => {
      return getCompletedSummary(stepId, ctx);
    }, []);

    const getScriptForStep = useCallback((stepId: string) => {
      return getStepScript(stepId);
    }, []);

    return { getInitialSubStep, shouldSkipStep, getStepSummary, getScriptForStep };
  };
}
