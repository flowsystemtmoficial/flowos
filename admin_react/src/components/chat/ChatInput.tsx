import { useEffect, useRef } from "react";
import { ArrowRight, Loader2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";

interface ChatInputProps {
  value: string;
  onChange: (value: string) => void;
  onSubmit: () => void;
  disabled?: boolean;
  busy?: boolean;
  placeholder?: string;
  primaryColor?: string;
  /** Muda quando há nova mensagem ou passo — dispara foco automático no campo. */
  focusTrigger?: string | number;
}

export function ChatInput({
  value,
  onChange,
  onSubmit,
  disabled,
  busy,
  placeholder = "Digite sua resposta...",
  primaryColor = "#f97316",
  focusTrigger,
}: ChatInputProps) {
  const inputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if (disabled || busy) return;
    const timer = window.setTimeout(() => {
      inputRef.current?.focus({ preventScroll: true });
    }, 80);
    return () => window.clearTimeout(timer);
  }, [focusTrigger, disabled, busy, placeholder]);

  const handleKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === "Enter" && !e.shiftKey) {
      e.preventDefault();
      if (!disabled && !busy && value.trim()) onSubmit();
    }
  };

  return (
    <div className="shrink-0 bg-background/90 px-4 pb-3 backdrop-blur-md">
      <div className="flex w-full items-start gap-2.5">
        <div className="h-8 w-8 shrink-0" aria-hidden="true" />
        <div className="flex min-w-0 flex-1 flex-col gap-3 border-t border-white/8 pt-3">
          <div className="flex min-w-0 flex-1 items-center gap-2">
            <Input
              ref={inputRef}
              value={value}
              onChange={(e) => onChange(e.target.value)}
              onKeyDown={handleKeyDown}
              disabled={disabled || busy}
              placeholder={placeholder}
              className="min-w-0 flex-1 rounded-full border-white/10 bg-white/[0.03]"
            />
            <Button
              type="button"
              size="icon"
              disabled={disabled || busy || !value.trim()}
              onClick={onSubmit}
              className="shrink-0 rounded-full border-0 text-white hover:opacity-90"
              style={{ backgroundColor: primaryColor }}
            >
              {busy ? (
                <Loader2 className="h-4 w-4 animate-spin" />
              ) : (
                <ArrowRight className="h-4 w-4" />
              )}
            </Button>
          </div>
        </div>
      </div>
    </div>
  );
}
