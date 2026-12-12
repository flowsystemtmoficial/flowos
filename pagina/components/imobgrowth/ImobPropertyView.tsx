"use client";

import { useCallback, useEffect, useState, type CSSProperties, type FormEvent } from "react";
import {
  ArrowLeft,
  Bath,
  BedDouble,
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  Car,
  Expand,
  MapPin,
  MessageCircle,
  Ruler,
  Share2,
  ShieldCheck,
  X,
} from "lucide-react";
import {
  PURPOSE_LABEL,
  STATUS_LABEL,
  TYPE_LABEL,
  accentColor,
  formatBRL,
  priceLabel,
  sendImobLead,
  trackWhatsappClick,
  whatsappLink,
  type ImobProperty,
  type ImobTenant,
} from "@/lib/imobgrowth";
import { ImobHeader, WhatsappFab } from "./ImobCatalog";

type Props = { tenant: ImobTenant; property: ImobProperty; base: string; pageUrl: string };

export function ImobPropertyView({ tenant, property: p, base, pageUrl }: Props) {
  const [index, setIndex] = useState(0);
  const [open, setOpen] = useState(false);
  const [copied, setCopied] = useState(false);
  const photos = p.photoUrls;
  const message = `Olá! Tenho interesse no imóvel "${p.title}" (${priceLabel(p)}).\n${pageUrl}`;
  const wa = whatsappLink(tenant, message);
  const style = { "--imob-accent": accentColor(tenant) } as CSSProperties;
  const go = useCallback(
    (d: number) => setIndex((i) => (photos.length ? (i + d + photos.length) % photos.length : 0)),
    [photos.length],
  );
  const unavailable = p.status !== "available";
  const location = [p.address, p.neighborhood, p.city, p.state].filter(Boolean).join(", ");

  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") setOpen(false);
      if (e.key === "ArrowRight") go(1);
      if (e.key === "ArrowLeft") go(-1);
    };
    document.body.style.overflow = "hidden";
    window.addEventListener("keydown", onKey);
    return () => {
      document.body.style.overflow = "";
      window.removeEventListener("keydown", onKey);
    };
  }, [open, go]);

  async function share() {
    try {
      if (navigator.share) {
        await navigator.share({ title: p.title, text: `${p.title} — ${priceLabel(p)}`, url: pageUrl });
        return;
      }
      await navigator.clipboard.writeText(pageUrl);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    } catch {
      // usuário cancelou o compartilhamento
    }
  }

  const tiles = [
    p.areaM2 > 0 && { icon: <Ruler className="h-5 w-5" />, v: `${Math.round(p.areaM2)} m²`, l: "Área" },
    p.bedrooms > 0 && { icon: <BedDouble className="h-5 w-5" />, v: String(p.bedrooms), l: p.bedrooms > 1 ? "Quartos" : "Quarto" },
    p.bathrooms > 0 && { icon: <Bath className="h-5 w-5" />, v: String(p.bathrooms), l: p.bathrooms > 1 ? "Banheiros" : "Banheiro" },
    p.parkingSpots > 0 && { icon: <Car className="h-5 w-5" />, v: String(p.parkingSpots), l: p.parkingSpots > 1 ? "Vagas" : "Vaga" },
  ].filter(Boolean) as { icon: React.ReactNode; v: string; l: string }[];

  const facts = [
    ["Tipo", TYPE_LABEL[p.propertyType] || p.propertyType],
    ["Finalidade", PURPOSE_LABEL[p.purpose]],
    p.areaM2 > 0 && ["Área", `${Math.round(p.areaM2)} m²`],
    p.bedrooms > 0 && ["Quartos", String(p.bedrooms)],
    p.suites > 0 && ["Suítes", String(p.suites)],
    p.bathrooms > 0 && ["Banheiros", String(p.bathrooms)],
    p.parkingSpots > 0 && ["Vagas", String(p.parkingSpots)],
    p.condoFee > 0 && ["Condomínio", `${formatBRL(p.condoFee)}/mês`],
    p.iptu > 0 && ["IPTU", `${formatBRL(p.iptu)}/ano`],
  ].filter(Boolean) as [string, string][];

  const mosaic = photos.slice(1, 5);
  const card =
    "rounded-3xl bg-[#0f1626] p-6 shadow-[0_2px_20px_-8px_rgba(0,0,0,.6)] ring-1 ring-white/10";

  return (
    <div style={style} className="min-h-screen bg-[#070b14] font-[family-name:var(--font-manrope)] text-slate-100">
      <style>{`
        @keyframes imob-rise{from{opacity:0;transform:translateY(20px)}to{opacity:1;transform:none}}
        .imob-rise{animation:imob-rise .7s cubic-bezier(.2,.7,.2,1) both}
        @media (prefers-reduced-motion:reduce){.imob-rise{animation:none}}
      `}</style>
      <ImobHeader tenant={tenant} base={base} />

      <main className="mx-auto max-w-6xl px-4 pb-32 pt-4 lg:pb-16">
        <div className="mb-4 flex items-center justify-between">
          <a href={base || "/"} className="inline-flex items-center gap-1 text-sm font-semibold text-slate-300 hover:text-slate-100">
            <ArrowLeft className="h-4 w-4" /> Todos os imóveis
          </a>
          <button
            onClick={share}
            className="inline-flex items-center gap-1.5 rounded-full bg-white/5 px-4 py-2 text-sm font-semibold text-slate-100 ring-1 ring-white/10 transition hover:bg-white/10"
          >
            <Share2 className="h-4 w-4" /> {copied ? "Link copiado!" : "Compartilhar"}
          </button>
        </div>

        {/* GALERIA EM MOSAICO */}
        <div className="imob-rise relative">
          {photos.length ? (
            <div
              className={`grid gap-2 overflow-hidden rounded-3xl ${
                mosaic.length >= 2 ? "md:grid-cols-[2fr_1fr_1fr] md:grid-rows-2" : ""
              }`}
            >
              <button
                onClick={() => {
                  setIndex(0);
                  setOpen(true);
                }}
                aria-label="Ampliar foto principal"
                className={`group relative aspect-[4/3] overflow-hidden bg-slate-800 md:aspect-auto md:min-h-[440px] ${
                  mosaic.length >= 2 ? "md:row-span-2" : ""
                }`}
              >
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img
                  src={photos[0]}
                  alt={`${p.title} — foto 1`}
                  className={`h-full w-full object-cover transition duration-700 group-hover:scale-105 ${unavailable ? "grayscale-[.5]" : ""}`}
                />
              </button>
              {mosaic.length >= 2 &&
                mosaic.map((src, i) => (
                  <button
                    key={src + i}
                    onClick={() => {
                      setIndex(i + 1);
                      setOpen(true);
                    }}
                    aria-label={`Ampliar foto ${i + 2}`}
                    className="group relative hidden overflow-hidden bg-slate-800 md:block"
                  >
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img src={src} alt="" loading="lazy" className="h-full w-full object-cover transition duration-700 group-hover:scale-110" />
                  </button>
                ))}
            </div>
          ) : (
            <div className="flex aspect-[16/7] items-center justify-center rounded-3xl bg-gradient-to-br from-slate-800 to-slate-900 text-slate-400">
              Sem fotos
            </div>
          )}
          {photos.length > 0 && (
            <button
              onClick={() => {
                setIndex(0);
                setOpen(true);
              }}
              className="absolute bottom-4 right-4 inline-flex items-center gap-2 rounded-full bg-white/95 px-4 py-2 text-sm font-bold shadow-lg backdrop-blur transition hover:scale-105"
            >
              <Expand className="h-4 w-4" /> Ver {photos.length} {photos.length === 1 ? "foto" : "fotos"}
            </button>
          )}
          <div className="absolute left-4 top-4 flex gap-2">
            <span
              className="rounded-full px-3.5 py-1.5 text-xs font-extrabold uppercase tracking-wider text-white shadow"
              style={{ background: "var(--imob-accent)" }}
            >
              {PURPOSE_LABEL[p.purpose]}
            </span>
            {unavailable && (
              <span className="rounded-full bg-slate-900/85 px-3.5 py-1.5 text-xs font-bold uppercase text-white">
                {STATUS_LABEL[p.status] || p.status}
              </span>
            )}
          </div>
        </div>

        <div className="mt-8 grid gap-8 lg:grid-cols-[1.6fr_1fr]">
          <div className="space-y-6">
            <div className="imob-rise" style={{ animationDelay: ".08s" }}>
              <p className="text-xs font-bold uppercase tracking-[.16em] text-slate-400">
                {TYPE_LABEL[p.propertyType] || p.propertyType}
              </p>
              <h1 className="mt-2 text-3xl font-extrabold leading-tight tracking-tight sm:text-4xl">{p.title}</h1>
              {location && (
                <p className="mt-3 flex items-start gap-1.5 text-slate-400">
                  <MapPin className="mt-0.5 h-4 w-4 shrink-0" style={{ color: "var(--imob-accent)" }} />
                  {location}
                </p>
              )}
            </div>

            {tiles.length > 0 && (
              <div className="imob-rise grid grid-cols-2 gap-3 sm:grid-cols-4" style={{ animationDelay: ".14s" }}>
                {tiles.map((t) => (
                  <div key={t.l} className="rounded-2xl bg-[#0f1626] p-4 text-center ring-1 ring-white/10">
                    <span
                      className="mx-auto mb-2 flex h-10 w-10 items-center justify-center rounded-full text-white"
                      style={{ background: "var(--imob-accent)" }}
                    >
                      {t.icon}
                    </span>
                    <p className="text-xl font-extrabold">{t.v}</p>
                    <p className="text-xs uppercase tracking-wider text-slate-400">{t.l}</p>
                  </div>
                ))}
              </div>
            )}

            {p.description && (
              <section className={`${card} imob-rise`} style={{ animationDelay: ".2s" }}>
                <h2 className="mb-3 text-xl font-extrabold">Sobre este imóvel</h2>
                <p className="whitespace-pre-line leading-relaxed text-slate-300">{p.description}</p>
              </section>
            )}

            <section className={card}>
              <h2 className="mb-4 text-xl font-extrabold">Ficha do imóvel</h2>
              <dl className="divide-y divide-white/10 text-sm">
                {facts.map(([k, v]) => (
                  <div key={k} className="flex justify-between py-2.5">
                    <dt className="text-slate-400">{k}</dt>
                    <dd className="font-semibold">{v}</dd>
                  </div>
                ))}
              </dl>
            </section>
          </div>

          <aside className="space-y-5 lg:sticky lg:top-24 lg:self-start">
            <div className="relative overflow-hidden rounded-3xl bg-slate-950 p-6 text-white shadow-2xl ring-1 ring-white/10">
              <div
                className="absolute -right-10 -top-10 h-40 w-40 rounded-full opacity-40 blur-3xl"
                style={{ background: "var(--imob-accent)" }}
              />
              <p className="relative text-xs font-semibold uppercase tracking-[.16em] text-white/60">
                {p.purpose === "rent" ? "Aluguel" : "Valor"}
              </p>
              <p className="relative mt-1 text-4xl font-extrabold">{priceLabel(p)}</p>
              {(p.condoFee > 0 || p.iptu > 0) && (
                <p className="relative mt-1 text-sm text-white/60">
                  {[p.condoFee > 0 && `Cond. ${formatBRL(p.condoFee)}`, p.iptu > 0 && `IPTU ${formatBRL(p.iptu)}/ano`]
                    .filter(Boolean)
                    .join(" · ")}
                </p>
              )}
              {wa && (
                <a
                  href={wa}
                  target="_blank"
                  rel="noopener noreferrer"
                  onClick={() => trackWhatsappClick(tenant.slug, p.slug)}
                  className="relative mt-5 flex w-full items-center justify-center gap-2 rounded-xl bg-[#16A34A] py-3.5 font-bold text-white shadow-[0_10px_30px_-8px_rgba(22,163,74,.8)] transition hover:scale-[1.02] hover:brightness-110"
                >
                  <MessageCircle className="h-5 w-5" /> Chamar no WhatsApp
                </a>
              )}
              <div className="relative mt-5 flex items-center gap-3 border-t border-white/10 pt-4">
                {tenant.logoUrl ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img src={tenant.logoUrl} alt="" className="h-11 w-11 rounded-full object-cover ring-2 ring-white/20" />
                ) : (
                  <span
                    className="flex h-11 w-11 items-center justify-center rounded-full font-bold"
                    style={{ background: "var(--imob-accent)" }}
                  >
                    {tenant.name.charAt(0).toUpperCase()}
                  </span>
                )}
                <div className="min-w-0 text-sm">
                  <p className="truncate font-bold">{tenant.ownerName || tenant.name}</p>
                  {tenant.creci && (
                    <p className="flex items-center gap-1 text-xs text-white/60">
                      <ShieldCheck className="h-3.5 w-3.5" /> CRECI {tenant.creci}
                      {tenant.creciState ? `/${tenant.creciState}` : ""}
                    </p>
                  )}
                </div>
              </div>
            </div>

            <LeadForm tenant={tenant} property={p} />
          </aside>
        </div>
      </main>

      {/* BARRA FIXA MOBILE */}
      <div className="fixed inset-x-0 bottom-0 z-30 flex items-center gap-3 border-t border-white/10 bg-[#0b1020]/90 px-4 py-3 backdrop-blur-xl lg:hidden">
        <div className="min-w-0 flex-1">
          <p className="truncate text-lg font-extrabold leading-tight" style={{ color: "var(--imob-accent)" }}>
            {priceLabel(p)}
          </p>
          <p className="truncate text-xs text-slate-400">{p.title}</p>
        </div>
        {wa ? (
          <a
            href={wa}
            target="_blank"
            rel="noopener noreferrer"
            onClick={() => trackWhatsappClick(tenant.slug, p.slug)}
            className="inline-flex items-center gap-2 rounded-full bg-[#16A34A] px-5 py-3 text-sm font-bold text-white shadow-lg"
          >
            <MessageCircle className="h-4 w-4" /> WhatsApp
          </a>
        ) : (
          <a
            href="#interesse"
            className="rounded-full px-5 py-3 text-sm font-bold text-white"
            style={{ background: "var(--imob-accent)" }}
          >
            Tenho interesse
          </a>
        )}
      </div>
      <div className="hidden lg:block">
        <WhatsappFab tenant={tenant} message={message} propertySlug={p.slug} />
      </div>

      {/* LIGHTBOX */}
      {open && photos.length > 0 && (
        <div
          className="fixed inset-0 z-50 flex flex-col bg-slate-950/95 backdrop-blur-md"
          role="dialog"
          aria-modal="true"
          aria-label="Galeria de fotos"
          onClick={() => setOpen(false)}
        >
          <div className="flex items-center justify-between px-4 py-3 text-white" onClick={(e) => e.stopPropagation()}>
            <span className="text-sm font-semibold">
              {index + 1} / {photos.length}
            </span>
            <button
              onClick={() => setOpen(false)}
              aria-label="Fechar galeria"
              className="rounded-full bg-white/10 p-2 transition hover:bg-white/20"
            >
              <X className="h-5 w-5" />
            </button>
          </div>
          <div className="relative flex min-h-0 flex-1 items-center justify-center px-2 sm:px-14">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img
              src={photos[index]}
              alt={`${p.title} — foto ${index + 1}`}
              onClick={(e) => e.stopPropagation()}
              className="max-h-full max-w-full rounded-lg object-contain"
            />
            {photos.length > 1 && (
              <>
                <button
                  onClick={(e) => {
                    e.stopPropagation();
                    go(-1);
                  }}
                  aria-label="Foto anterior"
                  className="absolute left-2 rounded-full bg-white/15 p-3 text-white transition hover:bg-white/30 sm:left-4"
                >
                  <ChevronLeft className="h-6 w-6" />
                </button>
                <button
                  onClick={(e) => {
                    e.stopPropagation();
                    go(1);
                  }}
                  aria-label="Próxima foto"
                  className="absolute right-2 rounded-full bg-white/15 p-3 text-white transition hover:bg-white/30 sm:right-4"
                >
                  <ChevronRight className="h-6 w-6" />
                </button>
              </>
            )}
          </div>
          {photos.length > 1 && (
            <div className="flex gap-2 overflow-x-auto px-4 py-3" onClick={(e) => e.stopPropagation()}>
              {photos.map((src, i) => (
                <button
                  key={src + i}
                  onClick={() => setIndex(i)}
                  className={`h-16 w-20 shrink-0 overflow-hidden rounded-lg border-2 transition ${
                    i === index ? "border-[var(--imob-accent)]" : "border-transparent opacity-50 hover:opacity-100"
                  }`}
                >
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src={src} alt="" loading="lazy" className="h-full w-full object-cover" />
                </button>
              ))}
            </div>
          )}
        </div>
      )}
    </div>
  );
}

