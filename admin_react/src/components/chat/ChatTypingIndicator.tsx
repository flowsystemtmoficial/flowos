import { motion } from "framer-motion";
import { Sparkles } from "lucide-react";

interface ChatTypingIndicatorProps {
  primaryColor?: string;
}

export function ChatTypingIndicator({ primaryColor = "#f97316" }: ChatTypingIndicatorProps) {
  return (
    <motion.div
      initial={{ opacity: 0, y: 8 }}
      animate={{ opacity: 1, y: 0 }}
      exit={{ opacity: 0 }}
      className="flex gap-2.5 self-start max-w-[92%]"
    >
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
      <div className="rounded-2xl rounded-tl-sm border border-white/8 bg-white/[0.04] px-4 py-3">
        <div className="flex items-center gap-1">
          {[0, 1, 2].map((i) => (
            <motion.span
              key={i}
              className="h-2 w-2 rounded-full"
              style={{ backgroundColor: `${primaryColor}B3` }}
              animate={{ opacity: [0.3, 1, 0.3], y: [0, -3, 0] }}
              transition={{ duration: 0.8, repeat: Infinity, delay: i * 0.15 }}
            />
          ))}
        </div>
      </div>
    </motion.div>
  );
}
