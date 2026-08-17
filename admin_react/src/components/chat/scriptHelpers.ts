import type { ChatQuickReply, ScriptTurn, StepMetaItem, StepScript } from "./types";

export function createScriptHelpers<TContext>(
  scripts: StepScript<TContext>[],
  stepMeta: StepMetaItem[],
) {
  function getStepScript(stepId: string): StepScript<TContext> | undefined {
    return scripts.find((s) => s.stepId === stepId);
  }

  function getFirstTurnId(stepId: string, ctx: TContext): string {
    const script = getStepScript(stepId);
    if (!script) return "";
    const turn = script.turns.find((t) => !t.skipIf?.(ctx));
    return turn?.id ?? script.turns[0]?.id ?? "";
  }

  function getTurn(stepId: string, turnId: string): ScriptTurn<TContext> | undefined {
    return getStepScript(stepId)?.turns.find((t) => t.id === turnId);
  }

  function resolveBotMessage(turn: ScriptTurn<TContext>, ctx: TContext): string {
    return typeof turn.botMessage === "function" ? turn.botMessage(ctx) : turn.botMessage;
  }

  function resolveQuickReplies(turn: ScriptTurn<TContext>, ctx: TContext): ChatQuickReply[] {
    if (!turn.quickReplies) return [];
    return typeof turn.quickReplies === "function" ? turn.quickReplies(ctx) : turn.quickReplies;
  }

  function getStepIndex(stepId: string): number {
    return stepMeta.findIndex((s) => s.id === stepId);
  }

  function getCompletedSummary(stepId: string, ctx: TContext): string {
    const script = getStepScript(stepId);
    return script?.summaryMessage(ctx) ?? stepMeta.find((s) => s.id === stepId)?.short ?? stepId;
  }

  function getActiveTurns(stepId: string, ctx: TContext): ScriptTurn<TContext>[] {
    const script = getStepScript(stepId);
    if (!script) return [];
    if (script.skipIf?.(ctx)) return [];
    return script.turns.filter((t) => !t.skipIf?.(ctx));
  }

  function getTurnIndex(stepId: string, turnId: string, ctx: TContext): number {
    return getActiveTurns(stepId, ctx).findIndex((t) => t.id === turnId);
  }

  function getNextTurnId(stepId: string, currentTurnId: string, ctx: TContext): string | null {
    const turns = getActiveTurns(stepId, ctx);
    const idx = turns.findIndex((t) => t.id === currentTurnId);
    if (idx < 0 || idx >= turns.length - 1) return null;
    return turns[idx + 1].id;
  }

  function isStepSkippable(stepId: string, ctx: TContext): boolean {
    return getStepScript(stepId)?.skipIf?.(ctx) ?? false;
  }

  return {
    getStepScript,
    getFirstTurnId,
    getTurn,
    resolveBotMessage,
    resolveQuickReplies,
    getStepIndex,
    getCompletedSummary,
    getActiveTurns,
    getTurnIndex,
    getNextTurnId,
    isStepSkippable,
  };
}

export type ScriptHelpers<TContext> = ReturnType<typeof createScriptHelpers<TContext>>;
