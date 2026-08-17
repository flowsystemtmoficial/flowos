import {
  createBuildResumeMessages,
  createUseChatEngineHelpers,
  createUseChatInputState,
  nextMessageId,
} from "@/components/chat/useChatEngine";
import { PORTAL_STEP_META } from "./portalConstants";
import { portalScriptHelpers, reconstructUserReply } from "./portalScript";
import { REGISTRATION_PLACEHOLDERS } from "./registrationChatTurns";
import type { PortalChatContext, ChatMessage } from "./portalTypes";

export { nextMessageId };

const buildResumeMessagesBase = createBuildResumeMessages(
  PORTAL_STEP_META,
  portalScriptHelpers,
  reconstructUserReply,
);

export function buildResumeMessages(
  stepIdx: number,
  subStepId: string,
  ctx: PortalChatContext,
  sessionTurns: Parameters<typeof buildResumeMessagesBase>[3],
): ChatMessage[] {
  return buildResumeMessagesBase(stepIdx, subStepId, ctx, sessionTurns) as ChatMessage[];
}

export const useChatInputState = createUseChatInputState<PortalChatContext>(
  portalScriptHelpers,
  (turnId) => REGISTRATION_PLACEHOLDERS[turnId] ?? "Digite sua resposta...",
);

export const useChatEngineHelpers = createUseChatEngineHelpers(portalScriptHelpers);

export {
  getFirstTurnId,
  getTurn,
  getNextTurnId,
  resolveBotMessage,
  resolveQuickReplies,
  getStepIndex,
  getActiveTurns,
  isStepSkippable,
} from "./portalScript";
