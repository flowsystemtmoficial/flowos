"use client";

import { useCallback, useEffect, useState, type CSSProperties, type FormEvent } from "react";
import {
  Bath,
  BedDouble,
  Camera,
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  Car,
  MapPin,
  MessageCircle,
  Ruler,
  Share2,
  ShieldCheck,
  X,
} from "lucide-react";
import {
  AMENITY_LABEL,
  PURPOSE_LABEL,
  STATUS_LABEL,
  TYPE_LABEL,
  accentColor,
  captureTracking,
  formatBRL,
  freshnessBadge,
  priceLabel,
  sendImobLead,
  trackVisit,
  trackWhatsappClick,
  whatsappLink,
  type ImobProperty,
  type ImobTenant,
} from "@/lib/imobgrowth";
import { ImobHeader, PropertyCard, WhatsappFab } from "./ImobCatalog";
import { FinanceSimulator, RegionMap } from "./ImobExtras";
import { FavoriteButton } from "./ImobFavorites";
import { useFormFunnel } from "./useFormFunnel";

type Props = {
  tenant: ImobTenant;
  property: ImobProperty;
  base: string;
  pageUrl: string;
  similar?: ImobProperty[];
};

const BOX = "rounded-2xl border border-white/10 bg-[#0f1626] p-5 sm:p-6";

