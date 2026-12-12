"use client";

import { useMemo, useState, type CSSProperties } from "react";
import { ArrowDown, ArrowUpRight, Bath, BedDouble, Car, MapPin, MessageCircle, Ruler, Search, ShieldCheck, Sparkles, Star } from "lucide-react";
import {
  PURPOSE_LABEL,
  STATUS_LABEL,
  TYPE_LABEL,
  accentColor,
  priceLabel,
  trackWhatsappClick,
  whatsappLink,
  type ImobProperty,
  type ImobTenant,
} from "@/lib/imobgrowth";

type Props = { tenant: ImobTenant; properties: ImobProperty[]; base: string };

export function ImobHeader({ tenant, base }: { tenant: ImobTenant; base: string }) {
  return (
    <header className="sticky top-0 z-20 border-b border-white/10 bg-[#0b1020]/80 shadow-[0_1px_30px_-12px_rgba(0,0,0,.8)] backdrop-blur-xl">
      <div className="mx-auto flex max-w-6xl items-center gap-3 px-4 py-3">
        <a href={base || "/"} className="flex min-w-0 items-center gap-3">
          {tenant.logoUrl ? (
            // eslint-disable-next-line @next/next/no-img-element
            <img src={tenant.logoUrl} alt={tenant.name} className="h-10 w-10 rounded-full object-cover ring-2 ring-white/20 shadow" />
          ) : (
            <span
              className="flex h-10 w-10 items-center justify-center rounded-full text-lg font-bold text-white"
              style={{ background: "var(--imob-accent)" }}
            >
              {tenant.name.charAt(0).toUpperCase()}
            </span>
          )}
          <span className="min-w-0">
            <span className="block truncate font-semibold text-slate-100">{tenant.name}</span>
            {tenant.creci && (
              <span className="block text-xs text-slate-400">
                CRECI {tenant.creci}
                {tenant.creciState ? `/${tenant.creciState}` : ""}
              </span>
            )}
          </span>
        </a>
      </div>
    </header>
  );
}

export function WhatsappFab({
  tenant,
  message,
  propertySlug,
}: {
  tenant: ImobTenant;
  message: string;
  propertySlug?: string;
}) {
  const href = whatsappLink(tenant, message);
  if (!href) return null;
  return (
    <a
      href={href}
      target="_blank"
      rel="noopener noreferrer"
      onClick={() => trackWhatsappClick(tenant.slug, propertySlug)}
      aria-label="Falar no WhatsApp"
      className="fixed bottom-5 right-5 z-30 flex items-center gap-2 rounded-full bg-[#16A34A] px-5 py-3 font-semibold text-white shadow-[0_10px_40px_-8px_rgba(22,163,74,.8)] ring-4 ring-[#16A34A]/20 transition hover:scale-105 hover:brightness-110"
    >
      <MessageCircle className="h-5 w-5" />
      <span className="hidden sm:inline">WhatsApp</span>
    </a>
  );
}

export function Specs({ p, size = "sm" }: { p: ImobProperty; size?: "sm" | "lg" }) {
  const cls = size === "lg" ? "h-5 w-5" : "h-4 w-4";
  const items = [
    p.areaM2 > 0 && { icon: <Ruler className={cls} />, label: `${Math.round(p.areaM2)} m²` },
    p.bedrooms > 0 && { icon: <BedDouble className={cls} />, label: `${p.bedrooms} quarto${p.bedrooms > 1 ? "s" : ""}` },
    p.bathrooms > 0 && { icon: <Bath className={cls} />, label: `${p.bathrooms} banh.` },
    p.parkingSpots > 0 && { icon: <Car className={cls} />, label: `${p.parkingSpots} vaga${p.parkingSpots > 1 ? "s" : ""}` },
  ].filter(Boolean) as { icon: React.ReactNode; label: string }[];
  if (!items.length) return null;
  return (
    <div className={`flex flex-wrap gap-x-4 gap-y-1 text-slate-300 ${size === "lg" ? "text-base" : "text-sm"}`}>
      {items.map((it) => (
        <span key={it.label} className="inline-flex items-center gap-1.5">
          {it.icon}
          {it.label}
        </span>
      ))}
    </div>
  );
}

