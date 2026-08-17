export type ChatRole = "bot" | "user";

export type InputMode = "text" | "quick_reply" | "widget" | "none";

export type SessionTurn = {
  stepId: string;
  turnId: string;
  userDisplay: string;
};

export type ChatMessage<TWidget extends string = string> = {
  id: string;
  role: ChatRole;
  content: string;
  timestamp: number;
  widget?: TWidget;
  turnId?: string;
  isSummary?: boolean;
};

export type ValidationResult<TDraft = unknown> =
  | {
      ok: true;
      userDisplay: string;
      patch?: Partial<TDraft>;
      nextSubStep?: string;
      nextStepId?: string;
    }
  | { ok: false; error: string };

export type ChatQuickReply = {
  label: string;
  value: string;
  primary?: boolean;
  description?: string;
};

export type ScriptTurn<TContext = unknown, TDraft = unknown, TWidget extends string = string> = {
  id: string;
  botMessage: string | ((ctx: TContext) => string);
  inputMode: InputMode;
  quickReplies?: ChatQuickReply[] | ((ctx: TContext) => ChatQuickReply[]);
  widget?: TWidget;
  allowTextWithQuickReplies?: boolean;
  skipIf?: (ctx: TContext) => boolean;
  validate?: (input: string, ctx: TContext) => ValidationResult<TDraft>;
  isLastInStep?: boolean;
};

export type StepScript<TContext = unknown> = {
  stepId: string;
  summaryMessage: (ctx: TContext) => string;
  skipIf?: (ctx: TContext) => boolean;
  turns: ScriptTurn<TContext>[];
};

export type StepMetaItem = {
  id: string;
  short?: string;
  title?: string;
  progressLabel?: string;
  progressTotal?: number;
};
