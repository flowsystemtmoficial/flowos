import { motion } from "framer-motion";
import { moduleTabSpring } from "@/lib/motion";
import { useReducedMotion } from "@/hooks/use-reduced-motion";
import { cn } from "@/lib/utils";

interface ChatProgressBarProps {
  completedCount: number;
  total: number;
  label?: string;
  primaryColor?: string;
}

export function ChatProgressBar({
  completedCount,
  total,
  label = "Progresso",
  primaryColor = "#f97316",
}: ChatProgressBarProps) {
  const reducedMotion = useReducedMotion();
  const pct = Math.min(100, Math.round((completedCount / Math.max(1, total)) * 100));

  return (
    <div className="shrink-0 border-b border-white/8 bg-background/80 backdrop-blur-md px-4 py-3">
      <div className="mb-2 flex items-center justify-between gap-3">
        <p className="text-xs font-semibold text-muted-foreground">{label}</p>
        <p className="text-xs font-bold tabular-nums" style={{ color: primaryColor }}>
          {completedCount}/{total}
        </p>
      </div>
      <div className="relative h-1.5 overflow-hidden rounded-full bg-muted">
        <div
          className="absolute inset-y-0 left-0 rounded-full transition-all duration-300"
          style={{ width: `${pct}%`, backgroundColor: primaryColor }}
        />
        {!reducedMotion && pct > 0 && (
          <motion.div
            layoutId="chat-progress-fill"
            className="absolute inset-y-0 left-0 rounded-full"
            style={{ width: `${pct}%`, backgroundColor: primaryColor }}
            transition={moduleTabSpring}
          />
        )}
      </div>
      <div className="mt-2 flex gap-1">
        {Array.from({ length: total }).map((_, i) => (
          <div
            key={i}
            className={cn(
              "h-1 flex-1 rounded-full transition-colors",
              i < completedCount ? "" : "bg-muted",
            )}
            style={i < completedCount ? { backgroundColor: `${primaryColor}99` } : undefined}
          />
        ))}
      </div>
    </div>
  );
}