export function ImobPropertyView({ tenant, property: p, base, pageUrl, similar = [] }: Props) {
  useEffect(() => {
    captureTracking();
    trackVisit(tenant.slug, p.slug);
  }, [tenant.slug, p.slug]);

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
  const badge = freshnessBadge(p);
  const location = [p.address, p.neighborhood, p.city, p.state].filter(Boolean).join(", ");
  const typeLabel = TYPE_LABEL[p.propertyType] || p.propertyType;
  const root = base || "/";
  const openAt = (i: number) => {
    setIndex(i);
    setOpen(true);
  };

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

  const values = [
    [PURPOSE_LABEL[p.purpose], priceLabel(p)],
    p.condoFee > 0 && ["Condomínio", `${formatBRL(p.condoFee)}/mês`],
    p.iptu > 0 && ["IPTU", `${formatBRL(p.iptu)}/ano`],
    p.condoFee + p.iptu / 12 > 0 &&
      p.price > 0 &&
      p.purpose === "rent" && ["Total estimado", `${formatBRL(p.price + p.condoFee + p.iptu / 12)}/mês`],
  ].filter(Boolean) as [string, string][];

  const facts = [
    ["Tipo", typeLabel],
    ["Finalidade", PURPOSE_LABEL[p.purpose]],
    p.areaM2 > 0 && ["Área", `${Math.round(p.areaM2)} m²`],
    p.bedrooms > 0 && ["Quartos", String(p.bedrooms)],
    p.suites > 0 && ["Suítes", String(p.suites)],
    p.bathrooms > 0 && ["Banheiros", String(p.bathrooms)],
    p.parkingSpots > 0 && ["Vagas", String(p.parkingSpots)],
  ].filter(Boolean) as [string, string][];

  const side = photos.slice(1, 4);

  return (
    <div style={style} className="min-h-screen bg-[#070b14] font-[family-name:var(--font-manrope)] text-slate-100">
      <style>{`
        @keyframes imob-rise{from{opacity:0;transform:translateY(20px)}to{opacity:1;transform:none}}
        .imob-rise,.imob-card{animation:imob-rise .7s cubic-bezier(.2,.7,.2,1) both}
        .imob-noscroll{scrollbar-width:none}.imob-noscroll::-webkit-scrollbar{display:none}
        @media (prefers-reduced-motion:reduce){.imob-rise,.imob-card{animation:none}}
      `}</style>
      <ImobHeader tenant={tenant} base={base} />

      {/* GALERIA */}
      <div className="relative mx-auto max-w-7xl px-0 sm:px-4 sm:pt-4">
        {photos.length ? (
          <div className="flex h-[260px] gap-1.5 overflow-hidden sm:h-[380px] sm:rounded-2xl lg:h-[440px]">
            <button
              type="button"
              onClick={() => openAt(0)}
              aria-label="Ampliar foto principal"
              className="group relative min-w-0 flex-[2] overflow-hidden bg-slate-800"
            >
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img
                src={photos[0]}
                alt={`${p.title} — foto 1`}
                className={`h-full w-full object-cover transition duration-700 group-hover:scale-105 ${unavailable ? "grayscale-[.5]" : ""}`}
              />
            </button>
            {side.map((src, i) => (
              <button
                key={src + i}
                type="button"
                onClick={() => openAt(i + 1)}
                aria-label={`Ampliar foto ${i + 2}`}
                className="group relative hidden min-w-0 flex-1 overflow-hidden bg-slate-800 md:block"
              >
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src={src} alt="" loading="lazy" className="h-full w-full object-cover transition duration-700 group-hover:scale-105" />
              </button>
            ))}
          </div>
        ) : (
          <div className="flex h-[260px] items-center justify-center bg-slate-800 text-slate-400 sm:rounded-2xl">Sem fotos</div>
        )}
        {photos.length > 0 && (
          <div className="absolute bottom-4 left-4 flex gap-2 sm:bottom-8 sm:left-8">
            <button
              type="button"
              onClick={() => openAt(0)}
              className="inline-flex items-center gap-2 rounded-full bg-white px-4 py-2 text-sm font-bold text-slate-900 shadow-lg ring-1 ring-white/15"
            >
              <Camera className="h-4 w-4" /> {photos.length} {photos.length === 1 ? "foto" : "fotos"}
            </button>
          </div>
        )}
        {unavailable && (
          <span className="absolute right-4 top-4 rounded-md bg-slate-900/90 px-3 py-1.5 text-xs font-bold uppercase text-white sm:right-8 sm:top-8">
            {STATUS_LABEL[p.status] || p.status}
          </span>
        )}
      </div>

      <main className="mx-auto max-w-7xl px-4 pb-32 pt-4 lg:pb-16">
        <div className="mb-4 flex items-center justify-between gap-3">
          <nav className="min-w-0 truncate text-xs text-slate-400" aria-label="Navegação">
            <a href={root} className="hover:underline">
              Início
            </a>{" "}
            ›{" "}
            <a href={`${root}?finalidade=${p.purpose}#imoveis`} className="hover:underline">
              {p.purpose === "rent" ? "Alugar" : p.purpose === "season" ? "Temporada" : "Comprar"}
            </a>{" "}
            › <span>{typeLabel}</span>
          </nav>
          <div className="flex shrink-0 gap-2">
            <FavoriteButton
              tenant={tenant.slug}
              id={p.id}
              label
              className="inline-flex items-center gap-1.5 rounded-full border border-white/15 px-4 py-2 text-sm font-semibold text-slate-200 transition hover:border-white/40"
            />
            <button
              type="button"
              onClick={share}
              className="inline-flex items-center gap-1.5 rounded-full border border-white/15 px-4 py-2 text-sm font-semibold text-slate-200 transition hover:border-white/40"
            >
              <Share2 className="h-4 w-4" /> {copied ? "Link copiado!" : "Compartilhar"}
            </button>
          </div>
        </div>

        <div className="grid gap-8 lg:grid-cols-[1.7fr_1fr]">
          <div className="space-y-6">
            {/* TÍTULO */}
            <section className={BOX}>
              {badge && (
                <span className="mb-2 inline-block rounded-md bg-emerald-500 px-2 py-1 text-xs font-extrabold text-white">{badge}</span>
              )}
              <h1 className="text-2xl font-extrabold leading-tight sm:text-3xl">{p.title}</h1>
              {location && (
                <p className="mt-2 flex items-start gap-1.5 text-sm text-slate-300">
                  <MapPin className="mt-0.5 h-4 w-4 shrink-0" style={{ color: "var(--imob-accent)" }} />
                  {location}
                </p>
              )}
              {tiles.length > 0 && (
                <div className="mt-5 flex flex-wrap gap-x-8 gap-y-3 border-t border-white/10 pt-5">
                  {tiles.map((t) => (
                    <div key={t.l} className="flex items-center gap-2.5 text-slate-200">
                      <span style={{ color: "var(--imob-accent)" }}>{t.icon}</span>
                      <span>
                        <span className="block text-base font-extrabold leading-tight text-slate-100">{t.v}</span>
                        <span className="text-xs text-slate-400">{t.l}</span>
                      </span>
                    </div>
                  ))}
                </div>
              )}
            </section>

            {/* VALORES */}
            <section className={BOX}>
              <h2 className="mb-3 text-lg font-extrabold">Valores</h2>
              <dl className="grid grid-cols-2 gap-4 sm:grid-cols-4">
                {values.map(([k, v], i) => (
                  <div key={k}>
                    <dt className="text-xs text-slate-400">{k}</dt>
                    <dd className={`font-extrabold ${i === 0 ? "text-xl" : "text-base"}`} style={i === 0 ? { color: "var(--imob-accent)" } : undefined}>
                      {v}
                    </dd>
                  </div>
                ))}
              </dl>
            </section>

            {/* CARACTERÍSTICAS */}
            <section className={BOX}>
              <h2 className="mb-3 text-lg font-extrabold">Características</h2>
              <ul className="grid gap-x-8 gap-y-2 text-sm sm:grid-cols-2">
                {facts.map(([k, v]) => (
                  <li key={k} className="flex justify-between border-b border-white/10 py-2">
                    <span className="text-slate-400">{k}</span>
                    <span className="font-semibold text-slate-100">{v}</span>
                  </li>
                ))}
              </ul>
              {!!p.amenities?.length && (
                <ul className="mt-4 flex flex-wrap gap-2">
                  {p.amenities.map((a) => (
                    <li key={a} className="rounded-full border border-white/15 px-3 py-1 text-xs font-semibold text-slate-200">
                      {AMENITY_LABEL[a] || a}
                    </li>
                  ))}
                </ul>
              )}
            </section>

            {/* DESCRIÇÃO */}
            {p.description && (
              <section className={BOX}>
                <h2 className="mb-3 text-lg font-extrabold">Sobre este imóvel</h2>
                <p className="whitespace-pre-line text-sm leading-relaxed text-slate-200">{p.description}</p>
              </section>
            )}

            {p.purpose === "sale" && p.price > 0 && !unavailable && <FinanceSimulator price={p.price} />}
            <RegionMap property={p} />

            {/* SEGURANÇA */}
            <section className={BOX}>
              <h2 className="mb-3 flex items-center gap-2 text-lg font-extrabold">
                <ShieldCheck className="h-5 w-5" style={{ color: "var(--imob-accent)" }} /> Segurança em primeiro lugar
              </h2>
              <ul className="list-disc space-y-1 pl-5 text-sm text-slate-300">
                <li>Nunca faça pagamentos antes de visitar o imóvel e conferir a documentação.</li>
                <li>Não compartilhe dados pessoais ou bancários por mensagem.</li>
                <li>Em caso de dúvida, fale diretamente com o corretor responsável.</li>
              </ul>
            </section>
          </div>

          {/* CONTATO */}
          <aside className="space-y-4 lg:sticky lg:top-24 lg:self-start">
            <div className={BOX}>
              <div className="flex items-center gap-3">
                {tenant.logoUrl ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img src={tenant.logoUrl} alt="" className="h-12 w-12 rounded-full object-cover ring-1 ring-white/15" />
                ) : (
                  <span
                    className="flex h-12 w-12 items-center justify-center rounded-full font-bold text-white"
                    style={{ background: "var(--imob-accent)" }}
                  >
                    {tenant.name.charAt(0).toUpperCase()}
                  </span>
                )}
                <div className="min-w-0 text-sm">
                  <p className="truncate font-bold">{tenant.ownerName || tenant.name}</p>
                  {tenant.creci && (
                    <p className="text-xs text-slate-400">
                      CRECI {tenant.creci}
                      {tenant.creciState ? `/${tenant.creciState}` : ""}
                    </p>
                  )}
                </div>
              </div>
              <p className="mt-4 text-xs text-slate-400">{p.purpose === "sale" ? "Valor" : PURPOSE_LABEL[p.purpose]}</p>
              <p className="text-3xl font-extrabold" style={{ color: "var(--imob-accent)" }}>
                {priceLabel(p)}
              </p>
            </div>

            <LeadForm tenant={tenant} property={p} base={base} />

            {wa && (
              <div className={BOX}>
                <h2 className="mb-3 text-base font-extrabold">Conversar com anunciante</h2>
                <a
                  href={wa}
                  target="_blank"
                  rel="noopener noreferrer"
                  onClick={() => trackWhatsappClick(tenant.slug, p.slug)}
                  className="flex w-full items-center justify-center gap-2 rounded-full bg-[#16A34A] py-3 font-bold text-white shadow transition hover:brightness-110"
                >
                  <MessageCircle className="h-5 w-5" /> Conversar pelo WhatsApp
                </a>
              </div>
            )}
          </aside>
        </div>

        {/* PARECIDOS */}
        {similar.length > 0 && (
          <section className="mt-14">
            <h2 className="mb-5 text-xl font-extrabold">Outros imóveis parecidos que você pode gostar</h2>
            <div className="imob-noscroll -mx-4 flex snap-x gap-5 overflow-x-auto px-4 pb-2">
              {similar.map((s, i) => (
                <div key={s.id} className="w-[78%] shrink-0 snap-start sm:w-[300px]">
                  <PropertyCard p={s} tenant={tenant} base={base} index={i} />
                </div>
              ))}
            </div>
          </section>
        )}
      </main>

      {/* BARRA FIXA MOBILE */}
      <div className="fixed inset-x-0 bottom-0 z-30 flex items-center gap-3 border-t border-white/10 bg-[#0b1020]/95 px-4 py-3 backdrop-blur-xl lg:hidden">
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
            Contatar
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

/** Formulário "Contatar anunciante": vira lead no app do corretor. */
function LeadForm({ tenant, property, base }: { tenant: ImobTenant; property: ImobProperty; base: string }) {
  const [name, setName] = useState("");
  const [phone, setPhone] = useState("");
  const [email, setEmail] = useState("");
  const [msg, setMsg] = useState(`Olá, gostaria de ter mais informações sobre "${property.title}".`);
  const [state, setState] = useState<"idle" | "sending" | "sent">("idle");
  const [consent, setConsent] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [visit, setVisit] = useState(false);
  const [day, setDay] = useState("");
  const [period, setPeriod] = useState("manhã");
  const canVisit = property.status === "available";
  const funnel = useFormFunnel(tenant.slug);

  async function submit(e: FormEvent) {
    e.preventDefault();
    if (!name.trim() || !phone.trim()) {
      setError("Informe seu nome e telefone.");
      return;
    }
    if (visit && !day) {
      setError("Escolha o dia da visita.");
      return;
    }
    if (!consent) {
      setError("Marque o aceite da política de privacidade.");
      return;
    }
    setState("sending");
    setError(null);
    const res = await sendImobLead(tenant.slug, {
      name: name.trim(),
      phone: phone.trim(),
      email: email.trim() || undefined,
      message: visit
        ? `Quero agendar uma visita ao imóvel "${property.title}" no dia ${day.split("-").reverse().join("/")}, período da ${period}.`
        : msg.trim() || `Tenho interesse no imóvel "${property.title}".`,
      propertySlug: property.slug,
      consent,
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
      <div id="interesse" className="rounded-2xl border border-emerald-500/30 bg-emerald-500/10 p-6 text-emerald-200">
        <p className="flex items-center gap-2 font-bold">
          <CheckCircle2 className="h-5 w-5" /> Recebemos seu contato!
        </p>
        <p className="mt-1 text-sm">{tenant.ownerName || tenant.name} vai falar com você em breve.</p>
      </div>
    );
  }

  const input =
    "w-full rounded-lg border border-white/15 bg-white/5 px-4 py-3 text-sm text-white outline-none transition placeholder:text-slate-500 focus:border-[var(--imob-accent)] focus:ring-2 focus:ring-[var(--imob-accent)]/20";
  return (
    <form id="interesse" ref={funnel.ref} onFocus={funnel.onFocus} onSubmit={submit} className="scroll-mt-24 space-y-3 rounded-2xl border border-white/10 bg-[#0f1626] p-5 sm:p-6">
      <h2 className="text-lg font-extrabold">Contatar anunciante</h2>
      {canVisit && (
        <div className="grid grid-cols-2 gap-1 rounded-full bg-white/5 p-1 text-sm font-bold">
          {[false, true].map((v) => (
            <button
              key={String(v)}
              type="button"
              aria-pressed={visit === v}
              onClick={() => setVisit(v)}
              className="rounded-full py-2 text-slate-200"
              style={visit === v ? { background: "var(--imob-accent)", color: "#fff" } : undefined}
            >
              {v ? "Agendar visita" : "Mensagem"}
            </button>
          ))}
        </div>
      )}
      <input className={input} placeholder="Seu nome" value={name} onChange={(e) => setName(e.target.value)} maxLength={160} />
      <input
        className={input}
        placeholder="Seu e-mail (opcional)"
        type="email"
        value={email}
        onChange={(e) => setEmail(e.target.value)}
        maxLength={160}
      />
      <input
        className={input}
        placeholder="Seu telefone com DDD"
        inputMode="tel"
        value={phone}
        onChange={(e) => setPhone(e.target.value)}
        maxLength={40}
      />
      {visit ? (
        <div className="grid grid-cols-2 gap-3">
          <input className={input} type="date" aria-label="Dia da visita" value={day} onChange={(e) => setDay(e.target.value)} />
          <select className={`${input} bg-[#0f1626]`} aria-label="Período" value={period} onChange={(e) => setPeriod(e.target.value)}>
            <option value="manhã">Manhã</option>
            <option value="tarde">Tarde</option>
            <option value="noite">Noite</option>
          </select>
        </div>
      ) : (
        <textarea className={input} rows={4} value={msg} onChange={(e) => setMsg(e.target.value)} maxLength={1000} />
      )}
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
      {error && <p className="text-sm font-semibold text-red-600">{error}</p>}
      <button
        type="submit"
        disabled={state === "sending"}
        className="w-full rounded-full py-3 font-bold text-white shadow transition hover:brightness-110 disabled:opacity-60"
        style={{ background: "var(--imob-accent)" }}
      >
        {state === "sending" ? "Enviando..." : visit ? "Pedir visita" : "Enviar mensagem"}
      </button>
      <p className="text-center text-xs text-slate-400">Seus dados vão só para {tenant.name}.</p>
    </form>
  );
}
