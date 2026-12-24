"use client";

import { useEffect, useState, type FormEvent } from "react";
import { CheckCircle2 } from "lucide-react";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { sendImobSalesLead } from "@/lib/imobgrowth";
import { DEMO_HREF, IMOB_WHATSAPP, whatsappLink } from "./config";

const PROFILES = ["Corretor autônomo", "Imobiliária"];

const inputClass =
  "w-full rounded-xl border border-white/15 bg-white/[0.04] px-3 py-2.5 text-base text-white placeholder:text-white/35 focus:border-[#0EA5E9] focus:outline-none sm:text-sm";

/** Formulário de demonstração do site comercial. Abre em qualquer link com href="#demonstracao". */
export function DemoForm() {
  const [open, setOpen] = useState(false);
  const [profile, setProfile] = useState(PROFILES[0]);
  const [name, setName] = useState("");
  const [phone, setPhone] = useState("");
  const [error, setError] = useState("");
  const [status, setStatus] = useState<"idle" | "sending" | "sent">("idle");

  useEffect(() => {
    const onClick = (event: MouseEvent) => {
      const link = (event.target as Element | null)?.closest?.("a");
      if (link?.getAttribute("href") !== DEMO_HREF) return;
      event.preventDefault();
      setOpen(true);
    };
    // Link direto (imobgrowth.fgaos.com.br/#demonstracao) em anúncio ou bio.
    if (window.location.hash === DEMO_HREF) setOpen(true);
    document.addEventListener("click", onClick);
    return () => document.removeEventListener("click", onClick);
  }, []);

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
      message: `Perfil: ${profile}. Pediu uma demonstração pelo site (${window.location.pathname}).`,
    });
    if (!ok) {
      setStatus("idle");
      return setError("Não foi possível enviar. Tente de novo em instantes.");
    }
    setStatus("sent");
  }

  return (
    <Dialog open={open} onOpenChange={setOpen}>
      <DialogContent className="border-white/10 bg-[#0F1117] text-white sm:max-w-md">
        <DialogHeader>
          <DialogTitle className="text-xl font-extrabold">Ver uma demonstração</DialogTitle>
          <DialogDescription className="text-white/60">
            Deixe seu contato e mostramos o ImobGrowth funcionando com imóveis de verdade.
          </DialogDescription>
        </DialogHeader>
        {status === "sent" ? (
          <div className="space-y-4 py-2 text-center" role="status">
            <CheckCircle2 className="mx-auto h-10 w-10 text-[#4ADE80]" />
            <p className="text-white/80">Recebemos seu contato. Vamos chamar você no WhatsApp.</p>
            {IMOB_WHATSAPP && (
              <a
                href={whatsappLink(`Olá! Sou ${name.trim()} (${profile}) e pedi uma demonstração do ImobGrowth.`)}
                target="_blank"
                rel="noopener noreferrer"
                className="inline-flex rounded-full bg-[#25D366] px-5 py-2.5 text-sm font-semibold text-white hover:bg-[#1FBE5A]"
              >
                Falar agora
              </a>
            )}
          </div>
        ) : (
          <form onSubmit={submit} noValidate className="space-y-3">
            <div className="grid grid-cols-2 gap-2" role="radiogroup" aria-label="Seu perfil">
              {PROFILES.map((p) => (
                <button
                  key={p}
                  type="button"
                  role="radio"
                  aria-checked={profile === p}
                  onClick={() => setProfile(p)}
                  className={`rounded-xl border px-3 py-2.5 text-sm font-semibold transition-colors ${
                    profile === p ? "border-[#0EA5E9] bg-[#0EA5E9]/15 text-white" : "border-white/15 text-white/60 hover:text-white"
                  }`}
                >
                  {p}
                </button>
              ))}
            </div>
            <input value={name} onChange={(e) => setName(e.target.value)} placeholder="Seu nome" aria-label="Seu nome" autoComplete="name" maxLength={160} className={inputClass} />
            <input value={phone} onChange={(e) => setPhone(e.target.value)} placeholder="WhatsApp com DDD" aria-label="WhatsApp com DDD" type="tel" inputMode="tel" autoComplete="tel" maxLength={20} className={inputClass} />
            {error && <p className="text-xs text-red-400">{error}</p>}
            <button
              type="submit"
              disabled={status === "sending"}
              className="w-full rounded-full bg-[#0EA5E9] px-4 py-3 text-sm font-semibold text-white hover:bg-[#38BDF8] disabled:opacity-60"
            >
              {status === "sending" ? "Enviando…" : "Quero a demonstração"}
            </button>
            <p className="text-center text-[11px] text-white/40">Ao enviar, você concorda que o ImobGrowth entre em contato.</p>
          </form>
        )}
      </DialogContent>
    </Dialog>
  );
}
