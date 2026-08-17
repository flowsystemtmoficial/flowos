import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";
import type { ChatQuickReply } from "./types";

interface ChatQuickRepliesProps {
  options: ChatQuickReply[];
  onSelect: (value: string, label: string) => void;
  disabled?: boolean;
  className?: string;
  primaryColor?: string;
}

export function ChatQuickReplies({
  options,
  onSelect,
  disabled,
  className,
  primaryColor = "#f97316",
}: ChatQuickRepliesProps) {
  if (options.length === 0) return null;

  return (
    <div className={cn("flex flex-wrap gap-2", className)}>
      {options.map((opt) => (
        <Button
          key={opt.value}
          type="button"
          variant="outline"
          size="sm"
          disabled={disabled}
          onClick={() => onSelect(opt.value, opt.label)}
          className="rounded-full text-foreground"
          style={{
            borderColor: `${primaryColor}50`,
            backgroundColor: `${primaryColor}0D`,
          }}
        >
          {opt.label}
        </Button>
      ))}
    </div>
  );
}
