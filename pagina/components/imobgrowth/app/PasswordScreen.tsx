"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import { toast } from "sonner";
import { changePassword } from "@/lib/imob-app/api";
import { Btn, Card, Field, inputClass } from "./ui";

export default function PasswordScreen() {
  return <ChangePassword home="/painel" />;
}

export function ChangePassword({ home }: { home: string }) {
  const router = useRouter();
  const [current, setCurrent] = useState("");
  const [next, setNext] = useState("");
  const [confirm, setConfirm] = useState("");
  const [busy, setBusy] = useState(false);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    if (next !== confirm) return void toast.error("As senhas não conferem.");
    setBusy(true);
    try {
      await changePassword(current, next);
      toast.success("Senha alterada");
      router.replace(home);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Erro ao alterar a senha.");
      setBusy(false);
    }
  }

  return (
    <main className="flex min-h-screen items-center justify-center p-4">
      <Card className="w-full max-w-sm space-y-4 p-6">
        <h1 className="text-xl font-bold">Criar nova senha</h1>
        <form onSubmit={submit} className="space-y-3">
          <Field label="Senha atual">
            <input className={inputClass} type="password" value={current} onChange={(e) => setCurrent(e.target.value)} required />
          </Field>
          <Field label="Nova senha (mínimo 6 caracteres)">
            <input className={inputClass} type="password" minLength={6} value={next} onChange={(e) => setNext(e.target.value)} required />
          </Field>
          <Field label="Repita a nova senha">
            <input className={inputClass} type="password" value={confirm} onChange={(e) => setConfirm(e.target.value)} required />
          </Field>
          <Btn type="submit" loading={busy} className="w-full">Salvar senha</Btn>
          <Btn variant="ghost" className="w-full" onClick={() => router.back()}>Voltar</Btn>
        </form>
      </Card>
    </main>
  );
}
