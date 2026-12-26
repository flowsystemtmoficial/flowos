"use client";

// Contrato digital: o signatário lê, informa nome e CPF/CNPJ e confirma.
import { useEffect, useState, type CSSProperties, type FormEvent } from "react";
import { BadgeCheck, Clock, Printer } from "lucide-react";
import { accentColor, acceptImobContract, trackImobContractView, type ImobContract } from "@/lib/imobgrowth";

const when = (iso: string) =>
  new Date(iso).toLocaleString("pt-BR", { timeZone: "America/Sao_Paulo", dateStyle: "short", timeStyle: "short" });

const field =
  "w-full rounded-xl border border-white/15 bg-white/5 px-4 py-3 text-sm text-white outline-none placeholder:text-slate-500 focus:border-white/50";

export function ImobContractView({ initial, token }: { initial: ImobContract; token: string }) {
  const [data, setData] = useState(initial);
  const [name, setName] = useState("");
  const [document, setDocument] = useState("");
  const [accepted, setAccepted] = useState(false);
  const [sending, setSending] = useState(false);
  const [error, setError] = useState("");
  const { tenant, title, body, status, me, signers, hash } = data;

  useEffect(() => {
    if (new URLSearchParams(window.location.search).has("previa")) return;
    void trackImobContractView(tenant.slug, token);
  }, [tenant.slug, token]);

  async function confirm(event: FormEvent) {
    event.preventDefault();
    if (!accepted) return setError("Marque que leu e aceita o contrato.");
    setSending(true);
    setError("");
    const result = await acceptImobContract(tenant.slug, token, { name, document, accepted });
    setSending(false);
    if ("error" in result) return setError(result.error);
    setData(result.data);
  }

  return (
    <main
      style={{ "--imob-accent": accentColor(tenant) } as CSSProperties}
      className="min-h-screen bg-[#070b14] px-5 py-10 text-slate-200 print:bg-white print:p-0 print:text-black"
    >
      <div className="mx-auto max-w-3xl">
        <header className="flex items-center gap-3">
          {tenant.logoUrl && (
            // eslint-disable-next-line @next/next/no-img-element
            <img src={tenant.logoUrl} alt="" className="h-11 w-11 rounded-xl object-cover" />
          )}
          <div>
            <p className="font-bold text-white print:text-black">{tenant.name}</p>
            {tenant.creci && (
              <p className="text-xs text-slate-400 print:text-black">
                CRECI {tenant.creci}
                {tenant.creciState ? `-${tenant.creciState}` : ""}
              </p>
            )}
          </div>
        </header>

        <h1 className="mt-8 text-2xl font-extrabold text-white print:text-black">{title}</h1>

        {status === "canceled" && (
          <p className="mt-6 rounded-xl bg-rose-500/15 px-4 py-3 text-sm text-rose-200">
            Este contrato foi cancelado. Fale com a imobiliária.
          </p>
        )}

        {body && (
          <article className="mt-6 whitespace-pre-wrap rounded-2xl border border-white/10 bg-white/[0.03] p-5 text-sm leading-7 print:border-0 print:bg-white print:p-0">
            {body}
          </article>
        )}

        {status !== "canceled" && (
          <section className="mt-8">
            <h2 className="text-sm font-bold uppercase tracking-wide text-slate-400 print:text-black">Confirmações</h2>
            <ul className="mt-3 space-y-2 text-sm">
              {signers.map((s, i) => (
                <li key={i} className="flex items-center gap-2">
                  {s.acceptedAt ? (
                    <BadgeCheck className="h-4 w-4 shrink-0 text-emerald-400 print:text-black" />
                  ) : (
                    <Clock className="h-4 w-4 shrink-0 text-slate-500" />
                  )}
                  <span>
                    {s.role ? `${s.role}: ` : ""}
                    {s.name} — {s.acceptedAt ? `confirmou em ${when(s.acceptedAt)}` : "aguardando"}
                  </span>
                </li>
              ))}
            </ul>
            <p className="mt-3 break-all text-xs text-slate-500 print:text-black">Registro do texto: {hash}</p>
          </section>
        )}

        {me.acceptedAt ? (
          <div className="mt-8 rounded-2xl border border-emerald-500/30 bg-emerald-500/10 p-5 print:border-black print:bg-white">
            <p className="font-bold text-white print:text-black">Você confirmou em {when(me.acceptedAt)}.</p>
            <p className="mt-1 text-sm">
              {me.acceptedName} · {me.acceptedDocument}
            </p>
            <button
              type="button"
              onClick={() => window.print()}
              className="mt-4 inline-flex items-center gap-2 rounded-full bg-white px-5 py-2.5 text-sm font-bold text-slate-900 print:hidden"
            >
              <Printer className="h-4 w-4" /> Imprimir ou salvar em PDF
            </button>
          </div>
        ) : (
          status === "sent" && (
            <form onSubmit={confirm} className="mt-8 space-y-3 rounded-2xl border border-white/10 p-5 print:hidden">
              <p className="font-bold text-white">
                {me.name}, confirme o contrato{me.role ? ` como ${me.role.toLowerCase()}` : ""}
              </p>
              <input
                className={field}
                required
                autoComplete="name"
                placeholder="Nome completo"
                value={name}
                onChange={(e) => setName(e.target.value)}
              />
              <input
                className={field}
                required
                inputMode="numeric"
                placeholder="CPF ou CNPJ"
                value={document}
                onChange={(e) => setDocument(e.target.value)}
              />
              <label className="flex items-start gap-2 text-sm">
                <input type="checkbox" className="mt-1" checked={accepted} onChange={(e) => setAccepted(e.target.checked)} />
                <span>Li o contrato acima e aceito todos os seus termos.</span>
              </label>
              <p className="text-xs text-slate-400">
                Ao confirmar, registramos seu nome, CPF/CNPJ, data, hora, endereço IP e aparelho como prova do aceite.
              </p>
              {error && (
                <p role="alert" className="rounded-xl bg-rose-500/15 px-4 py-3 text-sm text-rose-200">
                  {error}
                </p>
              )}
              <button
                type="submit"
                disabled={sending}
                className="w-full rounded-full px-5 py-3 text-sm font-bold text-white disabled:opacity-60"
                style={{ background: "var(--imob-accent)" }}
              >
                {sending ? "Confirmando…" : "Confirmar contrato"}
              </button>
            </form>
          )
        )}
      </div>
    </main>
  );
}