/** Formulário "Tenho interesse": vira lead no app do corretor. */
function LeadForm({ tenant, property }: { tenant: ImobTenant; property: ImobProperty }) {
  const [name, setName] = useState("");
  const [phone, setPhone] = useState("");
  const [msg, setMsg] = useState("");
  const [state, setState] = useState<"idle" | "sending" | "sent">("idle");
  const [error, setError] = useState<string | null>(null);

  async function submit(e: FormEvent) {
    e.preventDefault();
    if (!name.trim() || !phone.trim()) {
      setError("Informe seu nome e telefone.");
      return;
    }
    setState("sending");
    setError(null);
    const res = await sendImobLead(tenant.slug, {
      name: name.trim(),
      phone: phone.trim(),
      message: msg.trim() || `Tenho interesse no imóvel "${property.title}".`,
      propertySlug: property.slug,
    });
    if (res.ok) {
      setState("sent");
    } else {
      setState("idle");
      setError(res.error || "Não foi possível enviar.");
    }
  }

  if (state === "sent") {
    return (
      <div className="rounded-3xl border border-emerald-500/30 bg-emerald-500/10 p-6 text-emerald-200">
        <p className="flex items-center gap-2 font-bold">
          <CheckCircle2 className="h-5 w-5" /> Recebemos seu contato!
        </p>
        <p className="mt-1 text-sm">{tenant.ownerName || tenant.name} vai falar com você em breve.</p>
      </div>
    );
  }

  const input =
    "w-full rounded-xl border-0 bg-white/5 px-4 py-3 text-sm text-white ring-1 ring-white/10 outline-none transition placeholder:text-slate-500 focus:bg-white/10 focus:ring-2 focus:ring-[var(--imob-accent)]";
  return (
    <form onSubmit={submit} id="interesse" className="scroll-mt-24 space-y-3 rounded-3xl bg-[#0f1626] p-6 shadow-[0_2px_20px_-8px_rgba(0,0,0,.6)] ring-1 ring-white/10">
      <h2 className="text-lg font-extrabold">Quero receber mais informações</h2>
      <input className={input} placeholder="Seu nome" value={name} onChange={(e) => setName(e.target.value)} maxLength={160} />
      <input
        className={input}
        placeholder="WhatsApp com DDD"
        inputMode="tel"
        value={phone}
        onChange={(e) => setPhone(e.target.value)}
        maxLength={40}
      />
      <textarea
        className={input}
        placeholder="Mensagem (opcional)"
        rows={3}
        value={msg}
        onChange={(e) => setMsg(e.target.value)}
        maxLength={1000}
      />
      {error && <p className="text-sm font-semibold text-red-600">{error}</p>}
      <button
        type="submit"
        disabled={state === "sending"}
        className="w-full rounded-xl py-3.5 font-bold text-white shadow-lg transition hover:scale-[1.02] hover:brightness-110 disabled:opacity-60"
        style={{ background: "var(--imob-accent)" }}
      >
        {state === "sending" ? "Enviando..." : "Tenho interesse"}
      </button>
      <p className="text-center text-xs text-slate-400">Seus dados vão só para {tenant.name}.</p>
    </form>
  );
}
