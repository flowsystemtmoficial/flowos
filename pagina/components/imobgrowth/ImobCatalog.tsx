"use client";

import { useEffect, useMemo, useState, type CSSProperties } from "react";
import {
  ArrowDown,
  Bath,
  BedDouble,
  Car,
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  MapPin,
  Menu,
  MessageCircle,
  Ruler,
  Search,
  ShieldCheck,
  SlidersHorizontal,
  Star,
  User,
  X,
} from "lucide-react";
import {
  AMENITY_LABEL,
  captureTracking,
  PURPOSE_LABEL,
  STATUS_LABEL,
  TYPE_LABEL,
  accentColor,
  formatBRL,
  freshnessBadge,
  priceLabel,
  pricePeriod,
  trackImobEvent,
  trackVisit,
  trackWhatsappClick,
  whatsappLink,
  type ImobProperty,
  type ImobTenant,
} from "@/lib/imobgrowth";
import { FavoriteButton, useFavorites } from "./ImobFavorites";
import { useImobPreview } from "./useImobPreview";

type Props = { tenant: ImobTenant; properties: ImobProperty[]; base: string };

const NAV_TYPES: [string, string][] = [
  ["house", "Casas"],
  ["apartment", "Apartamentos"],
  ["land", "Terrenos"],
  ["commercial", "Comerciais"],
];

const TYPE_PLURAL: Record<string, string> = {
  apartment: "Apartamentos",
  house: "Casas",
  condo_house: "Casas em condomínio",
  studio: "Studios / Flats",
  land: "Terrenos",
  commercial: "Imóveis comerciais",
  farm: "Sítios / Fazendas",
  other: "Imóveis",
};

type NavItem = { href: string; text: string; external?: boolean; onClick?: () => void };

