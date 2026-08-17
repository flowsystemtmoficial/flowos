import { STEP_META } from "../useOnboardingFlow";
import { createScriptHelpers } from "@/components/chat/scriptHelpers";
import {
  createBuildResumeMessages,
  createUseChatEngineHelpers,
  createUseChatInputState,
  nextMessageId,
} from "@/components/chat/useChatEngine";
import { ONBOARDING_SCRIPTS, reconstructUserReply } from "./onboardingScript";
import type { ChatContext, ChatMessage } from "./types";

const helpers = createScriptHelpers(ONBOARDING_SCRIPTS, STEP_META);

export { nextMessageId };

const buildResumeMessagesBase = createBuildResumeMessages(STEP_META, helpers, reconstructUserReply);

export function buildResumeMessages(
  stepIdx: number,
  subStepId: string,
  ctx: ChatContext,
  sessionTurns: Parameters<typeof buildResumeMessagesBase>[3],
): ChatMessage[] {
  return buildResumeMessagesBase(stepIdx, subStepId, ctx, sessionTurns) as ChatMessage[];
}

export const useChatInputState = createUseChatInputState<ChatContext>(helpers, (turnId) => {
  if (turnId === "settings_phone") return "Ex: (11) 99999-9999";
  if (turnId === "settings_year") return "Ex: 2015";
  if (turnId === "plan_name") return "Nome do plano...";
  return "Digite sua resposta...";
});

export const useChatEngineHelpers = createUseChatEngineHelpers(helpers);

export function useCurrentTurn(ctx: ChatContext) {
  const turn = helpers.getTurn(ctx.stepId, ctx.subStepId);
  if (!turn || turn.skipIf?.(ctx)) return null;
  return turn;
}
