import { useState } from "react";
import { Plus, X } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { MODALITY_QUICK_SUGGESTIONS } from "../onboardingScript";

interface ChatModalitiesWidgetProps {
  modalities: string[];
  onChange: (modalities: string[]) => void;
  onConfirm: () => void;
  busy?: boolean;
}

export function ChatModalitiesWidget({
  modalities,
  onChange,
  onConfirm,
  busy,
}: ChatModalitiesWidgetProps) {
  const [input, setInput] = useState("");

  const addModality = (name: string) => {
    const trimmed = name.trim();
    if (!trimmed) return;
    const lower = trimmed.toLowerCase();
    if (modalities.some((m) => m.toLowerCase() === lower)) return;
    onChange([...modalities, trimmed]);
    setInput("");
  };

  const removeModality = (name: string) => {
    onChange(modalities.filter((m) => m !== name));
  };

  return (
    <div className="space-y-3">
      <div className="flex flex-wrap gap-1.5">
        {MODALITY_QUICK_SUGGESTIONS.map((s) => (
          <Button
            key={s}
            type="button"
            variant="outline"
            size="sm"
            className="rounded-full h-7 text-xs"
            onClick={() => addModality(s)}
          >
            {s}
          </Button>
        ))}
      </div>
      <div className="flex gap-2">
        <Input
          value={input}
          onChange={(e) => setInput(e.target.value)}
          placeholder="Outra modalidade..."
          className="h-9"
          onKeyDown={(e) => {
            if (e.key === "Enter") {
              e.preventDefault();
              addModality(input);
            }
          }}
        />
        <Button
          type="button"
          size="icon"
          variant="outline"
          className="shrink-0"
          onClick={() => addModality(input)}
        >
          <Plus className="h-4 w-4" />
        </Button>
      </div>
      {modalities.length > 0 && (
        <div className="flex flex-wrap gap-2">
          {modalities.map((m) => (
            <span
              key={m}
              className="inline-flex items-center gap-1 rounded-full bg-orange-500/15 px-3 py-1 text-xs font-medium text-orange-300"
            >
              {m}
              <button type="button" onClick={() => removeModality(m)} aria-label={`Remover ${m}`}>
                <X className="h-3 w-3" />
              </button>
            </span>
          ))}
        </div>
      )}
      <Button
        type="button"
        onClick={onConfirm}
        disabled={busy || modalities.length === 0}
        className="w-full rounded-full bg-orange-500 hover:bg-orange-600"
      >
        Salvar modalidades
      </Button>
    </div>
  );
}
