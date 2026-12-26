"use client";

import { useState, type FormEvent } from "react";
import { CheckCircle2 } from "lucide-react";
import { sendImobSalesLead } from "@/lib/imobgrowth";

const inputClass =
  "w-full rounded-xl border border-white/15 bg-white/[0.04] px-3 py-3 text-base text-white placeholder:text-white/35 focus:border-[#0EA5E9] focus:outline-none";

/** Formulário do link de indicação: o contato vai para o funil com o código de quem indicou. */
export function ReferralForm({ code }: { code: string }) {
  const [name, setName] = useState("");
  const [phone, setPhone] = useState("");
  const [error, setError] = useState("");
  const [status, setStatus] = useState<"idle" | "sending" | "sent">("idle");

  async function submit(event: FormEvent) {
    event.preventDefault();
    const digits = phone.replace(/\D/g, "");
    if (!name.trim()) return setError("Informe seu nome.");
    if (digits.length < 10 || digits.length > 13) return setError("Informe um WhatsApp com DDD.");
    setError("");
    setStatus("sending");
    const ok = await sendImobSalesLead({
      name: name.trim(),
      phone: phone.trim(),
      message: "Chegou por um link de indicação.",
      ref: code,
    });
    if (!ok) {
      setStatus("idle");
      return setError("Não foi possível enviar. Tente de novo em instantes.");
    }
    setStatus("sent");
  }

  return (
    <main className="flex min-h-screen items-center justify-center bg-[#070A14] px-4 py-10 text-white">
      <div className="w-full max-w-md rounded-2xl border border-white/10 bg-[#0F1117] p-6">
        {status === "sent" ? (
          <div className="space-y-3 text-center" role="status">
            <CheckCircle2 className="mx-auto h-10 w-10 text-[#4ADE80]" />
            <p className="text-white/80">Recebemos seu contato. Vamos chamar você no WhatsApp.</p>
          </div>
        ) : (
          <form onSubmit={submit} noValidate className="space-y-3">
            <h1 className="text-2xl font-extrabold">Você foi indicado ao ImobGrowth</h1>
            <p className="text-white/60">
              Seus imóveis com a sua marca, num link só para mandar no WhatsApp. Deixe seu contato e mostramos funcionando.
            </p>
            <input value={name} onChange={(e) => setName(e.target.value)} placeholder="Seu nome" aria-label="Seu nome" autoComplete="name" maxLength={160} className={inputClass} />
            <input value={phone} onChange={(e) => setPhone(e.target.value)} placeholder="WhatsApp com DDD" aria-label="WhatsApp com DDD" type="tel" inputMode="tel" autoComplete="tel" maxLength={20} className={inputClass} />
            {error && <p className="text-xs text-red-400">{error}</p>}
            <button type="submit" disabled={status === "sending"} className="w-full rounded-full bg-[#0EA5E9] px-4 py-3 text-sm font-semibold text-white hover:bg-[#38BDF8] disabled:opacity-60">
              {status === "sending" ? "Enviando…" : "Quero ver"}
            </button>
            <p className="text-center text-[11px] text-white/40">
              Ao enviar, você concorda que o ImobGrowth entre em contato. Quem indicou vê seu primeiro nome e se você virou cliente.
            </p>
          </form>
        )}
      </div>
    </main>
  );
}
