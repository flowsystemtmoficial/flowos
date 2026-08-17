import { useEffect, useMemo, useRef, type ReactNode } from "react";
import { AnimatePresence } from "framer-motion";
import { ScrollArea } from "@/components/ui/scroll-area";
import { cn } from "@/lib/utils";
import { ChatBubble } from "./ChatBubble";
import { ChatQuickReplies } from "./ChatQuickReplies";
import { ChatTypingIndicator } from "./ChatTypingIndicator";
import type { ChatMessage, ChatQuickReply } from "./types";

export type ChatOptionsMessageProps = {
  options: ChatQuickReply[];
  onSelect: (value: string, label: string) => void;
  disabled?: boolean;
  primaryColor?: string;
  variant?: "all" | "primary" | "secondary";
};

interface ChatMessageListProps<TWidget extends string = string> {
  messages: ChatMessage<TWidget>[];
  isTyping?: boolean;
  renderWidget?: (widget: TWidget, messageId: string, turnId?: string) => React.ReactNode;
  quickReplies?: ChatQuickReply[];
  onQuickReply?: (value: string, label: string) => void;
  quickRepliesDisabled?: boolean;
  primaryColor?: string;
  optionsMessage?: ChatOptionsMessageProps;
  renderOptionsMessage?: (props: ChatOptionsMessageProps) => React.ReactNode;
  hideScrollbar?: boolean;
  /** Conteúdo fixo no topo da área rolável (ex.: logo do portal). */
  scrollHeader?: ReactNode;
  /** Conteúdo inline após as mensagens (ex.: chip de ação). */
  messageFooter?: ReactNode;
  /** "scroll" = área interna com scroll (onboarding). "flow" = cresce com o conteúdo (portal). */
  layout?: "scroll" | "flow";
}

export function ChatMessageList<TWidget extends string = string>({
  messages,
  isTyping,
  renderWidget,
  quickReplies = [],
  onQuickReply,
  quickRepliesDisabled,
  primaryColor,
  optionsMessage,
  renderOptionsMessage,
  hideScrollbar = false,
  scrollHeader,
  messageFooter,
  layout = "scroll",
}: ChatMessageListProps<TWidget>) {
  const bottomRef = useRef<HTMLDivElement>(null);
  const scrollContainerRef = useRef<HTMLDivElement>(null);

  const lastBotMessageId = useMemo(() => {
    for (let i = messages.length - 1; i >= 0; i--) {
      if (messages[i].role === "bot") return messages[i].id;
    }
    return null;
  }, [messages]);

  useEffect(() => {
    const container = scrollContainerRef.current;
    if (container) {
      container.scrollTo({ top: container.scrollHeight, behavior: "smooth" });
      return;
    }
    bottomRef.current?.scrollIntoView({ behavior: "smooth", block: "nearest" });
  }, [messages, isTyping, quickReplies, optionsMessage, messageFooter]);

  const messageList = (
    <div className="flex flex-col gap-4 p-4 pb-6">
      {scrollHeader}
      {messages.map((msg, idx) => {
        const isLast = idx === messages.length - 1;
        const showQuickReplies =
          isLast && msg.role === "bot" && quickReplies.length > 0 && !isTyping && !!onQuickReply;

        const showOptionsInBubble =
          !!optionsMessage &&
          msg.role === "bot" &&
          msg.id === lastBotMessageId &&
          !isTyping &&
          !!renderOptionsMessage;

        if (msg.role === "user") {
          return (
            <ChatBubble
              key={msg.id}
              message={msg}
              widgetType={msg.widget}
              primaryColor={primaryColor}
            >
              {msg.widget && renderWidget?.(msg.widget, msg.id, msg.turnId)}
            </ChatBubble>
          );
        }

        const optionsContent = showOptionsInBubble
          ? renderOptionsMessage({
              ...optionsMessage,
              disabled: optionsMessage.disabled ?? quickRepliesDisabled,
              primaryColor: optionsMessage.primaryColor ?? primaryColor,
              variant: "all",
            })
          : null;

        const widgetContent =
          msg.widget && renderWidget ? renderWidget(msg.widget, msg.id, msg.turnId) : null;

        const blockChildren =
          widgetContent || optionsContent ? (
            <>
              {widgetContent}
              {optionsContent}
            </>
          ) : null;

        return (
          <div key={msg.id} className={cn("flex w-full max-w-full flex-col gap-2 self-start")}>
            <ChatBubble
              message={msg}
              widgetType={msg.widget}
              primaryColor={primaryColor}
              blockChildren={blockChildren}
            />
            {showQuickReplies && (
              <ChatQuickReplies
                options={quickReplies}
                onSelect={onQuickReply}
                disabled={quickRepliesDisabled}
                className="pl-10"
                primaryColor={primaryColor}
              />
            )}
          </div>
        );
      })}
      {messageFooter ? <div className="pl-10">{messageFooter}</div> : null}
      <AnimatePresence>
        {isTyping && <ChatTypingIndicator primaryColor={primaryColor} />}
      </AnimatePresence>
      <div ref={bottomRef} />
    </div>
  );

  if (layout === "flow") {
    return messageList;
  }

  if (hideScrollbar) {
    return (
      <div className="flex min-h-0 flex-1 flex-col overflow-hidden">
        <div
          ref={scrollContainerRef}
          className="min-h-0 flex-1 touch-pan-y overflow-y-auto overscroll-y-contain [scrollbar-width:none] [-ms-overflow-style:none] [&::-webkit-scrollbar]:hidden"
        >
          {messageList}
        </div>
      </div>
    );
  }

  return (
    <div className="flex min-h-0 flex-1 flex-col overflow-hidden">
      <ScrollArea className="min-h-0 flex-1">{messageList}</ScrollArea>
    </div>
  );
}
