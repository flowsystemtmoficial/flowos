"use client";

import { useMemo, useState, type CSSProperties } from "react";
import { Bath, BedDouble, Car, MapPin, MessageCircle, Ruler, Search, Star } from "lucide-react";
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
    <header className="sticky top-0 z-20 border-b border-slate-200 bg-white/90 backdrop-blur">
      <div className="mx-auto flex max-w-6xl items-center gap-3 px-4 py-3">
        <a href={base || "/"} className="flex min-w-0 items-center gap-3">
          {tenant.logoUrl ? (
            // eslint-disable-next-line @next/next/no-img-element
            <img src={tenant.logoUrl} alt={tenant.name} className="h-10 w-10 rounded-full object-cover" />
          ) : (
            <span
              className="flex h-10 w-10 items-center justify-center rounded-full text-lg font-bold text-white"
              style={{ background: "var(--imob-accent)" }}
            >
              {tenant.name.charAt(0).toUpperCase()}
            </span>
          )}
          <span className="min-w-0">
            <span className="block truncate font-semibold text-slate-900">{tenant.name}</span>
            {tenant.creci && (
              <span className="block text-xs text-slate-500">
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
      className="fixed bottom-5 right-5 z-30 flex items-center gap-2 rounded-full bg-[#16A34A] px-5 py-3 font-semibold text-white shadow-lg transition hover:brightness-110"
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
    <div className={`flex flex-wrap gap-x-4 gap-y-1 text-slate-600 ${size === "lg" ? "text-base" : "text-sm"}`}>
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

  return (
    <div style={style} className="min-h-screen bg-slate-50 font-[family-name:var(--font-manrope)] text-slate-900">
      <ImobHeader tenant={tenant} base={base} />

      <section className="relative overflow-hidden">
        <div
          className="absolute inset-0 opacity-[0.12]"
          style={{ background: "radial-gradient(circle at 20% 0%, var(--imob-accent), transparent 60%)" }}
        />
        <div className="relative mx-auto max-w-6xl px-4 pb-6 pt-10">
          <p className="text-sm font-semibold uppercase tracking-wider" style={{ color: "var(--imob-accent)" }}>
            Catálogo de imóveis
          </p>
          <h1 className="mt-2 text-3xl font-extrabold sm:text-4xl">{tenant.name}</h1>
          {tenant.about && <p className="mt-3 max-w-2xl text-slate-600">{tenant.about}</p>}
          <p className="mt-3 text-sm text-slate-500">
            {properties.length} {properties.length === 1 ? "imóvel" : "imóveis"}
            {tenant.city ? ` · ${tenant.city}` : ""}
          </p>
        </div>
      </section>

      <div className="sticky top-[65px] z-10 border-y border-slate-200 bg-white/95 backdrop-blur">
        <div className="mx-auto flex max-w-6xl flex-wrap items-center gap-2 px-4 py-3">
          {hasSale && hasRent &&
            (["all", "sale", "rent"] as const).map((v) => (
              <button
                key={v}
                onClick={() => setPurpose(v)}
                className={`rounded-full px-4 py-1.5 text-sm font-semibold transition ${
                  purpose === v ? "text-white" : "bg-slate-100 text-slate-700 hover:bg-slate-200"
                }`}
                style={purpose === v ? { background: "var(--imob-accent)" } : undefined}
              >
                {v === "all" ? "Todos" : PURPOSE_LABEL[v]}
              </button>
            ))}
          {types.length > 1 && (
            <select
              value={type}
              onChange={(e) => setType(e.target.value)}
              className="rounded-full border border-slate-200 bg-white px-3 py-1.5 text-sm"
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
            className="rounded-full border border-slate-200 bg-white px-3 py-1.5 text-sm"
          >
            <option value={0}>Quartos</option>
            {[1, 2, 3, 4].map((n) => (
              <option key={n} value={n}>
                {n}+ quartos
              </option>
            ))}
          </select>
          <label className="ml-auto flex min-w-[200px] flex-1 items-center gap-2 rounded-full border border-slate-200 bg-white px-3 py-1.5 sm:flex-none">
            <Search className="h-4 w-4 text-slate-400" />
            <input
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Bairro, cidade ou título"
              className="w-full bg-transparent text-sm outline-none"
            />
          </label>
        </div>
      </div>

      <main className="mx-auto max-w-6xl px-4 pb-28 pt-6">
        {list.length === 0 ? (
          <p className="py-20 text-center text-slate-500">
            {properties.length === 0 ? "Nenhum imóvel publicado no momento." : "Nenhum imóvel com esses filtros."}
          </p>
        ) : (
          <div className="grid gap-5 sm:grid-cols-2 lg:grid-cols-3">
            {list.map((p) => (
              <a
                key={p.id}
                href={`${base}/${p.slug}`}
                className="group overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm transition hover:-translate-y-0.5 hover:shadow-md"
              >
                <div className="relative aspect-[4/3] bg-slate-100">
                  {p.photoUrls[0] ? (
                    // eslint-disable-next-line @next/next/no-img-element
                    <img
                      src={p.photoUrls[0]}
                      alt={p.title}
                      loading="lazy"
                      className="h-full w-full object-cover transition duration-500 group-hover:scale-105"
                    />
                  ) : (
                    <div className="flex h-full items-center justify-center text-slate-400">Sem foto</div>
                  )}
                  <div className="absolute left-3 top-3 flex gap-2">
                    <span className="rounded-full bg-white/90 px-2.5 py-1 text-xs font-bold text-slate-800">
                      {PURPOSE_LABEL[p.purpose]}
                    </span>
                    {p.status !== "available" && (
                      <span className="rounded-full bg-slate-900/80 px-2.5 py-1 text-xs font-bold text-white">
                        {STATUS_LABEL[p.status] || p.status}
                      </span>
                    )}
                  </div>
                  {p.featured && (
                    <Star className="absolute right-3 top-3 h-6 w-6 fill-amber-400 text-amber-400 drop-shadow" />
                  )}
                </div>
                <div className="space-y-2 p-4">
                  <p className="text-xl font-extrabold" style={{ color: "var(--imob-accent)" }}>
                    {priceLabel(p)}
                  </p>
                  <h2 className="line-clamp-2 font-semibold leading-snug">{p.title}</h2>
                  {(p.neighborhood || p.city) && (
                    <p className="flex items-center gap-1 text-sm text-slate-500">
                      <MapPin className="h-4 w-4 shrink-0" />
                      {[p.neighborhood, p.city].filter(Boolean).join(", ")}
                    </p>
                  )}
                  <Specs p={p} />
                </div>
              </a>
            ))}
          </div>
        )}
      </main>

      <footer className="border-t border-slate-200 bg-white py-6 text-center text-xs text-slate-400">
        {tenant.name}
        {tenant.creci ? ` · CRECI ${tenant.creci}${tenant.creciState ? `/${tenant.creciState}` : ""}` : ""} · Catálogo
        por ImobGrowth
      </footer>

      <WhatsappFab tenant={tenant} message={`Olá! Vi seu catálogo de imóveis e gostaria de mais informações.`} />
    </div>
  );
}
