import { motion } from "framer-motion";
import { Loader2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";

export type QuickReply = {
  id: string;
  label: string;
};

type ChatQuickRepliesProps = {
  options: QuickReply[];
  onSelect: (option: QuickReply) => void;
  disabled?: boolean;
  loadingOptionId?: string | null;
  className?: string;
};

export function ChatQuickReplies({
  options,
  onSelect,
  disabled,
  loadingOptionId,
  className,
}: ChatQuickRepliesProps) {
  if (options.length === 0) return null;

  return (
    <motion.div
      initial={{ opacity: 0, y: 6 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.2 }}
      className={cn("flex w-full flex-wrap justify-start gap-2 pt-1", className)}
    >
      {options.map((option) => {
        const isLoading = loadingOptionId === option.id;
        return (
          <Button
            key={option.id}
            type="button"
            variant="outline"
            size="sm"
            disabled={disabled || isLoading}
            className="rounded-full border-primary/40 bg-background/80 px-4 text-xs font-semibold text-foreground shadow-sm hover:border-primary hover:bg-primary/10"
            onClick={() => onSelect(option)}
          >
            {isLoading ? (
              <>
                <Loader2 className="mr-2 h-3.5 w-3.5 animate-spin" />
                Aguarde...
              </>
            ) : (
              option.label
            )}
          </Button>
        );
      })}
    </motion.div>
  );
}
