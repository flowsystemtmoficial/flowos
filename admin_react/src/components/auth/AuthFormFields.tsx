import type { ReactNode } from "react";
import { Eye, EyeOff, Lock, Mail } from "lucide-react";
import type { Control, FieldPath, FieldValues } from "react-hook-form";
import * as z from "zod";
import { FormControl, FormField, FormItem, FormLabel, FormMessage } from "@/components/ui/form";
import { Input } from "@/components/ui/input";
import { cn } from "@/lib/utils";

export const authEmailSchema = z.string().email("E-mail inválido");

export const authPasswordSchema = z.string().min(6, "A senha deve ter pelo menos 6 caracteres");

export const authStrongPasswordSchema = z
  .string()
  .min(8, "A senha deve ter pelo menos 8 caracteres")
  .regex(/[A-Z]/, "A senha deve conter pelo menos uma letra maiúscula")
  .regex(/[a-z]/, "A senha deve conter pelo menos uma letra minúscula")
  .regex(/\d/, "A senha deve conter pelo menos um número");

type AuthFieldVariant = "default" | "premium";

type AuthEmailFieldProps<T extends FieldValues> = {
  control: Control<T>;
  name: FieldPath<T>;
  label?: string;
  placeholder?: string;
  disabled?: boolean;
  autoFocus?: boolean;
  icon?: ReactNode;
  className?: string;
  ringColor?: string;
  variant?: AuthFieldVariant;
};

export function AuthEmailField<T extends FieldValues>({
  control,
  name,
  label = "E-mail",
  placeholder = "seu@email.com",
  disabled,
  autoFocus,
  icon,
  className,
  ringColor,
  variant = "premium",
}: AuthEmailFieldProps<T>) {
  const resolvedIcon = icon ?? (variant === "premium" ? <Mail className="h-4 w-4" /> : null);

  return (
    <FormField
      control={control}
      name={name}
      render={({ field }) => (
        <FormItem>
          <FormLabel className="text-sm font-medium text-white/70">{label}</FormLabel>
          <FormControl>
            <div className="relative">
              {resolvedIcon && (
                <span className="absolute left-3 top-1/2 -translate-y-1/2 text-muted-foreground">
                  {resolvedIcon}
                </span>
              )}
              <Input
                placeholder={placeholder}
                {...field}
                disabled={disabled}
                autoComplete="email"
                autoFocus={autoFocus}
                className={cn(
                  "h-12 rounded-xl",
                  variant === "premium" && "auth-input",
                  variant === "default" && "bg-card/40",
                  resolvedIcon && "pl-10",
                  className,
                )}
                style={
                  ringColor ? ({ "--tw-ring-color": ringColor } as React.CSSProperties) : undefined
                }
              />
            </div>
          </FormControl>
          <FormMessage />
        </FormItem>
      )}
    />
  );
}

type AuthPasswordFieldProps<T extends FieldValues> = {
  control: Control<T>;
  name: FieldPath<T>;
  label?: string;
  placeholder?: string;
  show: boolean;
  onToggle: () => void;
  autoFocus?: boolean;
  autoComplete?: string;
  icon?: ReactNode;
  labelExtra?: ReactNode;
  className?: string;
  ringColor?: string;
  variant?: AuthFieldVariant;
};

export function AuthPasswordField<T extends FieldValues>({
  control,
  name,
  label = "Senha",
  placeholder = "••••••••",
  show,
  onToggle,
  autoFocus,
  autoComplete = "current-password",
  icon,
  labelExtra,
  className,
  ringColor,
  variant = "premium",
}: AuthPasswordFieldProps<T>) {
  const resolvedIcon = icon ?? (variant === "premium" ? <Lock className="h-4 w-4" /> : null);

  return (
    <FormField
      control={control}
      name={name}
      render={({ field }) => (
        <FormItem>
          <div className="flex items-center justify-between gap-2">
            <FormLabel className="text-sm font-medium text-white/70">{label}</FormLabel>
            {labelExtra}
          </div>
          <FormControl>
            <div className="relative">
              {resolvedIcon && (
                <span className="absolute left-3 top-1/2 -translate-y-1/2 text-muted-foreground">
                  {resolvedIcon}
                </span>
              )}
              <Input
                type={show ? "text" : "password"}
                placeholder={placeholder}
                {...field}
                autoComplete={autoComplete}
                autoFocus={autoFocus}
                className={cn(
                  "h-12 pr-11 rounded-xl",
                  variant === "premium" && "auth-input",
                  variant === "default" && "bg-card/40",
                  resolvedIcon && "pl-10",
                  className,
                )}
                style={
                  ringColor ? ({ "--tw-ring-color": ringColor } as React.CSSProperties) : undefined
                }
              />
              <button
                type="button"
                onClick={onToggle}
                className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground transition-colors"
                aria-label={show ? "Ocultar senha" : "Mostrar senha"}
              >
                {show ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
              </button>
            </div>
          </FormControl>
          <FormMessage />
        </FormItem>
      )}
    />
  );
}
