"use client";

import React, { useEffect, useRef, useState, type CSSProperties } from "react";
import { motion, useMotionValueEvent, useScroll, useSpring } from "motion/react";
import {
  Banknote,
  Building2,
  CakeSlice,
  CreditCard,
  Croissant,
  IceCreamCone,
  Instagram,
  MapPin,
  MessageCircle,
  Minus,
  Plus,
  QrCode,
  Scissors,
  ShoppingBag,
  Sparkles,
  Star,
  Utensils,
  Wallet,
} from "lucide-react";
import { LenisProvider } from "@/components/ui/lenis-provider";
import {
  GoldParticles,
  Magnetic,
  Reveal,
  RevealText,
  SpotlightCard,
  TiltCard,
} from "@/components/talentofino/aceternity";

export interface BioBlock {
  id: string;
  type: string;
  title: string;
  subtitle?: string;
  value?: string;
  url?: string;
  imageUrl?: string;
  enabled?: boolean;
}

export interface BioSiteData {
  id: string;
  slug: string;
  title: string;
  subtitle?: string | null;
  bio?: string | null;
  avatar_url?: string | null;
  template?: string;
  theme_json?: {
    bg?: string;
    accent?: string;
    titleColor?: string;
    fontFamily?: string;
    buttonStyle?: string;
    showVcard?: boolean;
    wifiSsid?: string;
    wifiPassword?: string;
    wifiSecurity?: string;
    galleryUrls?: string[];
    cardStyle?: string;
    heroVideoUrl?: string;
    heroVideoScope?: string;
    ctaPrimaryLabel?: string;
    ctaPrimaryUrl?: string;
    ctaSecondaryLabel?: string;
    ctaSecondaryUrl?: string;
    floatingWhatsapp?: string;
    statusOpen?: boolean;
    statusBadge?: string;
    statusHeadline?: string;
    statusCtaLabel?: string;
    statusCtaUrl?: string;
    statusRating?: string;
    statusFollowers?: string;
    catalogEyebrow?: string;
    catalogTitle?: string;
    catalogDescription?: string;
    catalogItems?: Array<{ title: string; description?: string; price?: string; imageUrl?: string }>;
    hoursEyebrow?: string;
    hoursTitle?: string;
    hoursRows?: Array<{ day: string; time: string }>;
    testimonialsEyebrow?: string;
    testimonialsTitle?: string;
    testimonials?: Array<{ author: string; source?: string; quote: string }>;
    finalCtaTitle?: string;
    finalCtaSubtitle?: string;
    mapAddress?: string;
    mapEmbedUrl?: string;
    footerCopyright?: string;
    orderBuilderEnabled?: boolean;
    orderBuilderMode?: string;
    orderBuilderEyebrow?: string;
    orderBuilderTitle?: string;
    orderBuilderSubtitle?: string;
    orderBuilderItems?: Array<{ category: string; name: string; price?: string }>;
    paymentMethods?: string[];
    storyEnabled?: boolean;
    storyEyebrow?: string;
    storyTitle?: string;
    storyBody?: string;
    storyImageUrl?: string;
    storyFoundingYear?: string;
    storyFounderName?: string;
    storyQuote?: string;
    storyMilestones?: Array<{ year: string; title: string }>;
  };
  blocks_json?: BioBlock[];
}

interface BioSiteClientProps {
  site: BioSiteData;
  tagCode?: string;
  apiUrl: string;
}

const BLOCK_ICONS: Record<string, string> = {
  whatsapp: "💬",
  pix: "💠",
  google_review: "⭐",
  vcard: "👤",
  wifi: "📶",
  maps: "📍",
  instagram: "📸",
  video: "🎬",
  email: "✉️",
  link: "🔗",
};

const DAY_INDEX_MAP: Array<[RegExp, number]> = [
  [/dom/i, 0],
  [/seg/i, 1],
  [/ter/i, 2],
  [/qua/i, 3],
  [/qui/i, 4],
  [/sex/i, 5],
  [/s[aá]b/i, 6],
];

const DAY_SHORT_NAMES = [
  "DOMINGO",
  "SEGUNDA",
  "TERÇA",
  "QUARTA",
  "QUINTA",
  "SEXTA",
  "SÁBADO",
];

function parseMinutes(hhmm: string): number | null {
  const m = hhmm.match(/(\d{1,2})[:h](\d{2})/);
  if (!m) return null;
  const h = Number(m[1]);
  const min = Number(m[2]);
  if (Number.isNaN(h) || Number.isNaN(min)) return null;
  return h * 60 + min;
}

function formatHHMM(mins: number): string {
  const h = String(Math.floor(mins / 60)).padStart(2, "0");
  const m = String(mins % 60).padStart(2, "0");
  return `${h}:${m}`;
}

function computeAutoStatus(
  hoursRows: Array<{ day: string; time: string }>,
  now: Date
): { isOpen: boolean; badge: string; headline: string; pillText: string } | null {
  if (!hoursRows.length) return null;

  const byDay = new Map<number, Array<{ start: number; end: number }>>();
  for (const row of hoursRows) {
    const matched = DAY_INDEX_MAP.find(([re]) => re.test(row.day));
    if (!matched) continue;
    const dayIdx = matched[1];
    if (/fechad/i.test(row.time)) continue;
    const parts = row.time.split(/[-–—]|às|ate|até/i).map((s) => s.trim());
    if (parts.length < 2) continue;
    const start = parseMinutes(parts[0]);
    const end = parseMinutes(parts[1]);
    if (start === null || end === null) continue;
    const list = byDay.get(dayIdx) || [];
    list.push({ start, end });
    byDay.set(dayIdx, list);
  }

  if (byDay.size === 0) return null;

  const today = now.getDay();
  const nowMin = now.getHours() * 60 + now.getMinutes();
  const todayRanges = (byDay.get(today) || []).sort((a, b) => a.start - b.start);

  for (const r of todayRanges) {
    if (nowMin >= r.start && nowMin < r.end) {
      const rem = r.end - nowMin;
      const remH = Math.floor(rem / 60);
      const remM = rem % 60;
      return {
        isOpen: true,
        badge: "ABERTO AGORA",
        headline: `FECHA ÀS ${formatHHMM(r.end)}`,
        pillText: `Aberto agora · fecha em ${remH > 0 ? `${remH}h ` : ""}${remM}min`,
      };
    }
  }

  const laterToday = todayRanges.find((r) => r.start > nowMin);
  if (laterToday) {
    return {
      isOpen: false,
      badge: "FECHADO NO MOMENTO",
      headline: `ABRE HOJE ÀS ${formatHHMM(laterToday.start)}`,
      pillText: `Fechado no momento · abre hoje às ${formatHHMM(laterToday.start)}`,
    };
  }

  for (let offset = 1; offset <= 7; offset += 1) {
    const nextDay = (today + offset) % 7;
    const ranges = (byDay.get(nextDay) || []).sort((a, b) => a.start - b.start);
    if (ranges.length > 0) {
      const dayLabel = offset === 1 ? "AMANHÃ" : DAY_SHORT_NAMES[nextDay];
      return {
        isOpen: false,
        badge: "FECHADO NO MOMENTO",
        headline: `ABRE ${dayLabel} ÀS ${formatHHMM(ranges[0].start)}`,
        pillText: `Fechado no momento · abre ${dayLabel.toLowerCase()} às ${formatHHMM(ranges[0].start)}`,
      };
    }
  }

  return null;
}

function AutoMarquee({
  children,
  speedSeconds = 22,
  duplicate = true,
}: {
  children: React.ReactNode;
  speedSeconds?: number;
  duplicate?: boolean;
}) {
  const [paused, setPaused] = useState(false);

  if (!duplicate) {
    return <div className="mt-4 flex gap-3 overflow-hidden">{children}</div>;
  }

  return (
    <div
      className="mt-4 relative w-full overflow-hidden [mask-image:linear-gradient(to_right,transparent,black_6%,black_94%,transparent)]"
      onMouseEnter={() => setPaused(true)}
      onMouseLeave={() => setPaused(false)}
      onTouchStart={() => setPaused(true)}
      onTouchEnd={() => setPaused(false)}
    >
      <div
        className="flex w-max gap-3 will-change-transform"
        style={{
          animation: `bioflow-marquee ${speedSeconds}s linear infinite`,
          animationPlayState: paused ? "paused" : "running",
        }}
      >
        <div className="flex shrink-0 gap-3">{children}</div>
        <div className="flex shrink-0 gap-3" aria-hidden>
          {children}
        </div>
      </div>
      <style jsx>{`
        @keyframes bioflow-marquee {
          0% {
            transform: translate3d(0, 0, 0);
          }
          100% {
            transform: translate3d(-50%, 0, 0);
          }
        }
      `}</style>
    </div>
  );
}

