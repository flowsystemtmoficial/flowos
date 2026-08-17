import { Children, isValidElement, type ReactNode } from "react";
import { motion } from "framer-motion";
import { Sparkles } from "lucide-react";
import { cn } from "@/lib/utils";
import type { ChatMessage } from "./types";

function hasRenderableChildren(node: ReactNode): boolean {
  return Children.toArray(node).some((child) => {
    if (child == null) return false;
    if (typeof child === "string") return child.trim().length > 0;
    return isValidElement(child);
  });
}

interface ChatBubbleProps<TWidget extends string = string> {
  message: ChatMessage<TWidget>;
  children?: React.ReactNode;
  inlineChildren?: React.ReactNode;
  blockChildren?: React.ReactNode;
  widgetType?: TWidget;
  primaryColor?: string;
}

export function ChatBubble<TWidget extends string = string>({
  message,
  children,
  inlineChildren,
  blockChildren,
  widgetType,
  primaryColor = "#f97316",
}: ChatBubbleProps<TWidget>) {
  const isBot = message.role === "bot";
  const resolvedBlockChildren = blockChildren ?? children;
  const hasInlineChildren = hasRenderableChildren(inlineChildren);
  const hasBlockChildren = hasRenderableChildren(resolvedBlockChildren);
  const hasChildren = hasInlineChildren || hasBlockChildren;

  return (
    <motion.div
      initial={{ opacity: 0, y: 8 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.25 }}
      className={cn(
        "flex w-full max-w-full gap-2.5",
        isBot ? "self-start" : "self-end flex-row-reverse max-w-[88%]",
      )}
    >
      {isBot && (
        <div
          className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full border"
          style={{
            borderColor: `${primaryColor}50`,
            backgroundColor: `${primaryColor}18`,
            color: primaryColor,
          }}
        >
          <Sparkles className="h-4 w-4" />
        </div>
      )}
      <div
        className={cn(
          "rounded-2xl px-4 py-3 text-sm leading-relaxed shadow-sm",
          isBot && "min-w-0 flex-1",
          isBot
            ? "rounded-tl-sm border border-white/8 bg-white/[0.04] text-foreground"
            : "rounded-tr-sm text-white",
          message.isSummary && "opacity-80 border-dashed",
        )}
        style={!isBot ? { backgroundColor: primaryColor } : undefined}
      >
        {message.content.trim() ? <p className="whitespace-pre-wrap">{message.content}</p> : null}
        {isBot && hasInlineChildren && (
          <div className={cn(message.content.trim() ? "mt-3" : "")}>{inlineChildren}</div>
        )}
        {isBot && hasBlockChildren && (
          <div
            className={cn(
              !message.content.trim() && !hasInlineChildren
                ? ""
                : "mt-3 border-t border-white/8 pt-3",
            )}
          >
            {resolvedBlockChildren}
          </div>
        )}
      </div>
    </motion.div>
  );
}