function NavDropdown({
  label,
  items,
  open,
  onToggle,
}: {
  label: string;
  items: NavItem[];
  open: boolean;
  onToggle: (v: boolean) => void;
}) {
  return (
    <div className="relative" onMouseEnter={() => onToggle(true)} onMouseLeave={() => onToggle(false)}>
      <button
        type="button"
        aria-expanded={open}
        onClick={() => onToggle(!open)}
        className="inline-flex items-center gap-1.5 rounded-full px-3 py-2 text-sm font-semibold text-slate-200 transition hover:text-white"
      >
        {label}
        <ChevronDown className={`h-4 w-4 transition ${open ? "rotate-180" : ""}`} />
      </button>
      {open && (
        <div className="absolute right-0 top-full z-30 w-60 pt-1">
          <div className="overflow-hidden rounded-2xl border border-white/10 bg-[#0f1626] py-2 shadow-xl">
            {items.map((it) => (
              <a
                key={it.text}
                href={it.href}
                onClick={it.onClick}
                {...(it.external ? { target: "_blank", rel: "noopener noreferrer" } : {})}
                className="block px-4 py-2.5 text-sm font-medium text-slate-200 hover:bg-white/10 hover:text-white"
              >
                {it.text}
              </a>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}

export function ImobHeader({ tenant, base }: { tenant: ImobTenant; base: string }) {
  const [openMenu, setOpenMenu] = useState<string | null>(null);
  const [mobile, setMobile] = useState(false);
  const root = base || "/";
  const catalogHref = (purpose: string, type?: string) =>
    `${root}?finalidade=${purpose}${type ? `&tipo=${type}` : ""}#imoveis`;
  const buy: NavItem[] = [
    { href: catalogHref("sale"), text: "Todos os imóveis à venda" },
    ...NAV_TYPES.map(([t, l]) => ({ href: catalogHref("sale", t), text: l })),
  ];
  const rent: NavItem[] = [
    { href: catalogHref("rent"), text: "Todos os imóveis para alugar" },
    ...NAV_TYPES.map(([t, l]) => ({ href: catalogHref("rent", t), text: l })),
  ];
  const adHref = whatsappLink(tenant, "Olá! Quero anunciar meu imóvel com você.");
  const sell: NavItem[] = adHref
    ? [
        { href: adHref, text: "Quero vender meu imóvel", external: true, onClick: () => trackWhatsappClick(tenant.slug) },
        { href: adHref, text: "Quero alugar meu imóvel", external: true, onClick: () => trackWhatsappClick(tenant.slug) },
      ]
    : [];
  const waHref = whatsappLink(tenant, "Olá! Vi seu catálogo de imóveis e gostaria de mais informações.");
  const toggle = (k: string) => (v: boolean) => setOpenMenu(v ? k : openMenu === k ? null : openMenu);

  return (
    <header className="sticky top-0 z-30 border-b border-white/10 bg-[#0b1020]/90 backdrop-blur-xl">
      <div className="mx-auto flex max-w-7xl items-center gap-3 px-4 py-3">
        <a href={root} className="flex min-w-0 items-center gap-3">
          {tenant.logoUrl ? (
            // eslint-disable-next-line @next/next/no-img-element
            <img src={tenant.logoUrl} alt={tenant.name} className="h-10 w-10 rounded-full object-cover ring-1 ring-white/15" />
          ) : (
            <span
              className="flex h-10 w-10 items-center justify-center rounded-full text-lg font-bold text-white"
              style={{ background: "var(--imob-accent)" }}
            >
              {tenant.name.charAt(0).toUpperCase()}
            </span>
          )}
          <span className="min-w-0">
            <span className="block truncate font-bold text-slate-100">{tenant.name}</span>
            {tenant.creci && (
              <span className="block text-xs text-slate-400">
                CRECI {tenant.creci}
                {tenant.creciState ? `/${tenant.creciState}` : ""}
              </span>
            )}
          </span>
        </a>

        <nav className="ml-auto hidden items-center gap-1 md:flex" aria-label="Menu principal">
          <a
            href={`${root}#destaques`}
            className="rounded-full px-3 py-2 text-sm font-semibold text-slate-200 transition hover:text-white"
          >
            Destaques
          </a>
          <a
            href={`${base}/sobre`}
            className="rounded-full px-3 py-2 text-sm font-semibold text-slate-200 transition hover:text-white"
          >
            Sobre
          </a>
          <NavDropdown label="Alugar" items={rent} open={openMenu === "rent"} onToggle={toggle("rent")} />
          <NavDropdown label="Comprar" items={buy} open={openMenu === "buy"} onToggle={toggle("buy")} />
          {sell.length > 0 && (
            <NavDropdown label="Anunciar" items={sell} open={openMenu === "sell"} onToggle={toggle("sell")} />
          )}
          {waHref && (
            <a
              href={waHref}
              target="_blank"
              rel="noopener noreferrer"
              onClick={() => trackWhatsappClick(tenant.slug)}
              className="ml-2 inline-flex items-center gap-2 rounded-full border px-4 py-2 text-sm font-bold transition hover:bg-white/10"
              style={{ borderColor: "var(--imob-accent)", color: "var(--imob-accent)" }}
            >
              <User className="h-4 w-4" /> Falar com corretor
            </a>
          )}
        </nav>

        <button
          type="button"
          aria-label="Abrir menu"
          aria-expanded={mobile}
          onClick={() => setMobile((v) => !v)}
          className="ml-auto flex h-10 w-10 items-center justify-center rounded-full ring-1 ring-white/15 md:hidden"
        >
          {mobile ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
        </button>
      </div>

      {mobile && (
        <nav className="max-h-[75vh] overflow-y-auto border-t border-white/10 bg-[#0b1020] px-4 py-3 md:hidden" aria-label="Menu principal">
          <a href={`${root}#destaques`} onClick={() => setMobile(false)} className="block py-2 text-sm font-bold text-slate-100">
            Destaques
          </a>
          <a href={`${base}/sobre`} className="block py-2 text-sm font-bold text-slate-100">
            Sobre
          </a>
          <a href={`${base}/areas`} className="block py-2 text-sm font-bold text-slate-100">
            Áreas atendidas
          </a>
          {(
            [
              ["Alugar", rent],
              ["Comprar", buy],
              ["Anunciar", sell],
            ] as [string, NavItem[]][]
          ).map(([title, items]) =>
            items.length ? (
              <div key={title} className="border-t border-white/10 py-2">
                <p className="py-1 text-xs font-bold uppercase tracking-wider text-slate-400">{title}</p>
                {items.map((it) => (
                  <a
                    key={it.text}
                    href={it.href}
                    onClick={() => setMobile(false)}
                    {...(it.external ? { target: "_blank", rel: "noopener noreferrer" } : {})}
                    className="block py-2 pl-2 text-sm text-slate-200"
                  >
                    {it.text}
                  </a>
                ))}
              </div>
            ) : null,
          )}
          {waHref && (
            <a
              href={waHref}
              target="_blank"
              rel="noopener noreferrer"
              onClick={() => trackWhatsappClick(tenant.slug)}
              className="mt-2 flex items-center justify-center gap-2 rounded-full px-4 py-2.5 text-sm font-bold text-white"
              style={{ background: "var(--imob-accent)" }}
            >
              <MessageCircle className="h-4 w-4" /> Falar com corretor
            </a>
          )}
        </nav>
      )}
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
    p.bedrooms > 0 && { icon: <BedDouble className={cls} />, label: `${p.bedrooms}` },
    p.bathrooms > 0 && { icon: <Bath className={cls} />, label: `${p.bathrooms}` },
    p.parkingSpots > 0 && { icon: <Car className={cls} />, label: `${p.parkingSpots}` },
  ].filter(Boolean) as { icon: React.ReactNode; label: string }[];
  if (!items.length) return null;
  return (
    <div className={`flex flex-wrap gap-x-4 gap-y-1 text-slate-300 ${size === "lg" ? "text-base" : "text-sm"}`}>
      {items.map((it, i) => (
        <span key={i} className="inline-flex items-center gap-1.5">
          {it.icon}
          {it.label}
        </span>
      ))}
    </div>
  );
}

/** Card de imóvel no estilo portal (carrossel de fotos + preço + botão Contatar). */
export function PropertyCard({
  p,
  tenant,
  base,
  index = 0,
}: {
  p: ImobProperty;
  tenant: ImobTenant;
  base: string;
  index?: number;
}) {
  const [i, setI] = useState(0);
  const photos = p.photoUrls;
  const href = `${base}/${p.slug}`;
  const unavailable = p.status !== "available";
  const badge = freshnessBadge(p);
  const step = (d: number) => (e: React.MouseEvent) => {
    e.preventDefault();
    e.stopPropagation();
    setI((v) => (v + d + photos.length) % photos.length);
  };
  const kind = `${TYPE_LABEL[p.propertyType] || p.propertyType} ${p.purpose === "rent" ? "para alugar" : p.purpose === "season" ? "para temporada" : "à venda"}`;
  const place = [p.neighborhood, p.city].filter(Boolean).join(", ");
  const extra = [p.condoFee > 0 && `Cond. ${formatBRL(p.condoFee)}`, p.iptu > 0 && `IPTU ${formatBRL(p.iptu)}`]
    .filter(Boolean)
    .join(" • ");
  return (
    <article
      className="imob-card flex flex-col"
      style={{ animationDelay: `${Math.min(index, 9) * 40}ms` }}
    >
      <a href={href} className="group relative block aspect-[4/3] overflow-hidden rounded-2xl bg-slate-800">
        {photos[0] ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img
            src={photos[i]}
            alt={p.title}
            loading="lazy"
            className={`h-full w-full object-cover transition duration-500 group-hover:scale-105 ${unavailable ? "grayscale-[.6]" : ""}`}
          />
        ) : (
          <div className="flex h-full items-center justify-center text-slate-400">Sem foto</div>
        )}
        <div className="absolute inset-x-0 bottom-0 h-1/3 bg-gradient-to-t from-black/50 to-transparent" />
        <div className="absolute left-3 top-3 flex gap-2">
          {p.featured && (
            <span className="inline-flex items-center gap-1 rounded-md bg-amber-400 px-2 py-1 text-[11px] font-extrabold text-slate-900">
              <Star className="h-3 w-3 fill-slate-900" /> Destaque
            </span>
          )}
          {unavailable && (
            <span className="rounded-md bg-slate-900/85 px-2 py-1 text-[11px] font-bold uppercase text-white">
              {STATUS_LABEL[p.status] || p.status}
            </span>
          )}
          {badge && (
            <span className="rounded-md bg-emerald-500 px-2 py-1 text-[11px] font-extrabold text-white">{badge}</span>
          )}
        </div>
        <FavoriteButton
          tenant={tenant.slug}
          id={p.id}
          className="absolute right-3 top-3 flex h-9 w-9 items-center justify-center rounded-full bg-black/55 text-white transition hover:bg-black/75"
        />
        {photos.length > 1 && (
          <>
            <button
              type="button"
              aria-label="Foto anterior"
              onClick={step(-1)}
              className="absolute left-2 top-1/2 flex h-8 w-8 -translate-y-1/2 items-center justify-center rounded-full bg-white/95 text-slate-100 opacity-0 shadow transition group-hover:opacity-100"
            >
              <ChevronLeft className="h-4 w-4" />
            </button>
            <button
              type="button"
              aria-label="Próxima foto"
              onClick={step(1)}
              className="absolute right-2 top-1/2 flex h-8 w-8 -translate-y-1/2 items-center justify-center rounded-full bg-white/95 text-slate-800 shadow"
            >
              <ChevronRight className="h-4 w-4" />
            </button>
            <span className="absolute bottom-2 right-3 rounded-full bg-black/55 px-2 py-0.5 text-[11px] font-semibold text-white">
              {i + 1}/{photos.length}
            </span>
          </>
        )}
      </a>
      <a href={href} className="mt-3 block">
        <p className="line-clamp-1 text-xs text-slate-400">
          {kind}
          {p.areaM2 > 0 ? ` com ${Math.round(p.areaM2)} m²` : ""}
          {place ? ` em ${place}` : ""}
        </p>
        <p className="mt-1 text-xl font-extrabold text-slate-100">
          {p.price > 0 ? formatBRL(p.price) : priceLabel(p)}
          {p.price > 0 && <span className="text-sm font-medium text-slate-400">{pricePeriod(p)}</span>}
        </p>
        {extra && <p className="text-xs text-slate-400">{extra}</p>}
        <h3 className="mt-1 line-clamp-1 text-sm font-semibold text-slate-100">{p.title}</h3>
        <div className="mt-2">
          <Specs p={p} />
        </div>
        {place && (
          <p className="mt-2 flex items-center gap-1 text-sm font-semibold" style={{ color: "var(--imob-accent)" }}>
            <MapPin className="h-4 w-4 shrink-0" />
            <span className="truncate">{place}</span>
          </p>
        )}
        {p.address && <p className="truncate text-xs text-slate-400">{p.address}</p>}
      </a>
      <a
        href={`${href}#interesse`}
        data-tenant={tenant.slug}
        className="mt-3 block rounded-full py-2.5 text-center text-sm font-bold text-white transition hover:brightness-110"
        style={{ background: "var(--imob-accent)" }}
      >
        Contatar
      </a>
    </article>
  );
}

const SELECT =
  "rounded-full border border-white/15 bg-[#0f1626] px-4 py-2 text-sm font-semibold text-slate-200 outline-none transition hover:border-white/40 focus:border-[var(--imob-accent)]";

export function ImobCatalog({ tenant: saved, properties, base }: Props) {
  const tenant = useImobPreview(saved);
  const [purpose, setPurpose] = useState<"all" | "sale" | "rent" | "season">("all");
  // A opção de temporada só aparece para quem tem imóvel assim.
  const hasSeason = properties.some((p) => p.purpose === "season");
  const [type, setType] = useState("all");
  const [bedrooms, setBedrooms] = useState(0);
  const [bathrooms, setBathrooms] = useState(0);
  const [parking, setParking] = useState(0);
  const [amenities, setAmenities] = useState<string[]>([]);
  // Só as comodidades que algum imóvel do site tem.
  const offered = useMemo(
    () => Object.keys(AMENITY_LABEL).filter((a) => properties.some((p) => p.amenities?.includes(a))),
    [properties],
  );
  const [sort, setSort] = useState<"relevance" | "price_asc" | "price_desc" | "area_desc">("relevance");
  const [query, setQuery] = useState("");
  const [filtersOpen, setFiltersOpen] = useState(false);
  const [onlyFavorites, setOnlyFavorites] = useState(false);
  const { favorites } = useFavorites(tenant.slug);

  useEffect(() => {
    captureTracking();
    trackVisit(tenant.slug);
    const sp = new URLSearchParams(window.location.search);
    const f = sp.get("finalidade");
    const t = sp.get("tipo");
    const q = sp.get("busca");
    if (q) setQuery(q);
    if (f === "sale" || f === "rent" || f === "season") setPurpose(f);
    if (t) setType(t);
  }, [tenant.slug]);

  const types = useMemo(() => Array.from(new Set(properties.map((p) => p.propertyType))), [properties]);
  const featured = useMemo(() => properties.filter((p) => p.featured && p.photoUrls[0]), [properties]);
  const heroPhoto = (featured[0] || properties.find((p) => p.photoUrls[0]))?.photoUrls[0];
  const hasFilters =
    purpose !== "all" || type !== "all" || bedrooms > 0 || bathrooms > 0 || parking > 0 || amenities.length > 0 ||
    query.trim() !== "" || onlyFavorites;

  const list = useMemo(() => {
    const q = query.trim().toLowerCase();
    const out = properties.filter((p) => {
      if (onlyFavorites && !favorites.has(p.id)) return false;
      if (purpose !== "all" && p.purpose !== purpose) return false;
      if (type !== "all" && p.propertyType !== type) return false;
      if (bedrooms > 0 && p.bedrooms < bedrooms) return false;
      if (bathrooms > 0 && p.bathrooms < bathrooms) return false;
      if (parking > 0 && p.parkingSpots < parking) return false;
      if (amenities.some((a) => !p.amenities?.includes(a))) return false;
      if (q && ![p.title, p.neighborhood, p.city, p.address].some((v) => (v || "").toLowerCase().includes(q)))
        return false;
      return true;
    });
    if (sort === "price_asc") out.sort((a, b) => a.price - b.price);
    else if (sort === "price_desc") out.sort((a, b) => b.price - a.price);
    else if (sort === "area_desc") out.sort((a, b) => b.areaM2 - a.areaM2);
    return out;
  }, [properties, purpose, type, bedrooms, bathrooms, parking, amenities, query, sort, onlyFavorites, favorites]);

  // Registra o que procuram depois que os filtros param de mudar. Só favoritos não é busca.
  const results = list.length;
  useEffect(() => {
    const filtered = purpose !== "all" || type !== "all" || bedrooms > 0 || bathrooms > 0 || parking > 0 ||
      amenities.length > 0 || query.trim().length > 2;
    if (!filtered || onlyFavorites) return;
    const timer = setTimeout(() => {
      trackImobEvent(tenant.slug, {
        type: "search",
        purpose: purpose === "all" ? "" : purpose,
        propertyType: type === "all" ? "" : type,
        bedrooms,
        bathrooms,
        parking,
        query: query.trim(),
        amenities,
        results,
      });
    }, 2000);
    return () => clearTimeout(timer);
  }, [tenant.slug, purpose, type, bedrooms, bathrooms, parking, amenities, query, onlyFavorites, results]);

  const style = { "--imob-accent": accentColor(tenant) } as CSSProperties;
  const waHref = whatsappLink(tenant, "Olá! Vi seu catálogo de imóveis e gostaria de mais informações.");
  const typeWord = type !== "all" ? TYPE_PLURAL[type] || "Imóveis" : "Imóveis";
  const purposeWord = purpose === "rent" ? " para alugar" : purpose === "season" ? " para temporada" : purpose === "sale" ? " à venda" : "";
  const single = type !== "all" ? TYPE_LABEL[type] || "Imóvel" : "Imóvel";
  const title = `${list.length} ${list.length === 1 ? single : typeWord}${purposeWord}${
    tenant.city ? ` em ${tenant.city}` : ""
  }`;
  const clear = () => {
    setPurpose("all");
    setType("all");
    setBedrooms(0);
    setBathrooms(0);
    setParking(0);
    setAmenities([]);
    setQuery("");
    setOnlyFavorites(false);
  };

  const numberSelect = (label: string, value: number, set: (n: number) => void, max = 4) => (
    <select value={value} onChange={(e) => set(Number(e.target.value))} aria-label={label} className={SELECT}>
      <option value={0}>{label}</option>
      {Array.from({ length: max }, (_, k) => k + 1).map((n) => (
        <option key={n} value={n}>
          {n}+
        </option>
      ))}
    </select>
  );

  return (
    <div style={style} className="min-h-screen bg-[#070b14] font-[family-name:var(--font-manrope)] text-slate-100">
      <style>{`
        @keyframes imob-rise{from{opacity:0;transform:translateY(24px)}to{opacity:1;transform:none}}
        @keyframes imob-kenburns{from{transform:scale(1.05)}to{transform:scale(1.18) translate(-1.5%,-1%)}}
        .imob-rise{animation:imob-rise .8s cubic-bezier(.2,.7,.2,1) both}
        .imob-card{animation:imob-rise .7s cubic-bezier(.2,.7,.2,1) both}
        .imob-kb{animation:imob-kenburns 24s ease-in-out infinite alternate}
        .imob-noscroll{scrollbar-width:none}.imob-noscroll::-webkit-scrollbar{display:none}
        @media (prefers-reduced-motion:reduce){.imob-rise,.imob-card,.imob-kb{animation:none}}
      `}</style>
      <ImobHeader tenant={tenant} base={base} />

      {/* HERO + BUSCA */}
      <section className="relative isolate overflow-hidden bg-slate-950 text-white">
        {heroPhoto && (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={heroPhoto} alt="" className="imob-kb absolute inset-0 -z-20 h-full w-full object-cover opacity-60" />
        )}
        <div
          className="absolute inset-0 -z-10"
          style={{
            background:
              "radial-gradient(ellipse at 15% 10%, color-mix(in srgb, var(--imob-accent) 45%, transparent), transparent 55%), linear-gradient(to bottom, rgba(2,6,23,.45), rgba(2,6,23,.8))",
          }}
        />
        <div className="mx-auto max-w-7xl px-4 pb-14 pt-14 sm:pb-20 sm:pt-20">
          <h1 className="imob-rise max-w-3xl text-3xl font-extrabold leading-tight tracking-tight sm:text-5xl">
            Encontre o imóvel ideal com {tenant.name}
          </h1>
          <p className="imob-rise mt-3 max-w-xl text-base text-white/80 sm:text-lg" style={{ animationDelay: ".08s" }}>
            {tenant.about ||
              `Casas, apartamentos e terrenos${tenant.city ? ` em ${tenant.city}` : ""} com atendimento direto e transparente.`}
          </p>

          <form
            onSubmit={(e) => {
              e.preventDefault();
              document.getElementById("imoveis")?.scrollIntoView({ behavior: "smooth" });
            }}
            className="imob-rise mt-8 flex max-w-4xl flex-col gap-3 rounded-[2rem] bg-white/15 p-3 ring-1 ring-white/30 backdrop-blur-xl sm:flex-row sm:items-center sm:rounded-full"
            style={{ animationDelay: ".16s" }}
          >
            <div className="flex rounded-full bg-white p-1">
              {(["sale", "rent", ...(hasSeason ? ["season" as const] : [])] as const).map((v) => (
                <button
                  key={v}
                  type="button"
                  onClick={() => setPurpose(purpose === v ? "all" : v)}
                  className={`flex-1 rounded-full px-5 py-2.5 text-sm font-bold transition ${
                    purpose === v ? "text-white" : "text-slate-700 hover:bg-slate-100"
                  }`}
                  style={purpose === v ? { background: "var(--imob-accent)" } : undefined}
                >
                  {v === "sale" ? "Comprar" : v === "rent" ? "Alugar" : "Temporada"}
                </button>
              ))}
            </div>
            <select
              value={type}
              onChange={(e) => setType(e.target.value)}
              aria-label="Tipo de imóvel"
              className="rounded-full border-0 bg-white px-5 py-3.5 text-sm font-medium text-slate-700 sm:w-52"
            >
              <option value="all">Tipo de imóvel</option>
              {types.map((t) => (
                <option key={t} value={t}>
                  {TYPE_LABEL[t] || t}
                </option>
              ))}
            </select>
            <label className="flex flex-1 items-center gap-2 rounded-full bg-white px-5 py-3.5">
              <Search className="h-4 w-4 text-slate-500" />
              <input
                value={query}
                onChange={(e) => setQuery(e.target.value)}
                placeholder="Cidade, bairro ou rua"
                className="w-full bg-transparent text-sm text-slate-800 outline-none placeholder:text-slate-400"
              />
            </label>
            <button
              type="submit"
              className="inline-flex items-center justify-center gap-2 rounded-full px-7 py-3.5 text-sm font-bold text-white shadow-lg transition hover:brightness-110"
              style={{ background: "var(--imob-accent)" }}
            >
              <Search className="h-4 w-4" /> Buscar
            </button>
          </form>
          <a href="#imoveis" className="mt-6 inline-flex items-center gap-2 text-sm font-semibold text-white/80 hover:text-white">
            Ver todos os imóveis <ArrowDown className="h-4 w-4" />
          </a>
        </div>
      </section>

      {/* BANNER DE CAMPANHA */}
      {tenant.bannerUrl && (
        <section className="mx-auto max-w-7xl px-4 pt-8">
          {(() => {
            const image = (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={tenant.bannerUrl} alt={`Campanha de ${tenant.name}`} className="max-h-80 w-full rounded-2xl object-cover" />
            );
            return tenant.bannerLink ? (
              <a href={tenant.bannerLink} target="_blank" rel="noopener noreferrer">
                {image}
              </a>
            ) : (
              image
            );
          })()}
        </section>
      )}

      {/* DESTAQUES */}
      {featured.length > 0 && (
        <section id="destaques" className="mx-auto max-w-7xl scroll-mt-20 px-4 pt-10">
          <h2 className="mb-4 flex items-center gap-2 text-xl font-extrabold">
            <Star className="h-5 w-5 fill-amber-400 text-amber-400" /> Imóveis em destaque
          </h2>
          <div className="imob-noscroll -mx-4 flex snap-x gap-5 overflow-x-auto px-4 pb-2">
            {featured.slice(0, 8).map((p, idx) => (
              <div key={p.id} className="w-[78%] shrink-0 snap-start sm:w-[300px]">
                <PropertyCard p={p} tenant={tenant} base={base} index={idx} />
              </div>
            ))}
          </div>
        </section>
      )}

      {/* FILTROS */}
      <div id="imoveis" className="sticky top-[65px] z-20 mt-8 scroll-mt-16 border-y border-white/10 bg-[#0b1020]/90 backdrop-blur-xl">
        <div className="mx-auto flex max-w-7xl flex-wrap items-center gap-2 px-4 py-3">
          <label className="flex min-w-[200px] flex-1 items-center gap-2 rounded-full border border-white/15 bg-[#0f1626] px-4 py-2 focus-within:border-[var(--imob-accent)] sm:max-w-xs">
            <Search className="h-4 w-4 text-slate-400" />
            <input
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Cidade, bairro ou rua"
              className="w-full bg-transparent text-sm outline-none placeholder:text-slate-400"
            />
            {query && (
              <button type="button" aria-label="Limpar busca" onClick={() => setQuery("")}>
                <X className="h-4 w-4 text-slate-400" />
              </button>
            )}
          </label>
          <button
            type="button"
            onClick={() => setFiltersOpen((v) => !v)}
            className={`${SELECT} inline-flex items-center gap-2 md:hidden`}
          >
            <SlidersHorizontal className="h-4 w-4" /> Filtros
          </button>
          <div className={`${filtersOpen ? "flex" : "hidden"} w-full flex-wrap items-center gap-2 md:flex md:w-auto`}>
            <select
              value={purpose}
              onChange={(e) => setPurpose(e.target.value as "all" | "sale" | "rent" | "season")}
              aria-label="Finalidade"
              className={SELECT}
              style={purpose !== "all" ? { borderColor: "var(--imob-accent)", color: "var(--imob-accent)" } : undefined}
            >
              <option value="all">Comprar ou alugar</option>
              <option value="rent">{PURPOSE_LABEL.rent}</option>
              <option value="sale">{PURPOSE_LABEL.sale}</option>
              {hasSeason && <option value="season">{PURPOSE_LABEL.season}</option>}
            </select>
            <select
              value={type}
              onChange={(e) => setType(e.target.value)}
              aria-label="Tipo"
              className={SELECT}
              style={type !== "all" ? { borderColor: "var(--imob-accent)", color: "var(--imob-accent)" } : undefined}
            >
              <option value="all">Todos os tipos</option>
              {types.map((t) => (
                <option key={t} value={t}>
                  {TYPE_LABEL[t] || t}
                </option>
              ))}
            </select>
            {numberSelect("Quartos", bedrooms, setBedrooms)}
            {numberSelect("Banheiros", bathrooms, setBathrooms)}
            {numberSelect("Vagas", parking, setParking)}
            {offered.length > 0 && (
              <select
                value=""
                onChange={(e) => {
                  const a = e.target.value;
                  if (a) setAmenities((list) => (list.includes(a) ? list.filter((x) => x !== a) : [...list, a]));
                }}
                aria-label="Comodidades"
                className={SELECT}
                style={amenities.length ? { borderColor: "var(--imob-accent)", color: "var(--imob-accent)" } : undefined}
              >
                <option value="">{amenities.length ? `Comodidades (${amenities.length})` : "Comodidades"}</option>
                {offered.map((a) => (
                  <option key={a} value={a}>
                    {amenities.includes(a) ? "✓ " : ""}
                    {AMENITY_LABEL[a]}
                  </option>
                ))}
              </select>
            )}
            {(favorites.size > 0 || onlyFavorites) && (
              <button
                type="button"
                aria-pressed={onlyFavorites}
                onClick={() => setOnlyFavorites((v) => !v)}
                className={SELECT}
                style={onlyFavorites ? { borderColor: "var(--imob-accent)", color: "var(--imob-accent)" } : undefined}
              >
                Favoritos ({properties.filter((p) => favorites.has(p.id)).length})
              </button>
            )}
            {hasFilters && (
              <button
                type="button"
                onClick={clear}
                className="px-2 text-sm font-semibold underline underline-offset-4"
                style={{ color: "var(--imob-accent)" }}
              >
                Limpar
              </button>
            )}
          </div>
          <select
            value={sort}
            onChange={(e) => setSort(e.target.value as typeof sort)}
            aria-label="Ordenar por"
            className={`${SELECT} ml-auto`}
          >
            <option value="relevance">Ordenar por</option>
            <option value="price_asc">Menor preço</option>
            <option value="price_desc">Maior preço</option>
            <option value="area_desc">Maior área</option>
          </select>
        </div>
      </div>

      {/* LISTAGEM */}
      <main className="mx-auto max-w-7xl px-4 pb-20 pt-5">
        <nav className="mb-2 text-xs text-slate-400" aria-label="Navegação">
          <a href={base || "/"} className="hover:underline">
            Início
          </a>{" "}
          › <span>Imóveis{tenant.city ? ` em ${tenant.city}` : ""}</span>
        </nav>
        <h2 className="mb-6 text-lg font-extrabold sm:text-xl">{title}</h2>

        {list.length === 0 ? (
          <p className="py-20 text-center text-slate-400">
            {properties.length === 0 ? "Nenhum imóvel publicado no momento." : "Nenhum imóvel com esses filtros."}
          </p>
        ) : (
          <div className="grid gap-x-6 gap-y-10 sm:grid-cols-2 lg:grid-cols-3">
            {list.map((p, idx) => (
              <PropertyCard key={p.id} p={p} tenant={tenant} base={base} index={idx} />
            ))}
          </div>
        )}
      </main>

      {/* CTA FINAL */}
      {waHref && (
        <section className="mx-auto mb-16 max-w-7xl px-4">
          <div
            className="relative overflow-hidden rounded-[2rem] p-8 text-white sm:p-12"
            style={{ background: "linear-gradient(135deg, var(--imob-accent), color-mix(in srgb, var(--imob-accent) 40%, #0b1220))" }}
          >
            <div className="absolute -right-16 -top-16 h-64 w-64 rounded-full bg-white/10 blur-3xl" />
            <h2 className="relative max-w-xl text-3xl font-extrabold leading-tight sm:text-4xl">
              Não achou o que procura? Vamos encontrar juntos.
            </h2>
            <p className="relative mt-3 max-w-lg text-white/80">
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
        <p className="inline-flex items-center gap-1.5 font-semibold">
          <ShieldCheck className="h-4 w-4" />
          {tenant.name}
          {tenant.creci ? ` · CRECI ${tenant.creci}${tenant.creciState ? `/${tenant.creciState}` : ""}` : ""}
        </p>
        <p className="mt-1">Catálogo por ImobGrowth</p>
        <p className="mt-1">
          <a href={`${base}/sobre`} className="underline">
            Sobre
          </a>
          {" · "}
          {tenant.teamOnSite && (
            <>
              <a href={`${base}/equipe`} className="underline">
                Equipe
              </a>
              {" · "}
            </>
          )}
          <a href={`${base}/areas`} className="underline">
            Áreas atendidas
          </a>
          {" · "}
          <a href={`${base}/blog`} className="underline">
            Blog e lançamentos
          </a>
          {" · "}
          <a href={`${base}/privacidade`} className="underline">
            Política de privacidade
          </a>
        </p>
      </footer>

      <WhatsappFab tenant={tenant} message="Olá! Vi seu catálogo de imóveis e gostaria de mais informações." />
    </div>
  );
}