export function ImobCatalog({ tenant, properties, base }: Props) {
  const [purpose, setPurpose] = useState<"all" | "sale" | "rent">("all");
  const [type, setType] = useState("all");
  const [bedrooms, setBedrooms] = useState(0);
  const [query, setQuery] = useState("");

  const types = useMemo(() => Array.from(new Set(properties.map((p) => p.propertyType))), [properties]);
  const hasRent = properties.some((p) => p.purpose === "rent");
  const hasSale = properties.some((p) => p.purpose === "sale");
  const available = properties.filter((p) => p.status === "available");
  const featured = useMemo(() => properties.filter((p) => p.featured && p.photoUrls[0]), [properties]);
  const heroPhoto = (featured[0] || properties.find((p) => p.photoUrls[0]))?.photoUrls[0];
  const neighborhoods = useMemo(
    () => new Set(properties.map((p) => p.neighborhood).filter(Boolean)).size,
    [properties],
  );
  const hasFilters = purpose !== "all" || type !== "all" || bedrooms > 0 || query.trim() !== "";

  const list = useMemo(() => {
    const q = query.trim().toLowerCase();
    return properties.filter((p) => {
      if (purpose !== "all" && p.purpose !== purpose) return false;
      if (type !== "all" && p.propertyType !== type) return false;
      if (bedrooms > 0 && p.bedrooms < bedrooms) return false;
      if (q && ![p.title, p.neighborhood, p.city].some((v) => (v || "").toLowerCase().includes(q))) return false;
      return true;
    });
  }, [properties, purpose, type, bedrooms, query]);

  const style = { "--imob-accent": accentColor(tenant) } as CSSProperties;
  const waHref = whatsappLink(tenant, "Olá! Vi seu catálogo de imóveis e gostaria de mais informações.");
  const chip = (active: boolean) =>
    `rounded-full px-4 py-2 text-sm font-semibold transition ${
      active ? "text-white shadow-lg" : "bg-white/5 text-slate-200 ring-1 ring-white/10 hover:bg-white/10"
    }`;

  return (
    <div style={style} className="min-h-screen bg-[#070b14] font-[family-name:var(--font-manrope)] text-slate-100">
      <style>{`
        @keyframes imob-rise{from{opacity:0;transform:translateY(24px)}to{opacity:1;transform:none}}
        @keyframes imob-kenburns{from{transform:scale(1.05)}to{transform:scale(1.18) translate(-1.5%,-1%)}}
        @keyframes imob-float{0%,100%{transform:translateY(0)}50%{transform:translateY(8px)}}
        .imob-rise{animation:imob-rise .8s cubic-bezier(.2,.7,.2,1) both}
        .imob-card{animation:imob-rise .7s cubic-bezier(.2,.7,.2,1) both}
        .imob-kb{animation:imob-kenburns 24s ease-in-out infinite alternate}
        .imob-noscroll{scrollbar-width:none}.imob-noscroll::-webkit-scrollbar{display:none}
        @media (prefers-reduced-motion:reduce){.imob-rise,.imob-card,.imob-kb{animation:none}}
      `}</style>
      <ImobHeader tenant={tenant} base={base} />

      {/* HERO */}
      <section className="relative isolate overflow-hidden bg-slate-950 text-white">
        {heroPhoto && (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={heroPhoto} alt="" className="imob-kb absolute inset-0 -z-20 h-full w-full object-cover opacity-50" />
        )}
        <div
          className="absolute inset-0 -z-10"
          style={{
            background:
              "radial-gradient(ellipse at 15% 10%, color-mix(in srgb, var(--imob-accent) 55%, transparent), transparent 55%), linear-gradient(to bottom, rgba(2,6,23,.55), rgba(2,6,23,.92) 85%, #070b14)",
          }}
        />
        <div className="mx-auto max-w-6xl px-4 pb-28 pt-16 sm:pt-24">
          <span className="imob-rise inline-flex items-center gap-2 rounded-full bg-white/10 px-4 py-1.5 text-xs font-semibold uppercase tracking-[.18em] ring-1 ring-white/20 backdrop-blur">
            <Sparkles className="h-3.5 w-3.5" style={{ color: "var(--imob-accent)" }} />
            Seu próximo endereço começa aqui
          </span>
          <h1
            className="imob-rise mt-6 max-w-3xl text-4xl font-extrabold leading-[1.05] tracking-tight sm:text-6xl"
            style={{ animationDelay: ".08s" }}
          >
            Imóveis selecionados por{" "}
            <span
              className="bg-clip-text text-transparent"
              style={{ backgroundImage: "linear-gradient(90deg,#fff,var(--imob-accent))" }}
            >
              {tenant.name}
            </span>
          </h1>
          <p className="imob-rise mt-5 max-w-xl text-base text-white/75 sm:text-lg" style={{ animationDelay: ".16s" }}>
            {tenant.about ||
              `Terrenos, casas e oportunidades${tenant.city ? ` em ${tenant.city}` : ""} com atendimento direto, transparente e sem enrolação.`}
          </p>
          <div className="imob-rise mt-8 flex flex-wrap items-center gap-3" style={{ animationDelay: ".24s" }}>
            <a
              href="#imoveis"
              className="inline-flex items-center gap-2 rounded-full px-6 py-3 font-bold text-white shadow-xl transition hover:scale-105"
              style={{ background: "var(--imob-accent)" }}
            >
              Ver imóveis <ArrowDown className="h-4 w-4" />
            </a>
            {waHref && (
              <a
                href={waHref}
                target="_blank"
                rel="noopener noreferrer"
                onClick={() => trackWhatsappClick(tenant.slug)}
                className="inline-flex items-center gap-2 rounded-full bg-white/10 px-6 py-3 font-semibold ring-1 ring-white/25 backdrop-blur transition hover:bg-white/20"
              >
                <MessageCircle className="h-4 w-4" /> Falar com o corretor
              </a>
            )}
          </div>

          <div
            className="imob-rise mt-12 grid max-w-2xl grid-cols-3 divide-x divide-white/15 overflow-hidden rounded-2xl bg-white/10 ring-1 ring-white/15 backdrop-blur-md"
            style={{ animationDelay: ".32s" }}
          >
            {[
              { n: properties.length, l: properties.length === 1 ? "imóvel" : "imóveis" },
              { n: available.length, l: "disponíveis" },
              neighborhoods > 0
                ? { n: neighborhoods, l: neighborhoods === 1 ? "bairro" : "bairros" }
                : { n: featured.length, l: "destaques" },
            ].map((s) => (
              <div key={s.l} className="px-4 py-4 text-center sm:px-6">
                <p className="text-2xl font-extrabold sm:text-3xl">{s.n}</p>
                <p className="text-xs uppercase tracking-wider text-white/60">{s.l}</p>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* DESTAQUES */}
      {featured.length > 0 && (
        <section className="relative z-10 -mt-20">
          <div className="mx-auto max-w-6xl px-4">
            <h2 className="mb-4 flex items-center gap-2 text-sm font-bold uppercase tracking-[.18em] text-white">
              <Star className="h-4 w-4 fill-amber-400 text-amber-400" /> Destaques
            </h2>
            <div className="imob-noscroll -mx-4 flex snap-x gap-4 overflow-x-auto px-4 pb-4">
              {featured.slice(0, 8).map((p, i) => (
                <a
                  key={p.id}
                  href={`${base}/${p.slug}`}
                  className="imob-card group relative aspect-[4/5] w-[78%] shrink-0 snap-start overflow-hidden rounded-3xl bg-slate-800 shadow-2xl sm:w-[330px]"
                  style={{ animationDelay: `${i * 70}ms` }}
                >
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img
                    src={p.photoUrls[0]}
                    alt={p.title}
                    className="h-full w-full object-cover transition duration-700 group-hover:scale-110"
                  />
                  <div className="absolute inset-0 bg-gradient-to-t from-slate-950 via-slate-950/30 to-transparent" />
                  <span className="absolute left-4 top-4 rounded-full bg-amber-400 px-3 py-1 text-xs font-extrabold text-slate-900">
                    ★ Destaque
                  </span>
                  <div className="absolute inset-x-0 bottom-0 p-5 text-white">
                    <p className="text-2xl font-extrabold">{priceLabel(p)}</p>
                    <p className="mt-1 line-clamp-2 text-sm font-medium text-white/85">{p.title}</p>
                    {(p.neighborhood || p.city) && (
                      <p className="mt-2 flex items-center gap-1 text-xs text-white/65">
                        <MapPin className="h-3.5 w-3.5" />
                        {[p.neighborhood, p.city].filter(Boolean).join(", ")}
                      </p>
                    )}
                  </div>
                </a>
              ))}
            </div>
          </div>
        </section>
      )}

      {/* FILTROS */}
      <div id="imoveis" className="sticky top-[65px] z-10 scroll-mt-16 border-y border-white/10 bg-[#070b14]/85 backdrop-blur-xl">
        <div className="mx-auto flex max-w-6xl flex-wrap items-center gap-2 px-4 py-3">
          {hasSale &&
            hasRent &&
            (["all", "sale", "rent"] as const).map((v) => (
              <button
                key={v}
                onClick={() => setPurpose(v)}
                className={chip(purpose === v)}
                style={purpose === v ? { background: "var(--imob-accent)" } : undefined}
              >
                {v === "all" ? "Todos" : PURPOSE_LABEL[v]}
              </button>
            ))}
          {types.length > 1 && (
            <select
              value={type}
              onChange={(e) => setType(e.target.value)}
              className="rounded-full border-0 bg-[#0f1626] px-4 py-2 text-sm font-medium text-slate-100 ring-1 ring-white/10 [color-scheme:dark]"
            >
              <option value="all">Todos os tipos</option>
              {types.map((t) => (
                <option key={t} value={t}>
                  {TYPE_LABEL[t] || t}
                </option>
              ))}
            </select>
          )}
          <select
            value={bedrooms}
            onChange={(e) => setBedrooms(Number(e.target.value))}
            className="rounded-full border-0 bg-[#0f1626] px-4 py-2 text-sm font-medium text-slate-100 ring-1 ring-white/10 [color-scheme:dark]"
          >
            <option value={0}>Quartos</option>
            {[1, 2, 3, 4].map((n) => (
              <option key={n} value={n}>
                {n}+ quartos
              </option>
            ))}
          </select>
          <label className="ml-auto flex min-w-[200px] flex-1 items-center gap-2 rounded-full bg-[#0f1626] px-4 py-2 ring-1 ring-white/10 focus-within:ring-2 focus-within:ring-[var(--imob-accent)] sm:flex-none sm:basis-72">
            <Search className="h-4 w-4 text-slate-400" />
            <input
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Bairro, cidade ou título"
              className="w-full bg-transparent text-sm text-white outline-none placeholder:text-slate-400"
            />
          </label>
          {hasFilters && (
            <button
              onClick={() => {
                setPurpose("all");
                setType("all");
                setBedrooms(0);
                setQuery("");
              }}
              className="text-sm font-semibold underline underline-offset-4"
              style={{ color: "var(--imob-accent)" }}
            >
              Limpar
            </button>
          )}
        </div>
      </div>

      {/* LISTAGEM */}
      <main className="mx-auto max-w-6xl px-4 pb-24 pt-8">
        <div className="mb-6 flex items-end justify-between">
          <h2 className="text-2xl font-extrabold tracking-tight sm:text-3xl">
            {hasFilters ? "Resultados" : "Todos os imóveis"}
          </h2>
          <p className="text-sm text-slate-400">
            {list.length} {list.length === 1 ? "imóvel" : "imóveis"}
          </p>
        </div>

        {list.length === 0 ? (
          <p className="py-20 text-center text-slate-400">
            {properties.length === 0 ? "Nenhum imóvel publicado no momento." : "Nenhum imóvel com esses filtros."}
          </p>
        ) : (
          <div className="grid gap-6 sm:grid-cols-2 lg:grid-cols-3">
            {list.map((p, i) => {
              const unavailable = p.status !== "available";
              return (
                <a
                  key={p.id}
                  href={`${base}/${p.slug}`}
                  className="imob-card group flex flex-col overflow-hidden rounded-3xl bg-[#0f1626] shadow-[0_2px_20px_-8px_rgba(0,0,0,.6)] ring-1 ring-white/10 transition duration-300 hover:-translate-y-1.5 hover:shadow-[0_24px_50px_-16px_rgba(0,0,0,.9)] hover:ring-white/25"
                  style={{ animationDelay: `${Math.min(i, 9) * 50}ms` }}
                >
                  <div className="relative aspect-[4/3] overflow-hidden bg-slate-800">
                    {p.photoUrls[0] ? (
                      // eslint-disable-next-line @next/next/no-img-element
                      <img
                        src={p.photoUrls[0]}
                        alt={p.title}
                        loading="lazy"
                        className={`h-full w-full object-cover transition duration-700 group-hover:scale-110 ${unavailable ? "grayscale-[.6]" : ""}`}
                      />
                    ) : (
                      <div className="flex h-full items-center justify-center bg-gradient-to-br from-slate-800 to-slate-900 text-slate-400">
                        Sem foto
                      </div>
                    )}
                    <div className="absolute inset-x-0 bottom-0 h-1/2 bg-gradient-to-t from-slate-950/70 to-transparent" />
                    <div className="absolute left-3 top-3 flex gap-2">
                      <span
                        className="rounded-full px-3 py-1 text-[11px] font-extrabold uppercase tracking-wider text-white shadow"
                        style={{ background: "var(--imob-accent)" }}
                      >
                        {PURPOSE_LABEL[p.purpose]}
                      </span>
                      {unavailable && (
                        <span className="rounded-full bg-slate-900/85 px-3 py-1 text-[11px] font-bold uppercase text-white">
                          {STATUS_LABEL[p.status] || p.status}
                        </span>
                      )}
                    </div>
                    {p.featured && (
                      <span className="absolute right-3 top-3 flex h-8 w-8 items-center justify-center rounded-full bg-white/90 shadow">
                        <Star className="h-4 w-4 fill-amber-400 text-amber-400" />
                      </span>
                    )}
                    <p className="absolute bottom-3 left-4 text-2xl font-extrabold text-white drop-shadow">
                      {priceLabel(p)}
                    </p>
                    <span className="absolute bottom-3 right-3 flex h-9 w-9 translate-y-2 items-center justify-center rounded-full bg-white text-slate-900 opacity-0 shadow transition group-hover:translate-y-0 group-hover:opacity-100">
                      <ArrowUpRight className="h-4 w-4" />
                    </span>
                  </div>
                  <div className="flex flex-1 flex-col gap-2.5 p-5">
                    <p className="text-[11px] font-bold uppercase tracking-[.14em] text-slate-400">
                      {TYPE_LABEL[p.propertyType] || p.propertyType}
                    </p>
                    <h3 className="line-clamp-2 text-base font-bold leading-snug">{p.title}</h3>
                    {(p.neighborhood || p.city) && (
                      <p className="flex items-center gap-1 text-sm text-slate-400">
                        <MapPin className="h-4 w-4 shrink-0" style={{ color: "var(--imob-accent)" }} />
                        <span className="truncate">{[p.neighborhood, p.city].filter(Boolean).join(", ")}</span>
                      </p>
                    )}
                    <div className="mt-auto border-t border-white/10 pt-3">
                      <Specs p={p} />
                    </div>
                  </div>
                </a>
              );
            })}
          </div>
        )}
      </main>

      {/* CTA FINAL */}
      {waHref && (
        <section className="mx-auto mb-16 max-w-6xl px-4">
          <div
            className="relative overflow-hidden rounded-[2rem] p-8 text-white sm:p-12"
            style={{
              background:
                "linear-gradient(135deg, color-mix(in srgb, var(--imob-accent) 85%, #000), #0b1220 80%)",
            }}
          >
            <div className="absolute -right-16 -top-16 h-64 w-64 rounded-full bg-white/10 blur-3xl" />
            <h2 className="relative max-w-xl text-3xl font-extrabold leading-tight sm:text-4xl">
              Não achou o que procura? Vamos encontrar juntos.
            </h2>
            <p className="relative mt-3 max-w-lg text-white/75">
              Conte o que você busca e receba opções que ainda nem entraram no catálogo.
            </p>
            <a
              href={waHref}
              target="_blank"
              rel="noopener noreferrer"
              onClick={() => trackWhatsappClick(tenant.slug)}
              className="relative mt-6 inline-flex items-center gap-2 rounded-full bg-white px-6 py-3 font-bold text-slate-900 shadow-xl transition hover:scale-105"
            >
              <MessageCircle className="h-5 w-5 text-[#16A34A]" /> Chamar no WhatsApp
            </a>
          </div>
        </section>
      )}

      <footer className="border-t border-white/10 bg-[#0b1020] py-8 text-center text-xs text-slate-400">
        <p className="inline-flex items-center gap-1.5 font-semibold text-slate-400">
          <ShieldCheck className="h-4 w-4" />
          {tenant.name}
          {tenant.creci ? ` · CRECI ${tenant.creci}${tenant.creciState ? `/${tenant.creciState}` : ""}` : ""}
        </p>
        <p className="mt-1">Catálogo por ImobGrowth</p>
      </footer>

      <WhatsappFab tenant={tenant} message="Olá! Vi seu catálogo de imóveis e gostaria de mais informações." />
    </div>
  );
}
