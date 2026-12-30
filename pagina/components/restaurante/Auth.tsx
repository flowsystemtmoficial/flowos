"use client";

// Entrar, recuperar a senha e trocar a senha do primeiro acesso.
import { useRouter } from "next/navigation";
import { useState, type ReactNode } from "react";
import { Btn, Card, Field, inputClass } from "@/components/imobgrowth/app/ui";
import { api } from "@/lib/restaurante/api";

function Frame({ title, subtitle, onSubmit, children }: {
  title: string; subtitle: string; onSubmit: () => Promise<void>; children: (busy: boolean) => ReactNode;
}) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      await onSubmit();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Não foi possível concluir.");
    }
    setBusy(false);
  }
  return (
    <main className="flex min-h-dvh items-center justify-center p-4">
      <Card className="w-full max-w-sm p-6">
        <p className="text-sm font-semibold text-primary">ChefGrowth</p>
        <h1 className="text-2xl font-bold">{title}</h1>
        <p className="mb-5 text-sm text-muted-foreground">{subtitle}</p>
        <form onSubmit={submit} className="space-y-3">
          {children(busy)}
          {error && <p className="text-sm text-red-500">{error}</p>}
        </form>
      </Card>
    </main>
  );
}

const linkClass = "w-full cursor-pointer text-center text-sm text-muted-foreground hover:text-foreground";

export function LoginScreen() {
  const router = useRouter();
  const [mode, setMode] = useState<"login" | "email" | "code">("login");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [code, setCode] = useState("");

  async function submit() {
    if (mode === "email") {
      await api.forgotPassword(email.trim().toLowerCase());
      setPassword("");
      setMode("code");
    } else if (mode === "code") {
      await api.resetPassword(email.trim().toLowerCase(), code.trim(), password);
      setPassword("");
      setMode("login");
    } else {
      const session = await api.login(email.trim().toLowerCase(), password);
      router.replace(session.needsPasswordChange ? "/restaurante/senha" : "/restaurante");
    }
  }

  return (
    <Frame
      key={mode}
      title={mode === "login" ? "Painel do restaurante" : "Recuperar senha"}
      subtitle={mode === "code" ? "Digite o código que chegou no seu e-mail." : mode === "email" ? "Enviamos um código para o seu e-mail." : "Entre com a conta de dono do restaurante."}
      onSubmit={submit}
    >
      {(busy) => (
        <>
          <Field label={mode === "login" ? "Usuário ou e-mail" : "E-mail"}>
            <input className={inputClass} required autoComplete="username" value={email} onChange={(e) => setEmail(e.target.value)} />
          </Field>
          {mode === "code" && (
            <Field label="Código"><input className={inputClass} required inputMode="numeric" value={code} onChange={(e) => setCode(e.target.value)} /></Field>
          )}
          {mode !== "email" && (
            <Field label={mode === "code" ? "Nova senha" : "Senha"}>
              <input className={inputClass} type="password" required minLength={mode === "code" ? 6 : undefined}
                autoComplete={mode === "code" ? "new-password" : "current-password"} value={password} onChange={(e) => setPassword(e.target.value)} />
            </Field>
          )}
          <Btn type="submit" loading={busy} className="w-full">
            {mode === "login" ? "Entrar" : mode === "email" ? "Enviar código" : "Salvar nova senha"}
          </Btn>
          <button type="button" className={linkClass} onClick={() => setMode(mode === "login" ? "email" : "login")}>
            {mode === "login" ? "Esqueci minha senha" : "Voltar"}
          </button>
        </>
      )}
    </Frame>
  );
}

export function PasswordScreen() {
  const router = useRouter();
  const [current, setCurrent] = useState("");
  const [next, setNext] = useState("");
  return (
    <Frame title="Crie sua senha" subtitle="É o primeiro acesso: troque a senha provisória."
      onSubmit={async () => {
        await api.changePassword(current, next);
        router.replace("/restaurante");
      }}>
      {(busy) => (
        <>
          <Field label="Senha atual"><input className={inputClass} type="password" required value={current} onChange={(e) => setCurrent(e.target.value)} /></Field>
          <Field label="Nova senha"><input className={inputClass} type="password" required minLength={6} value={next} onChange={(e) => setNext(e.target.value)} /></Field>
          <Btn type="submit" loading={busy} className="w-full">Salvar</Btn>
        </>
      )}
    </Frame>
  );
}
