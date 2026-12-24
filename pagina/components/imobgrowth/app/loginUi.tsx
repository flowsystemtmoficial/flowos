"use client";

// Peças do login, iguais às do app Flutter. As cores seguem o tema (claro ou escuro) do painel.
import { Eye, EyeOff, Loader2, Lock, type LucideIcon } from "lucide-react";
import { useState, type ReactNode } from "react";
import { cn } from "@/lib/utils";

// Cor da marca legível como texto nos dois temas (amarelo puro some no branco).
export const accentText = "text-[color-mix(in_srgb,var(--primary)_45%,var(--foreground))]";

export const labelClass = "block text-xs font-bold tracking-[1.5px] text-muted-foreground";

export const boxClass =
  "w-full rounded-xl border border-border bg-transparent py-4 text-base text-foreground outline-none placeholder:text-muted-foreground/70 focus:border-primary focus:ring-[0.5px] focus:ring-primary";

// Tira o fundo azul claro do preenchimento automático do navegador.
const autofillClass = "[&:-webkit-autofill]:shadow-[inset_0_0_0_1000px_var(--card)] [&:-webkit-autofill]:[-webkit-text-fill-color:var(--foreground)]";

type InputProps = React.InputHTMLAttributes<HTMLInputElement> & { icon: LucideIcon; suffix?: ReactNode };

export function LoginInput({ icon: Icon, suffix, className, ...props }: InputProps) {
  return (
    <div className="relative">
      <Icon className="pointer-events-none absolute left-3.5 top-1/2 size-5 -translate-y-1/2 text-muted-foreground" />
      <input className={cn(boxClass, autofillClass, "pl-12", suffix ? "pr-12" : "pr-3", className)} {...props} />
      {suffix && <div className="absolute right-2 top-1/2 flex -translate-y-1/2 p-1.5">{suffix}</div>}
    </div>
  );
}

export function PasswordInput(props: Omit<InputProps, "icon" | "suffix" | "type">) {
  const [show, setShow] = useState(false);
  const label = show ? "Ocultar senha" : "Mostrar senha";
  return (
    <LoginInput
      {...props}
      icon={Lock}
      type={show ? "text" : "password"}
      suffix={
        <button type="button" onClick={() => setShow(!show)} aria-label={label} title={label} className="cursor-pointer text-muted-foreground">
          {show ? <Eye className="size-5" /> : <EyeOff className="size-5" />}
        </button>
      }
    />
  );
}

export function LoginButton({ loading, children }: { loading?: boolean; children: ReactNode }) {
  return (
    <button
      type="submit"
      disabled={loading}
      className="mt-8 flex w-full cursor-pointer items-center justify-center gap-2 rounded-xl bg-primary py-4 text-base font-bold tracking-wide text-primary-foreground shadow-[0_4px_20px_color-mix(in_srgb,var(--primary)_35%,transparent)] transition hover:opacity-90 disabled:cursor-default disabled:opacity-60"
    >
      {loading ? <Loader2 className="size-6 animate-spin" /> : children}
    </button>
  );
}

export const LoginError = ({ children }: { children: string }) =>
  children ? <p role="alert" className="mt-4 text-center text-sm text-red-500">{children}</p> : null;
