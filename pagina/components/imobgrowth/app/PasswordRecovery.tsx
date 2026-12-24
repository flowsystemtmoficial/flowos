"use client";

// Recuperação de senha em 3 passos, como no app: e-mail → código → nova senha.
import { CircleCheck, CircleX, Loader2, Mail } from "lucide-react";
import { useEffect, useState } from "react";
import { toast } from "sonner";
import { checkEmail, forgotPassword, resetPassword } from "@/lib/imob-app/api";
import { cn } from "@/lib/utils";
import { boxClass, labelClass, LoginButton, LoginError, LoginInput, PasswordInput } from "./loginUi";

export type RecoveryStep = "email" | "code" | "password";

const isEmail = (v: string) => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v);

export default function PasswordRecovery({
  appName, step, onStep, onExit,
}: { appName: string; step: RecoveryStep; onStep: (s: RecoveryStep) => void; onExit: () => void }) {
  const [email, setEmail] = useState("");
  const [code, setCode] = useState("");
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const [checked, setChecked] = useState<{ email: string; exists: boolean | null } | null>(null);

  const address = email.trim().toLowerCase();
  const valid = isEmail(address);
  const checking = valid && checked?.email !== address;
  // O aviso é só informativo: nunca bloqueia o envio.
  const exists = valid && !checking ? checked?.exists : null;

  useEffect(() => {
    if (!isEmail(address)) return;
    let active = true;
    const timer = setTimeout(async () => {
      const found = await checkEmail(address);
      if (active) setChecked({ email: address, exists: found });
    }, 600);
    return () => {
      active = false;
      clearTimeout(timer);
    };
  }, [address]);

  function go(next: RecoveryStep) {
    setError("");
    onStep(next);
  }

  async function send(action: () => Promise<void>) {
    setBusy(true);
    setError("");
    try {
      await action();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Ocorreu um erro inesperado.");
    } finally {
      setBusy(false);
    }
  }

  function submit(e: React.FormEvent) {
    e.preventDefault();
    if (step === "email") {
      if (!address) return setError("Informe o seu e-mail para recuperar a senha.");
      if (!valid) return setError("Informe um e-mail válido.");
      void send(async () => {
        await forgotPassword(address);
        toast.success("Código de recuperação enviado para o seu e-mail!");
        go("code");
      });
    } else if (step === "code") {
      if (!code) return setError("Digite o código de 6 dígitos recebido no seu e-mail.");
      if (!/^\d{6}$/.test(code)) return setError("O código deve conter exatamente 6 dígitos numéricos.");
      go("password");
    } else {
      const next = password.trim();
      if (!next || !confirm.trim()) return setError("Preencha os campos de senha.");
      if (next.length < 6) return setError("A nova senha deve ter no mínimo 6 caracteres.");
      if (next !== confirm.trim()) return setError("As senhas digitadas não coincidem.");
      void send(async () => {
        await resetPassword(address, code, next);
        toast.success("Senha redefinida com sucesso! Faça login com a nova senha.");
        onExit();
      });
    }
  }

  function back() {
    if (step === "email") return onExit();
    if (step === "code") {
      setCode("");
      return go("email");
    }
    setPassword("");
    setConfirm("");
    go("code");
  }

  return (
    <form onSubmit={submit} noValidate>
      {step === "email" && (
        <>
          <label htmlFor="rec-email" className={cn(labelClass, "mb-3")}>RECUPERAR SENHA</label>
          <LoginInput
            id="rec-email"
            icon={Mail}
            type="email"
            autoComplete="email"
            placeholder="Digite o seu e-mail cadastrado"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            className={cn(exists === true && "border-green-400/70", exists === false && "border-red-400/70")}
            suffix={
              checking ? <Loader2 className="size-5 animate-spin text-muted-foreground" />
              : exists === true ? <CircleCheck className="size-5 text-green-600" />
              : exists === false ? <CircleX className="size-5 text-red-500" />
              : undefined
            }
          />
          {exists === false && <p className="mt-2 text-center text-xs text-red-500">E-mail não encontrado no {appName}.</p>}
          {exists === true && <p className="mt-2 text-center text-xs text-green-600">E-mail encontrado! Clique em Enviar Código.</p>}
        </>
      )}

      {step === "code" && (
        <>
          <label htmlFor="rec-code" className={labelClass}>CÓDIGO DE VERIFICAÇÃO</label>
          <p className="mb-4 mt-1 text-center text-xs text-muted-foreground">Enviamos um código de 6 dígitos para {address}</p>
          <input
            id="rec-code"
            inputMode="numeric"
            autoComplete="one-time-code"
            maxLength={6}
            placeholder="000000"
            value={code}
            onChange={(e) => setCode(e.target.value.trim())}
            className={cn(boxClass, "text-center text-2xl font-bold tracking-[8px] placeholder:text-muted-foreground/50")}
          />
        </>
      )}

      {step === "password" && (
        <>
          <label htmlFor="rec-password" className={labelClass}>NOVA SENHA</label>
          <p className="mb-4 mt-1 text-center text-xs text-muted-foreground">Código verificado! Crie uma nova senha segura.</p>
          <PasswordInput
            id="rec-password"
            autoComplete="new-password"
            placeholder="Nova senha (mín. 6 caracteres)"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
          />
          <label htmlFor="rec-confirm" className={cn(labelClass, "mb-2 mt-4")}>CONFIRMAR NOVA SENHA</label>
          <PasswordInput
            id="rec-confirm"
            autoComplete="new-password"
            placeholder="Confirme a nova senha"
            value={confirm}
            onChange={(e) => setConfirm(e.target.value)}
          />
        </>
      )}

      <LoginError>{error}</LoginError>
      <LoginButton loading={busy}>
        {step === "email" ? "Enviar Código" : step === "code" ? "Verificar Código" : "Redefinir Senha"}
      </LoginButton>
      <button type="button" onClick={back} className="mt-4 w-full cursor-pointer py-2 text-sm text-muted-foreground hover:text-foreground">
        {step === "email" ? "Voltar ao Login" : "Voltar"}
      </button>
    </form>
  );
}
