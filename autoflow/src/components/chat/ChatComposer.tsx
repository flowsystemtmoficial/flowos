import { Send } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { cn } from "@/lib/utils";

type ChatComposerProps = {
  value: string;
  onChange: (value: string) => void;
  onSubmit: () => void;
  placeholder?: string;
  disabled?: boolean;
  className?: string;
  prefix?: string;
  inputMode?: "text" | "numeric";
};

export function ChatComposer({
  value,
  onChange,
  onSubmit,
  placeholder = "Digite sua resposta...",
  disabled,
  className,
  prefix,
  inputMode = "text",
}: ChatComposerProps) {
  const handleKeyDown = (e: React.KeyboardEvent<HTMLInputElement>) => {
    if (e.key === "Enter" && !e.shiftKey) {
      e.preventDefault();
      if (value.trim() && !disabled) onSubmit();
    }
  };

  return (
    <div
      className={cn(
        "flex shrink-0 items-center gap-2 border-t border-border bg-background/95 px-4 py-3 backdrop-blur-md sm:px-6",
        className,
      )}
    >
      <div className="relative flex-1">
        {prefix && (
          <span className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-sm text-muted-foreground">
            {prefix}
          </span>
        )}
        <Input
          value={value}
          onChange={(e) => onChange(e.target.value)}
          onKeyDown={handleKeyDown}
          placeholder={placeholder}
          disabled={disabled}
          inputMode={inputMode}
          className={cn(
            "h-11 rounded-xl border-border bg-card",
            prefix && "pl-10",
          )}
        />
      </div>
      <Button
        type="button"
        size="icon"
        className="h-11 w-11 shrink-0 rounded-xl bg-gradient-gold hover:brightness-110"
        disabled={disabled || !value.trim()}
        onClick={onSubmit}
        aria-label="Enviar"
      >
        <Send className="h-4 w-4" />
      </Button>
    </div>
  );
}
