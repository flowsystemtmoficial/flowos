"use client";

import { useState, type FormEvent } from "react";
import { formatBRL, sendImobLead, type ImobProperty, type ImobTenant } from "@/lib/imobgrowth";
import { useFormFunnel } from "./useFormFunnel";

const BOX = "rounded-2xl border border-white/10 bg-[#0f1626] p-5 sm:p-6";
const INPUT =
  "w-full rounded-lg border border-white/15 bg-white/5 px-4 py-3 text-sm text-white outline-none placeholder:text-slate-500 focus:border-[var(--imob-accent)]";

/** Mapa da região (bairro e cidade). Só carrega o Google quando a pessoa pede. */
export function RegionMap({ property: p }: { property: ImobProperty }) {
  const [show, setShow] = useState(false);
  const region = [p.neighborhood, p.city, p.state].filter(Boolean).join(", ");
  if (!p.city) return null;
  return (
    <section className={BOX}>
      <h2 className="mb-3 text-lg font-extrabold">Localização aproximada</h2>
      {show ? (
        <iframe
          title={`Mapa de ${region}`}
          src={`https://www.google.com/maps?q=${encodeURIComponent(region)}&output=embed`}
          className="h-72 w-full rounded-xl border-0"
          loading="lazy"
          referrerPolicy="no-referrer-when-downgrade"
        />
      ) : (
        <button
          type="button"
          onClick={() => setShow(true)}
          className="w-full rounded-xl border border-white/15 py-10 text-sm font-semibold text-slate-200 hover:border-white/40"
        >
          Ver {region} no mapa
        </button>
      )}
    </section>
  );
}

/** Parcela do financiamento pelas tabelas Price (fixa) e SAC (decrescente). */
export function financing(price: number, entry: number, years: number, annualRate: number) {
  const principal = Math.max(0, price - entry);
  const months = Math.round(years * 12);
  if (!principal || months <= 0) return null;
  const rate = Math.pow(1 + annualRate / 100, 1 / 12) - 1;
  const fixed = rate ? (principal * rate) / (1 - Math.pow(1 + rate, -months)) : principal / months;
  return {
    principal,
    price: fixed,
    sacFirst: principal / months + principal * rate,
    sacLast: (principal / months) * (1 + rate),
  };
}

export function FinanceSimulator({ price }: { price: number }) {
  const [entry, setEntry] = useState(String(Math.round(price * 0.2)));
  const [years, setYears] = useState("30");
  const [rate, setRate] = useState("11");
  const num = (v: string) => Number(v.replace(",", ".")) || 0;
  const result = financing(price, num(entry), Math.min(35, num(years)), num(rate));

  const field = (label: string, value: string, set: (v: string) => void) => (
    <label className="block text-xs text-slate-400">
      {label}
      <input className={`${INPUT} mt-1`} inputMode="decimal" value={value} onChange={(e) => set(e.target.value)} />
    </label>
  );

  return (
    <section className={BOX}>
      <h2 className="mb-3 text-lg font-extrabold">Simule o financiamento</h2>
      <div className="grid gap-3 sm:grid-cols-3">
        {field("Entrada (R$)", entry, setEntry)}
        {field("Prazo (anos, até 35)", years, setYears)}
        {field("Juros ao ano (%)", rate, setRate)}
      </div>
      {result ? (
        <dl className="mt-4 grid gap-4 sm:grid-cols-3">
          <div>
            <dt className="text-xs text-slate-400">Valor financiado</dt>
            <dd className="font-extrabold">{formatBRL(result.principal)}</dd>
          </div>
          <div>
            <dt className="text-xs text-slate-400">Parcela fixa (Price)</dt>
            <dd className="font-extrabold">{formatBRL(result.price)}</dd>
          </div>
          <div>
            <dt className="text-xs text-slate-400">SAC: primeira → última</dt>
            <dd className="font-extrabold">
              {formatBRL(result.sacFirst)} → {formatBRL(result.sacLast)}
            </dd>
          </div>
        </dl>
      ) : (
        <p className="mt-4 text-sm text-slate-400">Informe uma entrada menor que o valor do imóvel.</p>
      )}
      <p className="mt-3 text-xs text-slate-500">
        Estimativa sem seguros, taxas e correção. A taxa e a aprovação dependem do banco.
      </p>
    </section>
  );
}

/** Captação nas páginas de lançamento: vira lead no app do corretor. */
export function LaunchLeadForm({ tenant, title, base }: { tenant: ImobTenant; title: string; base: string }) {
  const [name, setName] = useState("");
  const [phone, setPhone] = useState("");
  const [consent, setConsent] = useState(false);
  const [state, setState] = useState<"idle" | "sending" | "sent">("idle");
  const [error, setError] = useState<string | null>(null);
  const funnel = useFormFunnel(tenant.slug);

  async function submit(e: FormEvent) {
    e.preventDefault();
    if (!name.trim() || !phone.trim()) return setError("Informe seu nome e telefone.");
    if (!consent) return setError("Marque o aceite da política de privacidade.");
    setState("sending");
    setError(null);
    const res = await sendImobLead(tenant.slug, {
      name: name.trim(),
      phone: phone.trim(),
      message: `Tenho interesse no lançamento "${title}".`,
      consent,
    });
    if (res.ok) return setState("sent");
    setState("idle");
    setError(res.error || "Não foi possível enviar.");
  }

  if (state === "sent") {
    return <p className={`${BOX} font-bold text-emerald-300`}>Recebemos seu contato! {tenant.name} vai falar com você.</p>;
  }
  return (
    <form ref={funnel.ref} onFocus={funnel.onFocus} onSubmit={submit} className={`${BOX} space-y-3`}>
      <h2 className="text-lg font-extrabold">Quero saber mais</h2>
      <input className={INPUT} placeholder="Seu nome" value={name} onChange={(e) => setName(e.target.value)} maxLength={160} />
      <input className={INPUT} placeholder="Telefone com DDD" inputMode="tel" value={phone} onChange={(e) => setPhone(e.target.value)} maxLength={40} />
      <label className="flex items-start gap-2 text-xs text-slate-300">
        <input type="checkbox" className="mt-0.5" checked={consent} onChange={(e) => setConsent(e.target.checked)} />
        <span>
          Concordo em ser contatado e com a{" "}
          <a href={`${base}/privacidade`} target="_blank" rel="noreferrer" className="underline">
            política de privacidade
          </a>
          .
        </span>
      </label>
      {error && <p className="text-sm font-semibold text-red-500">{error}</p>}
      <button
        type="submit"
        disabled={state === "sending"}
        className="w-full rounded-full py-3 font-bold text-white disabled:opacity-60"
        style={{ background: "var(--imob-accent)" }}
      >
        {state === "sending" ? "Enviando..." : "Enviar"}
      </button>
    </form>
  );
}