function getCatalogIcon(title: string, template?: string) {
  const t = title.toLowerCase();
  if (/salgad|coxinha|pastel|empada|croissant|pão|pao/.test(t)) {
    return <Croissant className="h-5 w-5" strokeWidth={2} />;
  }
  if (/bolo|torta|doce|confeit/.test(t)) {
    return <CakeSlice className="h-5 w-5" strokeWidth={2} />;
  }
  if (/açaí|acai|sorvete|milk|gelato|cupuaçu/.test(t)) {
    return <IceCreamCone className="h-5 w-5" strokeWidth={2} />;
  }
  if (/corte|barba|cabelo|sobrancelha|fade|navalha/.test(t) || template === "barbearia") {
    return <Scissors className="h-5 w-5" strokeWidth={2} />;
  }
  if (/casa|apartamento|imóvel|imovel|terreno|lote/.test(t) || template === "corretor") {
    return <Building2 className="h-5 w-5" strokeWidth={2} />;
  }
  if (/prato|almoço|jantar|pizza|burger|hambúrguer|lanche/.test(t)) {
    return <Utensils className="h-5 w-5" strokeWidth={2} />;
  }
  return <Sparkles className="h-5 w-5" strokeWidth={2} />;
}

export function BioSiteClient({ site, tagCode, apiUrl }: BioSiteClientProps) {
  const [copiedId, setCopiedId] = useState<string | null>(null);
  const [now, setNow] = useState<Date>(() => new Date());
  const [navSolid, setNavSolid] = useState(false);
  const [orderQuantities, setOrderQuantities] = useState<Record<string, number>>({});
  const [activeOrderCat, setActiveOrderCat] = useState<string>("");
  const videoRef = useRef<HTMLVideoElement>(null);
  const { scrollY, scrollYProgress } = useScroll();
  const scaleX = useSpring(scrollYProgress, { stiffness: 180, damping: 28, restDelta: 0.001 });
  useMotionValueEvent(scrollY, "change", (v) => setNavSolid(v > 80));

  useEffect(() => {
    const timer = setInterval(() => setNow(new Date()), 60000);
    return () => clearInterval(timer);
  }, []);
  const accent = site.theme_json?.accent || "#8B5CF6";
  const rawBg = (site.theme_json?.bg || "#09090B").toUpperCase();
  const bg = rawBg === "#0B0D13" ? "#09090B" : rawBg;
  const titleColor = site.theme_json?.titleColor || "#FFFFFF";
  const isTitleGradient = titleColor === "gradient";
  const fontFamily = site.theme_json?.fontFamily || "sans";
  const buttonStyle = site.theme_json?.buttonStyle || "pill";
  const showVcard = site.theme_json?.showVcard === true;
  const wifiSsid = (site.theme_json?.wifiSsid || "").trim();
  const wifiPassword = (site.theme_json?.wifiPassword || "").trim();
  const wifiSecurity = site.theme_json?.wifiSecurity || "WPA";
  const galleryUrls = Array.isArray(site.theme_json?.galleryUrls)
    ? site.theme_json!.galleryUrls.filter((u) => typeof u === "string" && u.trim().length > 0)
    : [];
  const orderBuilderEnabled = site.theme_json?.orderBuilderEnabled === true;
  const orderBuilderMode = site.theme_json?.orderBuilderMode === "booking" ? "booking" : "order";
  const orderBuilderItems = Array.isArray(site.theme_json?.orderBuilderItems)
    ? site.theme_json!.orderBuilderItems.filter((x) => x && x.name)
    : [];
  const orderCategories = Array.from(
    new Set(orderBuilderItems.map((i) => (i.category || "Geral").trim()))
  );
  const selectedOrderCategory =
    activeOrderCat && orderCategories.includes(activeOrderCat)
      ? activeOrderCat
      : orderCategories[0] || "";
  const paymentMethods = Array.isArray(site.theme_json?.paymentMethods)
    ? site.theme_json!.paymentMethods.filter((m) => typeof m === "string" && m.trim().length > 0)
    : [];
  const blocks = (site.blocks_json || []).filter((b) => b.enabled !== false);

  const fontClass =
    fontFamily === "serif"
      ? "font-serif"
      : fontFamily === "mono"
        ? "font-mono"
        : "font-sans";
  const ctaShapeClass = buttonStyle === "rounded" ? "rounded-xl" : "rounded-full";
  const primaryCtaInlineStyle =
    buttonStyle === "outline"
      ? {
          backgroundColor: "transparent",
          border: `2px solid ${accent}`,
          color: "#FFFFFF",
        }
      : buttonStyle === "glass"
        ? {
            backgroundColor: "rgba(255, 255, 255, 0.12)",
            border: "1px solid rgba(255, 255, 255, 0.25)",
            backdropFilter: "blur(12px)",
            color: "#FFFFFF",
          }
        : {
            background: `linear-gradient(135deg, ${accent} 0%, #FDE68A 100%)`,
          };

  function trackClick(blockId: string) {
    try {
      fetch(`${apiUrl}/api/bioflow/public/event`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          siteId: site.id,
          blockId,
          tagCode: tagCode || null,
          eventType: "click",
        }),
        keepalive: true,
      }).catch(() => {});
    } catch {
      // ignore analytics error
    }
  }

  function resolveHref(b: BioBlock): string | null {
    if (b.type === "vcard") {
      return `${apiUrl}/api/bioflow/public/vcard/${encodeURIComponent(site.slug)}`;
    }
    if (b.type === "whatsapp") {
      if (b.url && b.url.startsWith("http")) return b.url;
      const digits = (b.value || "").replace(/\D/g, "");
      if (!digits) return null;
      const phone = digits.startsWith("55") ? digits : `55${digits}`;
      const text = encodeURIComponent(b.subtitle || `Olá! Vim pelo BioSite de ${site.title}`);
      return `https://wa.me/${phone}?text=${text}`;
    }
    if (b.type === "instagram") {
      if (b.url && b.url.startsWith("http")) return b.url;
      const handle = (b.value || "").replace(/^@/, "").trim();
      return handle ? `https://instagram.com/${handle}` : null;
    }
    if (b.type === "email" && b.value && !b.url) {
      return `mailto:${b.value.trim()}`;
    }
    if (b.url && b.url.trim()) return b.url.trim();
    if (b.value && b.value.startsWith("http")) return b.value.trim();
    return null;
  }

  async function handleCopyBlock(b: BioBlock) {
    trackClick(b.id);
    const textToCopy = b.value || b.url || "";
    if (!textToCopy) return;
    try {
      await navigator.clipboard.writeText(textToCopy);
      setCopiedId(b.id);
      setTimeout(() => setCopiedId((cur) => (cur === b.id ? null : cur)), 2200);
    } catch {
      // ignore clipboard errors
    }
  }

  const initials = (site.title || "BF")
    .split(/\s+/)
    .slice(0, 2)
    .map((p) => p[0]?.toUpperCase() || "")
    .join("");

  const heroVideoUrl = site.theme_json?.heroVideoUrl?.trim();
  const heroVideoScope = site.theme_json?.heroVideoScope === "full" ? "full" : "hero";
  const ctaPrimaryLabel = site.theme_json?.ctaPrimaryLabel?.trim();
  const ctaPrimaryUrl = site.theme_json?.ctaPrimaryUrl?.trim();
  const ctaSecondaryLabel = site.theme_json?.ctaSecondaryLabel?.trim();
  const ctaSecondaryUrl = site.theme_json?.ctaSecondaryUrl?.trim();
  const floatingWhatsappRaw = site.theme_json?.floatingWhatsapp?.replace(/\D/g, "") || "";
  const floatingWhatsappUrl = floatingWhatsappRaw
    ? `https://wa.me/${floatingWhatsappRaw.startsWith("55") ? floatingWhatsappRaw : `55${floatingWhatsappRaw}`}?text=${encodeURIComponent(`Olá! Vim pelo BioSite de ${site.title}`)}`
    : null;
  const tj = site.theme_json || {};
  const catalogItems = Array.isArray(tj.catalogItems) ? tj.catalogItems : [];
  const hoursRows = Array.isArray(tj.hoursRows) ? tj.hoursRows : [];
  const autoStatus = computeAutoStatus(hoursRows, now);
  const statusOpen = autoStatus ? autoStatus.isOpen : Boolean(site.theme_json?.statusOpen);
  const statusBadge = site.theme_json?.statusBadge?.trim() || autoStatus?.badge;
  const statusHeadline = site.theme_json?.statusHeadline?.trim() || autoStatus?.headline;
  const statusCtaLabel = site.theme_json?.statusCtaLabel?.trim();
  const statusCtaUrl = site.theme_json?.statusCtaUrl?.trim();
  const statusRating = site.theme_json?.statusRating?.trim();
  const statusFollowers = site.theme_json?.statusFollowers?.trim();
  const showStatusCard = Boolean(statusBadge || statusHeadline || statusCtaLabel);
  const testimonials = Array.isArray(tj.testimonials) ? tj.testimonials : [];
  const mapAddress = tj.mapAddress?.trim();
  const mapSrc =
    tj.mapEmbedUrl?.trim() ||
    (mapAddress
      ? `https://maps.google.com/maps?q=${encodeURIComponent(mapAddress)}&t=h&z=17&ie=UTF8&iwloc=&output=embed`
      : "");
  const mapDirectionsUrl = mapAddress
    ? `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(mapAddress)}`
    : tj.mapEmbedUrl?.trim() || "#";

  const navAnchors = [
    ...(blocks.length > 0 ? [{ href: "#links", label: "Links" }] : []),
    ...(catalogItems.length > 0 ? [{ href: "#servicos", label: "Serviços" }] : []),
    ...(hoursRows.length > 0 ? [{ href: "#horario", label: "Horário" }] : []),
    ...(testimonials.length > 0 ? [{ href: "#avaliacoes", label: "Avaliações" }] : []),
    ...(mapSrc ? [{ href: "#local", label: "Local" }] : []),
  ];

  const primaryNavHref = ctaPrimaryUrl || floatingWhatsappUrl || "#links";

  useEffect(() => {
    const v = videoRef.current;
    if (!v) return;
    v.muted = true;
    v.play().catch(() => {});
  }, [heroVideoUrl]);

  return (
    <LenisProvider>
      <div
        id="top"
        className={`relative min-h-screen text-white flex flex-col items-center overflow-x-hidden ${fontClass}`}
        style={
          {
            "--accent": accent,
            background: `radial-gradient(circle at top, ${accent}24 0%, ${bg} 48%)`,
            backgroundColor: bg,
          } as CSSProperties
        }
      >
        {heroVideoUrl && heroVideoScope === "full" && (
          <>
            <video
              ref={videoRef}
              aria-hidden
              autoPlay
              loop
              muted
              playsInline
              preload="auto"
              className="pointer-events-none fixed inset-0 z-0 h-full w-full object-cover opacity-35"
            >
              <source src={heroVideoUrl} type="video/mp4" />
            </video>
            <div className="pointer-events-none fixed inset-0 z-0 bg-black/55" />
          </>
        )}
        <motion.div
          aria-hidden
          className="fixed top-0 left-0 right-0 z-50 h-[2.5px] origin-left"
          style={{
            scaleX,
            background: `linear-gradient(90deg, ${accent}, #FDE68A)`,
          }}
        />

        <motion.header
          initial={{ y: -60, opacity: 0 }}
          animate={{ y: 0, opacity: 1 }}
          transition={{ duration: 0.6, delay: 0.15 }}
          className={`fixed inset-x-0 top-0 z-40 transition-colors duration-300 ${
            navSolid ? "border-b border-white/10 backdrop-blur-xl" : ""
          }`}
          style={{ backgroundColor: navSolid ? `${bg}CC` : "transparent" }}
        >
          <nav className="mx-auto flex max-w-6xl items-center justify-between px-6 py-4">
            <a href="#top" className="flex items-center gap-3">
              <span
                className="flex h-10 w-10 items-center justify-center overflow-hidden rounded-full border"
                style={{ borderColor: `${accent}88`, backgroundColor: `${accent}22` }}
              >
                {site.avatar_url ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img src={site.avatar_url} alt={site.title} className="h-full w-full object-cover" />
                ) : (
                  <span className="text-xs font-extrabold">{initials}</span>
                )}
              </span>
              <span className="text-lg font-black uppercase tracking-wide">
                {site.title}
              </span>
            </a>

            {navAnchors.length > 0 && (
              <ul className="hidden items-center gap-7 text-sm text-zinc-400 lg:flex">
                {navAnchors.map((l) => (
                  <li key={l.href}>
                    <a href={l.href} className="transition-colors hover:text-white">
                      {l.label}
                    </a>
                  </li>
                ))}
              </ul>
            )}

            <a
              href={primaryNavHref}
              target={primaryNavHref.startsWith("#") ? "_self" : "_blank"}
              rel="noopener noreferrer"
              onClick={() => trackClick("navbar_cta")}
              className="rounded-full px-5 py-2 text-sm font-bold text-zinc-950 transition-transform hover:scale-105"
              style={{
                background: `linear-gradient(135deg, ${accent} 0%, #FDE68A 100%)`,
              }}
            >
              {ctaPrimaryLabel ? ctaPrimaryLabel.split(" ").slice(0, 1).join(" ") : "Contato"}
            </a>
          </nav>
        </motion.header>

        <section className="relative flex min-h-[100svh] w-full items-center justify-center overflow-hidden px-4 pt-20 pb-10">
          {heroVideoUrl && heroVideoScope !== "full" && (
            <video
              ref={videoRef}
              aria-hidden
              autoPlay
              loop
              muted
              playsInline
              preload="auto"
              className="pointer-events-none absolute inset-0 h-full w-full object-cover opacity-50"
            >
              <source src={heroVideoUrl} type="video/mp4" />
            </video>
          )}
          {heroVideoScope !== "full" && (
            <>
              <div className="pointer-events-none absolute inset-0 bg-black/40" />
              <div
                className="pointer-events-none absolute inset-0"
                style={{
                  background: `linear-gradient(to bottom, transparent 0%, transparent 55%, ${bg} 100%)`,
                }}
              />
            </>
          )}
          <GoldParticles count={24} />

          <div className="relative z-10 mx-auto flex max-w-4xl flex-col items-center text-center">
            <motion.div
              initial={{ opacity: 0, scale: 0.65, rotate: -6 }}
              animate={{ opacity: 1, scale: 1, rotate: 0 }}
              transition={{ duration: 0.85, ease: [0.22, 1, 0.36, 1] }}
              className="relative mb-6"
            >
              <span
                aria-hidden
                className="absolute -inset-3 rounded-full blur-2xl opacity-45 animate-pulse"
                style={{ backgroundColor: accent }}
              />
              {site.avatar_url ? (
                // eslint-disable-next-line @next/next/no-img-element
                <img
                  src={site.avatar_url}
                  alt={site.title}
                  className="relative h-28 w-28 sm:h-32 sm:w-32 rounded-full object-cover border-2 shadow-2xl"
                  style={{ borderColor: accent }}
                />
              ) : (
                <div
                  className="relative h-28 w-28 sm:h-32 sm:w-32 rounded-full flex items-center justify-center text-4xl font-extrabold border-2 shadow-2xl"
                  style={{
                    borderColor: accent,
                    backgroundColor: `${accent}22`,
                    color: "#fff",
                  }}
                >
                  {initials}
                </div>
              )}
            </motion.div>

            <RevealText
              as="h1"
              text={site.title}
              className="text-5xl sm:text-7xl md:text-8xl font-black tracking-tight text-center uppercase"
              wordClassName={isTitleGradient ? "bg-clip-text text-transparent" : undefined}
              wordStyle={
                isTitleGradient
                  ? { backgroundImage: `linear-gradient(135deg, ${accent} 0%, #FDE68A 100%)` }
                  : { color: titleColor }
              }
            />
            {(site.subtitle || statusFollowers || mapAddress) && (
              <Reveal delay={0.12} y={14}>
                <div className="mt-5 flex flex-wrap items-center justify-center gap-x-5 gap-y-2 text-xs sm:text-sm text-zinc-300">
                  {site.subtitle && (
                    <span className="inline-flex items-center gap-1.5">
                      <Star className="h-4 w-4 fill-current text-[#F5C542]" />
                      <span className="font-semibold text-white">{site.subtitle}</span>
                    </span>
                  )}
                  {statusFollowers && (
                    <span className="inline-flex items-center gap-1.5">
                      <Instagram className="h-4 w-4" style={{ color: accent }} />
                      <span>{statusFollowers}</span>
                    </span>
                  )}
                  {mapAddress && (
                    <span className="inline-flex items-center gap-1.5">
                      <MapPin className="h-4 w-4" style={{ color: accent }} />
                      <span>{mapAddress}</span>
                    </span>
                  )}
                </div>
              </Reveal>
            )}
            {(autoStatus || statusBadge) && (
              <Reveal delay={0.15} y={12}>
                <div
                  className={`mt-4 inline-flex items-center gap-2 rounded-full border px-4 py-1.5 text-xs font-semibold ${
                    statusOpen
                      ? "border-emerald-500/35 bg-emerald-500/10 text-emerald-400"
                      : "border-amber-500/35 bg-amber-500/10 text-amber-300"
                  }`}
                >
                  <span
                    className="h-2 w-2 rounded-full animate-pulse"
                    style={{ backgroundColor: statusOpen ? "#10B981" : "#F59E0B" }}
                  />
                  <span>
                    {autoStatus?.pillText ||
                      (statusOpen
                        ? "Aberto agora"
                        : statusHeadline
                          ? `Fechado no momento · ${statusHeadline.toLowerCase()}`
                          : statusBadge)}
                  </span>
                </div>
              </Reveal>
            )}
            {site.bio && (
              <Reveal delay={0.18} y={14}>
                <p className="mt-5 text-base sm:text-xl text-zinc-300 text-center leading-relaxed max-w-xl">
                  {site.bio}
                </p>
              </Reveal>
            )}

            {(ctaPrimaryLabel || ctaSecondaryLabel || showVcard) && (
              <Reveal delay={0.24} y={16} className="mt-8 w-full">
                <div className="flex flex-wrap items-center justify-center gap-4 w-full">
                  {ctaPrimaryLabel && (
                    <Magnetic>
                      <motion.a
                        whileTap={{ scale: 0.96 }}
                        href={ctaPrimaryUrl || "#"}
                        target="_blank"
                        rel="noopener noreferrer"
                        onClick={() => trackClick("hero_cta_primary")}
                        className={`inline-flex items-center justify-center gap-2.5 ${ctaShapeClass} px-8 py-4 text-base font-bold text-zinc-950 shadow-xl transition hover:brightness-110`}
                        style={primaryCtaInlineStyle}
                      >
                        <MessageCircle className="h-5 w-5 shrink-0" strokeWidth={2.2} />
                        <span>{ctaPrimaryLabel}</span>
                      </motion.a>
                    </Magnetic>
                  )}
                  {ctaSecondaryLabel && (
                    <Magnetic>
                      <motion.a
                        whileTap={{ scale: 0.96 }}
                        href={ctaSecondaryUrl || "#"}
                        target="_blank"
                        rel="noopener noreferrer"
                        onClick={() => trackClick("hero_cta_secondary")}
                        className={`inline-flex items-center justify-center gap-2.5 ${ctaShapeClass} border border-white/15 bg-black/55 backdrop-blur-md px-8 py-4 text-base font-semibold text-white transition hover:bg-white/10`}
                      >
                        <Instagram className="h-5 w-5 shrink-0" strokeWidth={2.2} />
                        <span>{ctaSecondaryLabel}</span>
                      </motion.a>
                    </Magnetic>
                  )}
                  {showVcard && (
                    <Magnetic>
                      <motion.a
                        whileTap={{ scale: 0.96 }}
                        href={`${apiUrl}/api/bioflow/public/vcard/${site.slug}`}
                        onClick={() => trackClick("hero_vcard")}
                        className={`inline-flex items-center justify-center gap-2 ${ctaShapeClass} border border-white/20 bg-white/10 backdrop-blur-md px-7 py-4 text-base font-semibold text-white transition hover:bg-white/15`}
                      >
                        <span>📇</span>
                        <span>Salvar na Agenda</span>
                      </motion.a>
                    </Magnetic>
                  )}
                </div>
              </Reveal>
            )}

            <motion.a
              href={showStatusCard ? "#status" : "#links"}
              aria-label="Rolar para baixo"
              animate={{ y: [0, 8, 0] }}
              transition={{ duration: 1.8, repeat: Infinity, ease: "easeInOut" }}
              className="mt-12 text-zinc-400/75 text-2xl select-none hover:text-white"
            >
              ⌄
            </motion.a>
          </div>
        </section>

        <div id="status" className="relative z-10 w-full max-w-3xl px-4 flex flex-col items-center pb-16">

        {showStatusCard && (
          <Reveal delay={0.28} className="mt-6 w-full">
            <SpotlightCard className="!bg-[#0F0D0B]/85 !border-[#F5C542]/30 !p-6 text-center shadow-2xl">
              {statusBadge && (
                <div className="inline-flex items-center gap-2 text-[11px] font-semibold tracking-[0.2em] uppercase text-zinc-300">
                  <span
                    className="h-2 w-2 rounded-full animate-pulse"
                    style={{ backgroundColor: statusOpen ? "#10B981" : "#D4AF37" }}
                  />
                  <span>{statusBadge}</span>
                </div>
              )}
              {statusHeadline && (
                <h2 className="mt-2 text-2xl font-extrabold tracking-tight uppercase text-white">
                  {statusHeadline}
                </h2>
              )}
              {statusCtaLabel && (
                <div className="mt-4">
                  <Magnetic>
                    <motion.a
                      whileTap={{ scale: 0.96 }}
                      href={statusCtaUrl || floatingWhatsappUrl || "#"}
                      target="_blank"
                      rel="noopener noreferrer"
                      onClick={() => trackClick("status_card_cta")}
                      className="inline-flex items-center justify-center gap-2 rounded-full px-6 py-2.5 text-sm font-bold text-zinc-950 shadow-lg transition hover:brightness-110"
                      style={{
                        background: `linear-gradient(135deg, ${accent} 0%, #FDE68A 100%)`,
                      }}
                    >
                      <MessageCircle className="h-4 w-4 shrink-0" strokeWidth={2.2} />
                      <span>{statusCtaLabel}</span>
                    </motion.a>
                  </Magnetic>
                </div>
              )}
              {(statusRating || statusFollowers) && (
                <div className="mt-4 flex flex-wrap items-center justify-center gap-4 text-xs text-zinc-400">
                  {statusRating && (
                    <span className="inline-flex items-center gap-1.5">
                      <Star className="h-3.5 w-3.5 fill-current" style={{ color: accent }} />
                      <span>{statusRating}</span>
                    </span>
                  )}
                  {statusFollowers && (
                    <span className="inline-flex items-center gap-1.5">
                      <Instagram className="h-3.5 w-3.5" style={{ color: accent }} />
                      <span>{statusFollowers}</span>
                    </span>
                  )}
                </div>
              )}
            </SpotlightCard>
          </Reveal>
        )}

        {wifiSsid && (
          <Reveal className="mt-6 w-full" y={16}>
            <SpotlightCard
              className="w-full rounded-2xl border border-white/12 bg-black/50 backdrop-blur-md p-5"
            >
              <div className="flex flex-wrap items-center justify-between gap-4">
                <div className="flex items-center gap-3">
                  <div
                    className="flex h-11 w-11 items-center justify-center rounded-xl text-xl"
                    style={{ backgroundColor: `${accent}22`, border: `1px solid ${accent}44` }}
                  >
                    📶
                  </div>
                  <div>
                    <p className="text-[11px] font-bold uppercase tracking-widest text-zinc-400">
                      Wi-Fi da Loja ({wifiSecurity === "nopass" ? "Aberta" : wifiSecurity})
                    </p>
                    <p className="text-base font-bold text-white">{wifiSsid}</p>
                    {wifiPassword && (
                      <p className="text-xs text-zinc-300 font-mono mt-0.5">
                        Senha: <span className="font-semibold text-white">{wifiPassword}</span>
                      </p>
                    )}
                  </div>
                </div>
                {wifiPassword && (
                  <button
                    type="button"
                    onClick={() => {
                      navigator.clipboard?.writeText(wifiPassword);
                      setCopiedId("wifi_store");
                      setTimeout(() => setCopiedId((cur) => (cur === "wifi_store" ? null : cur)), 2200);
                    }}
                    className={`${ctaShapeClass} px-4 py-2 text-xs font-bold text-zinc-950 transition hover:brightness-110`}
                    style={{ backgroundColor: accent }}
                  >
                    {copiedId === "wifi_store" ? "Senha Copiada!" : "Copiar Senha"}
                  </button>
                )}
              </div>
            </SpotlightCard>
          </Reveal>
        )}

        <div id="links" className="mt-10 w-full flex flex-col gap-3.5">
          {blocks.map((block, idx) => {
            const icon = BLOCK_ICONS[block.type] || "🔗";
            const isCopyable = block.type === "pix" || block.type === "wifi";
            const href = isCopyable ? null : resolveHref(block);
            const copied = isCopyable && copiedId === block.id;

            const brandColor =
              block.type === "whatsapp"
                ? "#25D366"
                : block.type === "instagram"
                  ? "#E1306C"
                  : block.type === "google_review"
                    ? "#F59E0B"
                    : block.type === "pix"
                      ? "#14B8A6"
                      : block.type === "wifi"
                        ? "#38BDF8"
                        : block.type === "maps"
                          ? "#10B981"
                          : block.type === "video"
                            ? "#EC4899"
                            : accent;

            const tileGradient =
              block.type === "whatsapp"
                ? "linear-gradient(135deg, #059669 0%, #25D366 60%, #047857 100%)"
                : block.type === "instagram"
                  ? "linear-gradient(135deg, #833AB4 0%, #FD1D1D 52%, #FCAF45 100%)"
                  : block.type === "google_review"
                    ? "linear-gradient(135deg, #1E293B 0%, #2563EB 55%, #F59E0B 100%)"
                    : block.type === "pix"
                      ? "linear-gradient(135deg, #0F766E 0%, #14B8A6 55%, #2DD4BF 100%)"
                      : block.type === "wifi"
                        ? "linear-gradient(135deg, #0369A1 0%, #0EA5E9 55%, #38BDF8 100%)"
                        : `linear-gradient(135deg, ${accent}CC 0%, ${accent}55 100%)`;

            const cardInner = (
              <>
                {/* Ambient left-to-right brand aura */}
                <div
                  className="pointer-events-none absolute inset-0 opacity-40 group-hover:opacity-80 transition-opacity duration-500"
                  style={{
                    background: `radial-gradient(circle at 12% 50%, ${brandColor}24 0%, transparent 55%)`,
                  }}
                />
                {/* Shimmer light sweep on hover */}
                <div className="pointer-events-none absolute inset-0 -translate-x-full group-hover:translate-x-full transition-transform duration-700 ease-out bg-gradient-to-r from-transparent via-white/[0.08] to-transparent" />

                {/* Left visual tile */}
                <div className="relative z-10 p-2 shrink-0">
                  <div
                    className="relative h-14 w-14 rounded-xl overflow-hidden flex items-center justify-center shadow-md ring-1 ring-white/15"
                    style={{ background: block.imageUrl ? "#18181B" : tileGradient }}
                  >
                    {block.imageUrl ? (
                      // eslint-disable-next-line @next/next/no-img-element
                      <img
                        src={block.imageUrl}
                        alt={block.title}
                        className="h-full w-full object-cover transition-transform duration-500 group-hover:scale-110"
                      />
                    ) : block.type === "whatsapp" ? (
                      <svg viewBox="0 0 32 32" className="h-7 w-7 fill-white drop-shadow">
                        <path d="M16.02 3C8.84 3 3 8.84 3 16.02c0 2.3.6 4.54 1.74 6.51L3 29l6.65-1.74a12.96 12.96 0 0 0 6.37 1.66h.01c7.17 0 13.01-5.84 13.01-13.02C29.04 8.84 23.2 3 16.02 3zm4.83 18.23c-.22.63-1.29 1.2-1.79 1.26-.46.06-1.05.09-1.7-.11-.4-.13-.91-.3-1.57-.58-2.76-1.19-4.56-3.98-4.7-4.17-.14-.19-1.12-1.49-1.12-2.84 0-1.35.71-2.01.96-2.29.25-.28.55-.35.73-.35h.52c.17 0 .4-.06.62.47.22.54.76 1.86.83 1.99.07.14.11.3.02.48-.09.18-.14.3-.28.46-.14.16-.29.36-.42.48-.14.13-.28.28-.12.55.16.27.71 1.17 1.53 1.9 1.05.94 1.93 1.23 2.21 1.37.28.14.44.11.6-.07.16-.18.69-.8.88-1.08.19-.28.37-.23.62-.14.25.09 1.6.75 1.87.89.27.14.45.21.52.32.07.11.07.65-.15 1.28z" />
                      </svg>
                    ) : block.type === "instagram" ? (
                      <svg viewBox="0 0 24 24" className="h-7 w-7 fill-none stroke-white stroke-[2] drop-shadow">
                        <rect x="3" y="3" width="18" height="18" rx="5" />
                        <circle cx="12" cy="12" r="4" />
                        <circle cx="17.5" cy="6.5" r="1" className="fill-white stroke-none" />
                      </svg>
                    ) : block.type === "google_review" ? (
                      <svg viewBox="0 0 24 24" className="h-7 w-7 drop-shadow">
                        <path fill="#FBBF24" d="M12 2.5l2.9 5.88 6.49.94-4.7 4.58 1.11 6.46L12 17.3l-5.8 3.06 1.11-6.46-4.7-4.58 6.49-.94L12 2.5z" />
                      </svg>
                    ) : block.type === "wifi" ? (
                      <svg viewBox="0 0 24 24" className="h-7 w-7 fill-none stroke-white stroke-[2.2] stroke-linecap-round drop-shadow">
                        <path d="M5 12.55a11 11 0 0 1 14.08 0" />
                        <path d="M8.53 16.11a6 6 0 0 1 6.95 0" />
                        <circle cx="12" cy="19.5" r="1" className="fill-white" />
                      </svg>
                    ) : block.type === "pix" ? (
                      <svg viewBox="0 0 24 24" className="h-7 w-7 fill-white drop-shadow">
                        <path d="M12 2l4.2 4.2-2.1 2.1L12 6.2 9.9 8.3 7.8 6.2 12 2zm0 20l-4.2-4.2 2.1-2.1L12 17.8l2.1-2.1 2.1 2.1L12 22zM2 12l4.2-4.2 2.1 2.1L6.2 12l2.1 2.1-2.1 2.1L2 12zm20 0l-4.2 4.2-2.1-2.1 2.1-2.1-2.1-2.1 2.1-2.1L22 12z" />
                      </svg>
                    ) : (
                      <span className="text-2xl drop-shadow">{icon}</span>
                    )}
                  </div>
                </div>

                {/* Middle text */}
                <div className="relative z-10 min-w-0 flex-1 pr-2">
                  <div className="flex items-center gap-2">
                    {block.type === "whatsapp" && (
                      <span className="relative flex h-2 w-2 shrink-0">
                        <span className="animate-ping absolute inline-flex h-full w-full rounded-full bg-emerald-400 opacity-75" />
                        <span className="relative inline-flex rounded-full h-2 w-2 bg-emerald-400" />
                      </span>
                    )}
                    <span className="text-[14.5px] font-extrabold tracking-tight text-white truncate">
                      {block.title}
                    </span>
                  </div>
                  <div className="text-xs text-zinc-400 truncate mt-0.5">
                    {copied
                      ? "✓ Copiado para a área de transferência!"
                      : block.subtitle || (isCopyable ? block.value || "Toque para copiar" : "")}
                  </div>
                </div>

                {/* Right action pill */}
                <div className="relative z-10 pr-3.5 shrink-0">
                  {isCopyable ? (
                    <span
                      className="inline-flex items-center gap-1.5 rounded-xl px-3 py-1.5 text-[11px] font-extrabold tracking-wide transition-all"
                      style={{
                        backgroundColor: copied ? "#10B98133" : `${brandColor}24`,
                        color: copied ? "#34D399" : brandColor,
                        border: `1px solid ${copied ? "#10B98155" : `${brandColor}45`}`,
                      }}
                    >
                      {copied ? "✓ Copiado" : "Copiar"}
                    </span>
                  ) : block.type === "whatsapp" ? (
                    <span
                      className="inline-flex items-center gap-1 rounded-xl px-3 py-1.5 text-[11px] font-extrabold transition-all group-hover:scale-105"
                      style={{
                        backgroundColor: `${brandColor}22`,
                        color: "#4ADE80",
                        border: `1px solid ${brandColor}45`,
                      }}
                    >
                      Chamar <span className="transition-transform group-hover:translate-x-0.5">→</span>
                    </span>
                  ) : (
                    <span
                      className="flex h-8 w-8 items-center justify-center rounded-full border border-white/10 bg-white/[0.04] text-sm font-bold transition-all group-hover:translate-x-0.5 group-hover:border-white/25"
                      style={{ color: brandColor }}
                    >
                      →
                    </span>
                  )}
                </div>
              </>
            );

            const sharedClass =
              "group relative w-full min-h-[72px] rounded-2xl border border-white/10 bg-[#100E0C]/90 hover:bg-[#171411] hover:border-white/20 backdrop-blur-md overflow-hidden transition-all duration-300 flex items-center text-left shadow-[0_8px_30px_rgba(0,0,0,0.35)]";

            if (isCopyable) {
              return (
                <motion.button
                  key={block.id}
                  type="button"
                  initial={{ opacity: 0, y: 16 }}
                  whileInView={{ opacity: 1, y: 0 }}
                  viewport={{ once: true, margin: "-40px" }}
                  transition={{ duration: 0.42, delay: idx * 0.05, ease: [0.22, 1, 0.36, 1] }}
                  whileHover={{ y: -2, scale: 1.01 }}
                  whileTap={{ scale: 0.985 }}
                  onClick={() => handleCopyBlock(block)}
                  className={sharedClass}
                >
                  {cardInner}
                </motion.button>
              );
            }

            return (
              <motion.a
                key={block.id}
                initial={{ opacity: 0, y: 16 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true, margin: "-40px" }}
                transition={{ duration: 0.42, delay: idx * 0.05, ease: [0.22, 1, 0.36, 1] }}
                whileHover={{ y: -2, scale: 1.01 }}
                whileTap={{ scale: 0.985 }}
                href={href || "#"}
                target={block.type === "vcard" ? "_self" : "_blank"}
                rel="noopener noreferrer"
                onClick={() => trackClick(block.id)}
                className={sharedClass}
              >
                {cardInner}
              </motion.a>
            );
          })}
        </div>

        {galleryUrls.length > 0 && (
          <section className="mt-14 w-full">
            <Reveal y={14}>
              <p
                className="text-center text-xs font-bold uppercase tracking-[0.22em]"
                style={{ color: accent }}
              >
                GALERIA & PORTFÓLIO
              </p>
              <h2 className="mt-2 text-center text-2xl sm:text-3xl font-black uppercase tracking-tight text-white">
                NOSSO TRABALHO
              </h2>
            </Reveal>
            <div className="mt-6 flex gap-4 overflow-x-auto pb-2 snap-x snap-mandatory [scrollbar-width:none] [&::-webkit-scrollbar]:hidden">
              {galleryUrls.map((url, idx) => (
                <div
                  key={`${url}-${idx}`}
                  className="snap-center shrink-0 w-64 sm:w-72 h-72 rounded-2xl overflow-hidden border border-white/10 bg-black/40"
                >
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img
                    src={url}
                    alt={`${site.title} foto ${idx + 1}`}
                    className="h-full w-full object-cover transition duration-500 hover:scale-105"
                  />
                </div>
              ))}
            </div>
          </section>
        )}

        {catalogItems.length > 0 && (
          <Reveal className="mt-20 w-full">
            <section id="servicos" className="w-full scroll-mt-24">
              {tj.catalogEyebrow && (
                <div className="text-[11px] font-bold tracking-[0.2em] uppercase" style={{ color: accent }}>
                  {tj.catalogEyebrow}
                </div>
              )}
              <RevealText
                text={tj.catalogTitle || "NOSSOS SERVIÇOS"}
                className="mt-1 text-2xl font-black tracking-tight uppercase text-white"
              />
              {tj.catalogDescription && (
                <p className="mt-2 text-xs text-zinc-400 leading-relaxed">
                  {tj.catalogDescription}
                </p>
              )}
              <AutoMarquee speedSeconds={Math.max(16, catalogItems.length * 6)} duplicate={catalogItems.length > 1}>
                {catalogItems.map((item, idx) => (
                  <TiltCard
                    key={`${item.title}-${idx}`}
                    className="shrink-0 w-[210px] rounded-2xl border border-white/10 bg-[#12100E] overflow-hidden shadow-lg group flex flex-col"
                  >
                    <div className="relative h-44 w-full overflow-hidden">
                      {item.imageUrl ? (
                        // eslint-disable-next-line @next/next/no-img-element
                        <img
                          src={item.imageUrl}
                          alt={item.title}
                          className="h-full w-full object-cover transition-transform duration-500 group-hover:scale-105"
                        />
                      ) : (
                        <div
                          className="h-full w-full flex items-center justify-center text-2xl font-bold"
                          style={{ backgroundColor: `${accent}18`, color: accent }}
                        >
                          ✨
                        </div>
                      )}
                      <div
                        className="pointer-events-none absolute inset-x-0 bottom-0 h-20"
                        style={{
                          background: "linear-gradient(to top, #12100E 0%, transparent 100%)",
                        }}
                      />
                      <div
                        className="absolute top-3 left-3 h-10 w-10 rounded-xl flex items-center justify-center text-zinc-950 shadow-lg"
                        style={{
                          background: `linear-gradient(135deg, ${accent} 0%, #FDE68A 100%)`,
                        }}
                      >
                        {getCatalogIcon(item.title, site.template)}
                      </div>
                      <div className="absolute inset-x-3 bottom-2.5 flex items-end justify-between gap-2">
                        <div className="text-sm font-black uppercase tracking-tight text-white leading-tight">
                          {item.title}
                        </div>
                        {item.price && (
                          <span
                            className="shrink-0 rounded-md px-1.5 py-0.5 text-[10px] font-bold text-zinc-950"
                            style={{ backgroundColor: accent }}
                          >
                            {item.price}
                          </span>
                        )}
                      </div>
                    </div>
                    {item.description && (
                      <div className="p-3.5 pt-2 text-xs text-zinc-400 leading-relaxed">
                        {item.description}
                      </div>
                    )}
                  </TiltCard>
                ))}
              </AutoMarquee>
            </section>
          </Reveal>
        )}

        {orderBuilderEnabled && orderBuilderItems.length > 0 && (() => {
          const visibleItems = orderBuilderItems.filter(
            (i) => (i.category || "Geral").trim() === selectedOrderCategory
          );
          const selectedEntries = orderBuilderItems
            .map((item) => {
              const key = `${item.category}::${item.name}`;
              return { item, qty: orderQuantities[key] || 0 };
            })
            .filter((e) => e.qty > 0);
          const totalCount = selectedEntries.reduce((sum, e) => sum + e.qty, 0);
          const totalValue = selectedEntries.reduce((sum, e) => {
            const num = parseFloat(
              (e.item.price || "").replace(/[^\d,.-]/g, "").replace(",", ".")
            );
            return sum + (Number.isFinite(num) ? num * e.qty : 0);
          }, 0);
          const waBase =
            floatingWhatsappRaw
              ? `https://wa.me/${floatingWhatsappRaw.startsWith("55") ? floatingWhatsappRaw : `55${floatingWhatsappRaw}`}`
              : ctaPrimaryUrl || "#";
          const waLines = selectedEntries.map(
            (e) =>
              `• ${e.qty}x ${e.item.name}${e.item.price ? ` (${e.item.price})` : ""}`
          );
          const waHeader =
            orderBuilderMode === "booking"
              ? `Olá! Gostaria de agendar em *${site.title}*:`
              : `Olá! Gostaria de fazer este pedido em *${site.title}*:`;
          const waMessage = encodeURIComponent(
            `${waHeader}\n\n${waLines.join("\n")}${totalValue > 0 ? `\n\nTotal estimado: R$ ${totalValue.toFixed(2).replace(".", ",")}` : ""}`
          );
          const waHref =
            waBase.includes("wa.me")
              ? `${waBase}${waBase.includes("?") ? "&" : "?"}text=${waMessage}`
              : waBase;

          return (
            <Reveal className="mt-20 w-full">
              <section id="pedido" className="w-full scroll-mt-24 text-left">
                <div className="text-[11px] font-bold tracking-[0.2em] uppercase" style={{ color: accent }}>
                  {site.theme_json?.orderBuilderEyebrow ||
                    (orderBuilderMode === "booking" ? "AGENDE JÁ" : "PEÇA JÁ")}
                </div>
                <RevealText
                  text={
                    site.theme_json?.orderBuilderTitle ||
                    (orderBuilderMode === "booking" ? "AGENDE SEU CORTE" : "MONTE SEU PEDIDO")
                  }
                  className="mt-1 text-2xl sm:text-3xl font-black tracking-tight uppercase text-white"
                />
                {site.theme_json?.orderBuilderSubtitle && (
                  <p className="mt-2 text-xs sm:text-sm text-zinc-400 leading-relaxed max-w-xl">
                    {site.theme_json.orderBuilderSubtitle}
                  </p>
                )}

                <div className="mt-6 rounded-3xl border border-white/10 bg-[#0E0D0B] p-4 sm:p-5 shadow-2xl">
                  {orderCategories.length > 1 && (
                    <div className="flex flex-wrap gap-2 pb-4 border-b border-white/[0.07]">
                      {orderCategories.map((cat) => {
                        const active = cat === selectedOrderCategory;
                        return (
                          <button
                            key={cat}
                            type="button"
                            onClick={() => setActiveOrderCat(cat)}
                            className={`inline-flex items-center gap-2 rounded-full px-4 py-2 text-xs font-bold transition ${
                              active
                                ? "text-zinc-950 shadow-md"
                                : "border border-white/10 bg-white/[0.04] text-zinc-300 hover:bg-white/[0.08]"
                            }`}
                            style={
                              active
                                ? { background: `linear-gradient(135deg, ${accent} 0%, #FDE68A 100%)` }
                                : undefined
                            }
                          >
                            <span className="scale-75">{getCatalogIcon(cat, site.template)}</span>
                            <span>{cat}</span>
                          </button>
                        );
                      })}
                    </div>
                  )}

                  <div className="divide-y divide-white/[0.07]">
                    {visibleItems.map((item) => {
                      const key = `${item.category}::${item.name}`;
                      const qty = orderQuantities[key] || 0;
                      return (
                        <div key={key} className="flex items-center justify-between gap-3 py-3.5">
                          <div className="min-w-0">
                            <div className="text-sm font-bold text-white truncate">{item.name}</div>
                            {item.price && (
                              <div className="text-xs text-zinc-400 mt-0.5">{item.price}</div>
                            )}
                          </div>
                          <div className="flex items-center gap-2.5 shrink-0">
                            <button
                              type="button"
                              aria-label="Diminuir"
                              onClick={() =>
                                setOrderQuantities((prev) => ({
                                  ...prev,
                                  [key]: Math.max(0, (prev[key] || 0) - 1),
                                }))
                              }
                              className="h-8 w-8 rounded-full border border-white/12 bg-white/[0.04] flex items-center justify-center text-zinc-300 hover:bg-white/10 transition"
                            >
                              <Minus className="h-3.5 w-3.5" />
                            </button>
                            <span className="w-5 text-center text-sm font-bold tabular-nums text-white">
                              {qty}
                            </span>
                            <button
                              type="button"
                              aria-label="Adicionar"
                              onClick={() =>
                                setOrderQuantities((prev) => ({
                                  ...prev,
                                  [key]: (prev[key] || 0) + 1,
                                }))
                              }
                              className="h-8 w-8 rounded-full flex items-center justify-center text-zinc-950 font-bold shadow transition hover:brightness-110"
                              style={{
                                background: `linear-gradient(135deg, ${accent} 0%, #FDE68A 100%)`,
                              }}
                            >
                              <Plus className="h-3.5 w-3.5" />
                            </button>
                          </div>
                        </div>
                      );
                    })}
                  </div>

                  <div className="mt-2 pt-4 border-t border-white/[0.07] flex flex-wrap items-center justify-between gap-3">
                    <div className="inline-flex items-center gap-2 text-xs text-zinc-400">
                      <ShoppingBag className="h-4 w-4" style={{ color: accent }} />
                      {totalCount === 0 ? (
                        <span>Nenhum item adicionado ainda</span>
                      ) : (
                        <span className="text-zinc-200 font-semibold">
                          {totalCount} {totalCount === 1 ? "item" : "itens"}
                          {totalValue > 0
                            ? ` · R$ ${totalValue.toFixed(2).replace(".", ",")}`
                            : ""}
                        </span>
                      )}
                    </div>
                    <a
                      href={totalCount > 0 ? waHref : undefined}
                      target="_blank"
                      rel="noopener noreferrer"
                      onClick={(e) => {
                        if (totalCount === 0) {
                          e.preventDefault();
                          return;
                        }
                        trackClick("order_builder_whatsapp");
                      }}
                      className={`inline-flex items-center gap-2 rounded-full px-5 py-2.5 text-xs font-bold transition ${
                        totalCount > 0
                          ? "text-zinc-950 shadow-lg hover:brightness-110"
                          : "bg-white/[0.06] text-zinc-500 cursor-not-allowed"
                      }`}
                      style={
                        totalCount > 0
                          ? { background: `linear-gradient(135deg, ${accent} 0%, #FDE68A 100%)` }
                          : undefined
                      }
                    >
                      <MessageCircle className="h-4 w-4" />
                      <span>
                        {orderBuilderMode === "booking"
                          ? "Enviar agendamento no WhatsApp"
                          : "Enviar pedido no WhatsApp"}
                      </span>
                    </a>
                  </div>
                </div>
              </section>
            </Reveal>
          );
        })()}

        {hoursRows.length > 0 && (
          <Reveal className="mt-20 w-full">
            <section id="horario" className="w-full text-center scroll-mt-24">
              {tj.hoursEyebrow && (
                <div className="text-[11px] font-bold tracking-[0.2em] uppercase" style={{ color: accent }}>
                  {tj.hoursEyebrow}
                </div>
              )}
              <RevealText
                text={tj.hoursTitle || "HORÁRIO DE ATENDIMENTO"}
                className="mt-1 text-2xl font-black tracking-tight uppercase text-white"
              />
              <div className="mt-5 w-full rounded-2xl border border-white/10 bg-[#0E0D0B] overflow-hidden divide-y divide-white/[0.07] text-left">
                {hoursRows.map((row, idx) => (
                  <div key={`${row.day}-${idx}`} className="flex items-center justify-between px-4 py-3 text-xs">
                    <span className="text-zinc-300 font-medium">{row.day}</span>
                    <span className="text-white font-bold tabular-nums">{row.time}</span>
                  </div>
                ))}
              </div>
            </section>
          </Reveal>
        )}

        {paymentMethods.length > 0 && (
          <Reveal className="mt-10 w-full">
            <div className="w-full rounded-3xl border border-white/10 bg-[#0E0D0B] p-5 sm:p-6 flex flex-col sm:flex-row sm:items-center justify-between gap-4 text-left">
              <div
                className="text-xs font-extrabold uppercase tracking-[0.2em] shrink-0"
                style={{ color: accent }}
              >
                FORMAS DE
                <br className="hidden sm:block" /> PAGAMENTO
              </div>
              <div className="flex flex-wrap items-center gap-2.5">
                {paymentMethods.map((method) => {
                  const m = method.toLowerCase();
                  const icon = m.includes("pix") ? (
                    <QrCode className="h-3.5 w-3.5" style={{ color: accent }} />
                  ) : m.includes("dinheiro") ? (
                    <Banknote className="h-3.5 w-3.5" style={{ color: accent }} />
                  ) : m.includes("cart") ? (
                    <CreditCard className="h-3.5 w-3.5" style={{ color: accent }} />
                  ) : (
                    <Wallet className="h-3.5 w-3.5" style={{ color: accent }} />
                  );
                  return (
                    <span
                      key={method}
                      className="inline-flex items-center gap-2 rounded-full border border-white/10 bg-white/[0.04] px-4 py-2 text-xs font-semibold text-zinc-200"
                    >
                      {icon}
                      <span>{method}</span>
                    </span>
                  );
                })}
              </div>
            </div>
          </Reveal>
        )}

        {tj.storyEnabled && (tj.storyBody || tj.storyTitle || tj.storyImageUrl) && (
          <Reveal className="mt-20 w-full">
            <section id="historia" className="w-full scroll-mt-24">
              <div className="flex flex-wrap items-center gap-2.5">
                <span
                  className="text-[11px] font-bold tracking-[0.2em] uppercase"
                  style={{ color: accent }}
                >
                  {tj.storyEyebrow || "CONHEÇA NOSSA HISTÓRIA"}
                </span>
                {tj.storyFoundingYear && (
                  <span
                    className="rounded-full px-2.5 py-0.5 text-[10px] font-extrabold uppercase tracking-wider"
                    style={{
                      backgroundColor: `${accent}22`,
                      color: accent,
                      border: `1px solid ${accent}45`,
                    }}
                  >
                    ✦ Desde {tj.storyFoundingYear}
                  </span>
                )}
              </div>
              <RevealText
                text={tj.storyTitle || "NOSSA HISTÓRIA"}
                className="mt-1.5 text-2xl font-black tracking-tight text-white"
              />

              <div className="mt-5 overflow-hidden rounded-3xl border border-white/10 bg-[#100E0C]/90 shadow-xl">
                {tj.storyImageUrl && (
                  <div className="relative h-56 sm:h-64 w-full overflow-hidden">
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img
                      src={tj.storyImageUrl}
                      alt={tj.storyTitle || site.title}
                      className="h-full w-full object-cover"
                    />
                    <div
                      className="pointer-events-none absolute inset-x-0 bottom-0 h-24"
                      style={{
                        background:
                          "linear-gradient(to top, #100E0C 0%, transparent 100%)",
                      }}
                    />
                  </div>
                )}

                <div className="p-5 sm:p-7 space-y-5">
                  {tj.storyBody && (
                    <p className="whitespace-pre-line text-sm leading-relaxed text-zinc-300">
                      {tj.storyBody}
                    </p>
                  )}

                  {tj.storyQuote && (
                    <blockquote
                      className="rounded-2xl bg-white/[0.03] px-4 py-3.5 text-sm italic font-medium text-white"
                      style={{ borderLeft: `3px solid ${accent}` }}
                    >
                      “{tj.storyQuote}”
                    </blockquote>
                  )}

                  {Array.isArray(tj.storyMilestones) && tj.storyMilestones.length > 0 && (
                    <div className="grid gap-2.5 sm:grid-cols-2">
                      {tj.storyMilestones.map((m, idx) => (
                        <div
                          key={`${m.year}-${idx}`}
                          className="rounded-2xl border border-white/10 bg-white/[0.03] px-3.5 py-2.5"
                        >
                          <div
                            className="text-[11px] font-extrabold uppercase tracking-wider"
                            style={{ color: accent }}
                          >
                            {m.year}
                          </div>
                          <div className="mt-0.5 text-xs font-medium text-zinc-200">
                            {m.title}
                          </div>
                        </div>
                      ))}
                    </div>
                  )}

                  {tj.storyFounderName && (
                    <div
                      className="pt-1 text-xs font-bold tracking-wide"
                      style={{ color: accent }}
                    >
                      — {tj.storyFounderName}
                    </div>
                  )}
                </div>
              </div>
            </section>
          </Reveal>
        )}

        {testimonials.length > 0 && (
          <Reveal className="mt-20 w-full">
            <section id="avaliacoes" className="w-full scroll-mt-24">
              {tj.testimonialsEyebrow && (
                <div className="text-[11px] font-bold tracking-[0.2em] uppercase" style={{ color: accent }}>
                  {tj.testimonialsEyebrow}
                </div>
              )}
              <RevealText
                text={tj.testimonialsTitle || "O QUE DIZEM NO GOOGLE"}
                className="mt-1 text-2xl font-black tracking-tight uppercase text-white"
              />
              <AutoMarquee speedSeconds={Math.max(18, testimonials.length * 7)} duplicate={testimonials.length > 1}>
                {testimonials.map((t, idx) => (
                  <SpotlightCard
                    key={`${t.author}-${idx}`}
                    className="shrink-0 w-[250px] !bg-[#100E0C] !border-white/10 !p-4 flex flex-col justify-between shadow-lg"
                  >
                    <div>
                      <div className="text-xl font-black leading-none" style={{ color: accent }}>
                        ❞
                      </div>
                      <p className="mt-2.5 text-xs text-zinc-200 leading-relaxed">{t.quote}</p>
                    </div>
                    <div className="mt-4 flex items-center gap-2.5">
                      <div
                        className="h-8 w-8 rounded-full flex items-center justify-center text-xs font-extrabold text-zinc-950 shrink-0"
                        style={{ background: `linear-gradient(135deg, ${accent} 0%, #FDE68A 100%)` }}
                      >
                        {(t.author[0] || "C").toUpperCase()}
                      </div>
                      <div className="min-w-0">
                        <div className="text-xs font-bold text-white truncate">{t.author}</div>
                        {t.source && <div className="text-[10.5px] text-zinc-400 truncate">{t.source}</div>}
                      </div>
                    </div>
                  </SpotlightCard>
                ))}
              </AutoMarquee>
            </section>
          </Reveal>
        )}

        {(tj.finalCtaTitle || tj.finalCtaSubtitle) && (
          <Reveal className="mt-16 w-full">
            <section className="w-full text-center flex flex-col items-center">
              {site.avatar_url && (
                // eslint-disable-next-line @next/next/no-img-element
                <img
                  src={site.avatar_url}
                  alt={site.title}
                  className="h-14 w-14 rounded-full object-cover border mb-4"
                  style={{ borderColor: accent }}
                />
              )}
              {tj.finalCtaTitle && (
                <h2
                  className="text-2xl font-black tracking-tight uppercase bg-clip-text text-transparent"
                  style={{
                    backgroundImage: `linear-gradient(135deg, ${accent} 0%, #FDE68A 100%)`,
                  }}
                >
                  {tj.finalCtaTitle}
                </h2>
              )}
              {tj.finalCtaSubtitle && (
                <p className="mt-2 text-xs text-zinc-300 max-w-xs">{tj.finalCtaSubtitle}</p>
              )}
              {(ctaPrimaryLabel || ctaSecondaryLabel) && (
                <div className="mt-5 flex flex-wrap items-center justify-center gap-2.5 w-full">
                  {ctaPrimaryLabel && (
                    <Magnetic>
                      <motion.a
                        whileTap={{ scale: 0.96 }}
                        href={ctaPrimaryUrl || "#"}
                        target="_blank"
                        rel="noopener noreferrer"
                        onClick={() => trackClick("final_cta_primary")}
                        className="inline-flex items-center justify-center gap-2 rounded-full px-5 py-2.5 text-xs font-bold text-zinc-950 shadow-lg transition hover:brightness-110"
                        style={{
                          background: `linear-gradient(135deg, ${accent} 0%, #FDE68A 100%)`,
                        }}
                      >
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img
                          src="/icons/whatsapp-circle.png"
                          alt="WhatsApp"
                          className="h-4 w-4 rounded-full object-cover shrink-0"
                        />
                        <span>{ctaPrimaryLabel}</span>
                      </motion.a>
                    </Magnetic>
                  )}
                  {ctaSecondaryLabel && (
                    <Magnetic>
                      <motion.a
                        whileTap={{ scale: 0.96 }}
                        href={ctaSecondaryUrl || "#"}
                        target="_blank"
                        rel="noopener noreferrer"
                        onClick={() => trackClick("final_cta_secondary")}
                        className="inline-flex items-center justify-center gap-2 rounded-full border border-white/15 bg-black/50 px-5 py-2.5 text-xs font-semibold text-white transition hover:bg-white/10"
                      >
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img
                          src="/icons/instagram-circle.png"
                          alt="Instagram"
                          className="h-4 w-4 rounded-full object-cover shrink-0"
                        />
                        <span>{ctaSecondaryLabel}</span>
                      </motion.a>
                    </Magnetic>
                  )}
                </div>
              )}
            </section>
          </Reveal>
        )}

        {mapSrc && (
          <Reveal className="mt-12 w-full">
            <section id="local" className="w-full scroll-mt-24">
              <div
                className="w-full rounded-2xl overflow-hidden border shadow-xl bg-[#100E0C] text-left"
                style={{ borderColor: `${accent}44` }}
              >
                <div className="w-full h-64">
                  <iframe
                    src={mapSrc}
                    title={`Mapa · ${site.title}`}
                    className="w-full h-full border-0"
                    loading="lazy"
                    referrerPolicy="no-referrer-when-downgrade"
                  />
                </div>
                <a
                  href={mapDirectionsUrl}
                  target="_blank"
                  rel="noopener noreferrer"
                  onClick={() => trackClick("map_directions")}
                  className="block px-5 py-4 border-t border-white/10 hover:bg-white/[0.03] transition"
                >
                  <div className="text-sm font-extrabold text-white">Como chegar</div>
                  {mapAddress && (
                    <div className="mt-0.5 text-xs text-zinc-400">{mapAddress}</div>
                  )}
                </a>
              </div>
            </section>
          </Reveal>
        )}

        <footer className="mt-14 w-full border-t border-white/10 pt-5 text-[11px] text-zinc-500 flex flex-col sm:flex-row items-center justify-between gap-2 text-center sm:text-left">
          <span>
            {tj.footerCopyright?.trim() ||
              `© 2027 ${site.title}. Todos os direitos reservados.`}
          </span>
          {mapAddress ? (
            <span className="inline-flex items-center gap-1 text-zinc-400">
              <span>📍</span>
              <span>{mapAddress}</span>
            </span>
          ) : (
            <span>
              Feito com <span className="font-semibold text-zinc-300">BioFlow</span>
            </span>
          )}
        </footer>
      </div>

      {floatingWhatsappUrl && (
        <motion.a
          initial={{ opacity: 0, scale: 0.6 }}
          animate={{ opacity: 1, scale: 1 }}
          transition={{ type: "spring", stiffness: 260, damping: 18, delay: 0.4 }}
          whileHover={{ scale: 1.08 }}
          whileTap={{ scale: 0.94 }}
          href={floatingWhatsappUrl}
          target="_blank"
          rel="noopener noreferrer"
          aria-label="Falar no WhatsApp"
          onClick={() => trackClick("floating_whatsapp")}
          className="fixed bottom-5 right-5 z-50 flex h-14 w-14 items-center justify-center rounded-full bg-[#25D366] text-white shadow-2xl"
        >
          <svg viewBox="0 0 32 32" className="h-7 w-7 fill-current" aria-hidden="true">
            <path d="M19.11 17.21c-.29-.14-1.71-.84-1.97-.94-.26-.1-.46-.14-.65.14-.19.29-.75.94-.92 1.13-.17.19-.34.22-.63.07-.29-.14-1.22-.45-2.33-1.43-.86-.77-1.44-1.72-1.61-2.01-.17-.29-.02-.45.13-.59.13-.13.29-.34.43-.51.14-.17.19-.29.29-.48.1-.19.05-.36-.02-.5-.07-.14-.65-1.57-.89-2.15-.23-.56-.47-.49-.65-.5h-.55c-.19 0-.5.07-.77.36-.26.29-1.01.99-1.01 2.41s1.04 2.79 1.18 2.99c.14.19 2.04 3.12 4.94 4.37.69.3 1.23.48 1.65.61.69.22 1.32.19 1.82.11.56-.08 1.71-.7 1.95-1.37.24-.67.24-1.25.17-1.37-.07-.12-.26-.19-.55-.34zM16.02 3C8.84 3 3 8.84 3 16.02c0 2.3.6 4.54 1.74 6.51L3 29l6.65-1.74a12.96 12.96 0 0 0 6.37 1.66h.01c7.17 0 13.01-5.84 13.01-13.02C29.04 8.84 23.2 3 16.02 3zm0 23.72h-.01a10.76 10.76 0 0 1-5.48-1.5l-.39-.23-3.95 1.03 1.05-3.85-.25-.4a10.76 10.76 0 0 1-1.65-5.75c0-5.95 4.84-10.79 10.8-10.79 2.88 0 5.59 1.12 7.63 3.16a10.73 10.73 0 0 1 3.16 7.63c0 5.95-4.85 10.79-10.91 10.79z" />
          </svg>
        </motion.a>
      )}
      </div>
    </LenisProvider>
  );
}
