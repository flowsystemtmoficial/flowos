import { useState, useEffect, useRef } from "react";
import type { JSX, KeyboardEvent, RefObject } from "react";
import { Input } from "@/components/ui/input";
import { Textarea } from "@/components/ui/textarea";
import { cn } from "@/lib/utils";

interface EditableTextProps {
  value: string;
  onChange: (value: string) => void;
  multiline?: boolean;
  className?: string;
  tagName?: keyof JSX.IntrinsicElements;
  disabled?: boolean;
  placeholder?: string;
}

export function EditableText({
  value,
  onChange,
  multiline = false,
  className,
  tagName: Tag = "div",
  disabled = false,
  placeholder,
}: EditableTextProps) {
  const [isEditing, setIsEditing] = useState(false);
  const [tempValue, setTempValue] = useState(value);
  const inputRef = useRef<HTMLInputElement | HTMLTextAreaElement>(null);

  useEffect(() => {
    setTempValue(value);
  }, [value]);

  useEffect(() => {
    if (isEditing && inputRef.current) {
      inputRef.current.focus();
    }
  }, [isEditing]);

  useEffect(() => {
    if (disabled && isEditing) setIsEditing(false);
  }, [disabled, isEditing]);

  const handleBlur = () => {
    setIsEditing(false);
    if (tempValue !== value) {
      onChange(tempValue);
    }
  };

  const handleKeyDown = (e: KeyboardEvent<HTMLInputElement | HTMLTextAreaElement>) => {
    if (e.key === "Enter" && !multiline) {
      handleBlur();
    }
    if (e.key === "Escape") {
      setTempValue(value);
      setIsEditing(false);
    }
  };

  if (isEditing) {
    return multiline ? (
      <Textarea
        ref={inputRef as RefObject<HTMLTextAreaElement>}
        value={tempValue}
        onChange={(e) => setTempValue(e.target.value)}
        onBlur={handleBlur}
        onKeyDown={handleKeyDown}
        placeholder={placeholder}
        className={cn(
          "min-h-[120px] w-full bg-background/90 backdrop-blur-md border-primary text-white p-4 text-lg ring-2 ring-primary/50",
          className,
        )}
      />
    ) : (
      <Input
        ref={inputRef as RefObject<HTMLInputElement>}
        value={tempValue}
        onChange={(e) => setTempValue(e.target.value)}
        onBlur={handleBlur}
        onKeyDown={handleKeyDown}
        placeholder={placeholder}
        className={cn(
          "w-full bg-background/90 backdrop-blur-md border-primary text-white p-4 h-auto text-lg ring-2 ring-primary/50",
          className,
        )}
      />
    );
  }

  return (
    <Tag
      onDoubleClick={() => !disabled && setIsEditing(true)}
      className={cn(
        disabled
          ? "cursor-default opacity-60"
          : "cursor-pointer hover:outline hover:outline-primary/50 hover:outline-dashed transition-all rounded p-2 hover:outline-offset-4",
        className,
      )}
      title={disabled ? undefined : "Clique duplo para editar"}
    >
      {value || (
        <span className="text-muted-foreground italic">
          {placeholder || "Clique duplo para editar"}
        </span>
      )}
    </Tag>
  );
}
