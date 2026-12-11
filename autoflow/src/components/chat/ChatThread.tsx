import { useEffect, useRef } from "react";
import { cn } from "@/lib/utils";
import { ChatBubble, ChatTypingIndicator, type ChatBubbleRole } from "./ChatBubble";

export type ChatThreadMessage = {
  id: string;
  role: ChatBubbleRole;
  content: React.ReactNode;
};

type ChatThreadProps = {
  messages: ChatThreadMessage[];
  footer?: React.ReactNode;
  isTyping?: boolean;
  className?: string;
};

export function ChatThread({ messages, footer, isTyping, className }: ChatThreadProps) {
  const bottomRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    bottomRef.current?.scrollIntoView({ behavior: "smooth" });
  }, [messages.length, isTyping, footer]);

  return (
    <div
      className={cn(
        "flex flex-1 flex-col gap-3 overflow-y-auto scrollbar-none px-4 py-4 sm:px-6",
        className,
      )}
    >
      {messages.map((msg) => (
        <ChatBubble key={msg.id} role={msg.role}>
          {msg.content}
        </ChatBubble>
      ))}
      {footer}
      {isTyping && <ChatTypingIndicator />}
      <div ref={bottomRef} className="h-4 shrink-0" />
    </div>
  );
}
