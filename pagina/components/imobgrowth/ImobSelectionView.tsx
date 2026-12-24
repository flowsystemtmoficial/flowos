"use client";

// Página do cliente: os imóveis que o corretor separou, com a resposta em um toque.
import { useEffect, useState, type CSSProperties } from "react";
import { CalendarCheck, Heart, Info, MessageCircle, ThumbsDown } from "lucide-react";
import {
  accentColor,
  sendSelectionReaction,
  trackSelectionView,
  whatsappLink,
  type ImobReaction,
  type ImobSelection,
} from "@/lib/imobgrowth";
import { PropertyCard } from "./ImobCatalog";

const REACTIONS: { value: ImobReaction; label: string; icon: typeof Heart }[] = [
  { value: "interest", label: "Gostei", icon: Heart },
  { value: "visit", label: "Quero visitar", icon: CalendarCheck },
  { value: "info", label: "Mais informações", icon: Info },
  { value: "discard", label: "Não faz sentido", icon: ThumbsDown },
];

export function ImobSelectionView({ data, token, base }: { data: ImobSelection; token: string; base: string }) {
  const { tenant, firstName, message, items } = data;
  const [reactions, setReactions] = useState<Record<string, ImobReaction | null>>(() =>
    Object.fromEntries(items.map((i) => [i.property.id, i.reaction])),
  );
  const [error, setError] = useState("");

  useEffect(() => {
    // O corretor confere a página com ?previa=1 sem contar como abertura do cliente.
    if (new URLSearchParams(window.location.search).has("previa")) return;
    void trackSelectionView(tenant.slug, token);
  }, [tenant.slug, token]);

  async function react(id: string, value: ImobReaction) {
    const before = reactions[id] ?? null;
    const next = before === value ? null : value;
    setError("");
    setReactions((r) => ({ ...r, [id]: next }));
    if (await sendSelectionReaction(tenant.slug, token, id, next)) return;
    setReactions((r) => ({ ...r, [id]: before }));
    setError("Não foi possível enviar sua resposta. Tente de novo.");
  }

  const whatsapp = whatsappLink(tenant, "Olá! Estou vendo os imóveis que você separou para mim.");

  return (
    <main
      style={{ "--imob-accent": accentColor(tenant) } as CSSProperties}
      className="min-h-screen bg-[#070b14] px-5 py-10 text-slate-200"
    >
      <div className="mx-auto max-w-6xl">
        <header className="flex items-center gap-3">
          {tenant.logoUrl && (
            // eslint-disable-next-line @next/next/no-img-element
            <img src={tenant.logoUrl} alt="" className="h-11 w-11 rounded-xl object-cover" />
          )}
          <div>
            <p className="font-bold text-white">{tenant.name}</p>
            {tenant.creci && (
              <p className="text-xs text-slate-400">
                CRECI {tenant.creci}
                {tenant.creciState ? `-${tenant.creciState}` : ""}
              </p>
            )}
          </div>
        </header>

        <h1 className="mt-8 text-3xl font-extrabold text-white">
          {firstName ? `${firstName}, separamos estes imóveis para você` : "Separamos estes imóveis para você"}
        </h1>
        {message && <p className="mt-3 max-w-2xl whitespace-pre-line text-slate-300">{message}</p>}
        <p className="mt-3 text-sm text-slate-400">
          Toque em uma resposta em cada imóvel: ela chega direto para quem está atendendo você.
        </p>
        {error && (
          <p role="alert" className="mt-4 rounded-xl bg-rose-500/15 px-4 py-3 text-sm text-rose-200">
            {error}
          </p>
        )}

        {items.length === 0 && (
          <p className="mt-10 text-slate-400">Os imóveis desta seleção não estão mais disponíveis.</p>
        )}
        <div className="mt-8 grid gap-8 sm:grid-cols-2 lg:grid-cols-3">
          {items.map(({ property }, index) => (
            <div key={property.id} className="flex flex-col">
              <PropertyCard p={property} tenant={tenant} base={base} index={index} />
              <div className="mt-3 grid grid-cols-2 gap-2">
                {REACTIONS.map(({ value, label, icon: Icon }) => {
                  const on = reactions[property.id] === value;
                  return (
                    <button
                      key={value}
                      type="button"
                      aria-pressed={on}
                      onClick={() => void react(property.id, value)}
                      className={`flex items-center justify-center gap-1.5 rounded-full border px-3 py-2 text-xs font-bold transition ${
                        on ? "border-transparent text-white" : "border-white/15 text-slate-300 hover:border-white/40"
                      }`}
                      style={on ? { background: value === "discard" ? "#475569" : "var(--imob-accent)" } : undefined}
                    >
                      <Icon className="h-3.5 w-3.5" /> {label}
                    </button>
                  );
                })}
              </div>
            </div>
          ))}
        </div>

        <footer className="mt-12 flex flex-wrap items-center justify-between gap-4 border-t border-white/10 pt-6 text-sm">
          <a href={`${base}/privacidade`} className="text-slate-400 underline">
            Privacidade
          </a>
          {whatsapp && (
            <a
              href={whatsapp}
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center gap-2 rounded-full bg-emerald-600 px-5 py-2.5 font-bold text-white"
            >
              <MessageCircle className="h-4 w-4" /> Falar no WhatsApp
            </a>
          )}
        </footer>
      </div>
    </main>
  );
}
