import { useCallback, useEffect, useState } from "react";
import { motion, AnimatePresence } from "framer-motion";
import { X, ChevronLeft, ChevronRight, ZoomIn, ZoomOut } from "lucide-react";
import { LandingImage } from "./LandingImage";
import { StaggerItem } from "@/components/motion";
import { PublicSection, PublicSectionHeader } from "@/components/public";
import g1 from "@/assets/landing/gallery1.jpg";
import g2 from "@/assets/landing/gallery2.jpg";
import g3 from "@/assets/landing/gallery3.jpg";
import g4 from "@/assets/landing/gallery4.jpg";
import mma from "@/assets/landing/mma.jpg";
import boxe from "@/assets/landing/boxe.jpg";

interface GaleriaProps {
  data?: {
    title: string;
    subtitle: string;
    items: Array<{
      image: string;
      span?: string;
      alt?: string;
    }>;
    achievements: Array<{
      value: string;
      label: string;
    }>;
    showAchievements?: boolean;
  };
}

const defaultItems = [
  { image: g2, span: "row-span-2", alt: "Atleta erguendo cinturão de campeão" },
  { image: g1, span: "col-span-2", alt: "Sala de treino com sacos de pancada" },
  { image: mma, span: "", alt: "Lutador de MMA" },
  { image: g3, span: "col-span-2", alt: "Turma kids de jiu-jitsu" },
  { image: g4, span: "row-span-2", alt: "Pódio de campeonato" },
  { image: boxe, span: "", alt: "Boxeador" },
];

const defaultConquistas = [
  { value: "47", label: "Campeões formados" },
  { value: "12", label: "Atletas no UFC/ONE" },
  { value: "180+", label: "Medalhas IBJJF" },
  { value: "5", label: "Cinturões nacionais" },
];

export function Galeria({ data }: GaleriaProps) {
  const title = data?.title || "Resultados no papel";
  const subtitle = data?.subtitle || "Galeria & Conquistas";
  const items =
    data?.items && Array.isArray(data.items) && data.items.length > 0 ? data.items : defaultItems;
  const conquistas =
    data?.achievements && Array.isArray(data.achievements) && data.achievements.length > 0
      ? data.achievements
      : defaultConquistas;
  const showAchievements = data?.showAchievements !== false;

  const [active, setActive] = useState<number | null>(null);
  const [zoom, setZoom] = useState(1);

  const close = useCallback(() => {
    setActive(null);
    setZoom(1);
  }, []);

  const next = useCallback(() => {
    setZoom(1);
    setActive((i) => (i === null ? null : (i + 1) % items.length));
  }, []);

  const prev = useCallback(() => {
    setZoom(1);
    setActive((i) => (i === null ? null : (i - 1 + items.length) % items.length));
  }, []);

  useEffect(() => {
    if (active === null) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") close();
      else if (e.key === "ArrowRight") next();
      else if (e.key === "ArrowLeft") prev();
      else if (e.key === "+" || e.key === "=") setZoom((z) => Math.min(z + 0.25, 3));
      else if (e.key === "-") setZoom((z) => Math.max(z - 0.25, 1));
    };
    window.addEventListener("keydown", onKey);
    document.body.style.overflow = "hidden";
    return () => {
      window.removeEventListener("keydown", onKey);
      document.body.style.overflow = "";
    };
  }, [active, close, next, prev]);

  const titleWords = title.split(" ");

  return (
    <>
      <PublicSection id="galeria" className="py-24 lg:py-32">
        <PublicSectionHeader
          eyebrow={subtitle}
          title={
            <>
              {titleWords.map((word, i) =>
                i === titleWords.length - 1 ? (
                  <span key={i} className="text-gradient-gold">
                    {i === 0 ? word : ` ${word}`}
                  </span>
                ) : (
                  <span key={i}>{i === 0 ? word : ` ${word}`}</span>
                ),
              )}
            </>
          }
          titleClassName="font-display text-5xl lg:text-7xl uppercase leading-none"
        />

        <div className="grid grid-cols-2 md:grid-cols-4 auto-rows-[180px] md:auto-rows-[220px] gap-3 mb-16">
          {items.map((it, i) => (
            <StaggerItem
              key={i}
              index={i}
              step={0.05}
              className={`relative overflow-hidden rounded-lg group focus-within:ring-2 focus-within:ring-primary ${it.span}`}
            >
              <button
                type="button"
                onClick={() => {
                  setActive(i);
                  setZoom(1);
                }}
                className="relative w-full h-full min-h-[180px] md:min-h-[220px] focus:outline-none"
                aria-label={`Abrir imagem: ${it.alt}`}
              >
                <LandingImage
                  src={it.image}
                  alt={it.alt || "Galeria"}
                  loading="lazy"
                  className="absolute inset-0 w-full h-full object-cover transition-transform duration-700 group-hover:scale-110"
                />
                <div className="absolute inset-0 bg-background/0 group-hover:bg-background/40 transition" />
                <span className="absolute inset-0 grid place-items-center opacity-0 group-hover:opacity-100 transition">
                  <span className="grid place-items-center w-12 h-12 rounded-full bg-primary text-primary-foreground shadow-glow">
                    <ZoomIn className="w-5 h-5" />
                  </span>
                </span>
              </button>
            </StaggerItem>
          ))}
        </div>

        {showAchievements && (
          <div className="grid grid-cols-2 md:grid-cols-4 gap-8 pt-12 border-t border-border/60">
            {conquistas.map((c) => (
              <div key={c.label} className="text-center">
                <div className="font-display text-4xl lg:text-5xl text-gradient-gold">
                  {c.value}
                </div>
                <div className="mt-2 text-[10px] uppercase tracking-[0.2em] text-muted-foreground font-bold">
                  {c.label}
                </div>
              </div>
            ))}
          </div>
        )}
      </PublicSection>

      <AnimatePresence>
        {active !== null && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.2 }}
            className="fixed inset-0 z-[100] bg-background/95 backdrop-blur-md"
            role="dialog"
            aria-modal="true"
            aria-label={items[active].alt}
            onClick={close}
          >
            {/* Top bar */}
            <div className="absolute top-0 inset-x-0 z-10 flex items-center justify-between px-4 sm:px-8 py-4">
              <span className="text-xs uppercase tracking-widest text-muted-foreground">
                {active + 1} / {items.length}
              </span>
              <div className="flex items-center gap-2">
                <button
                  onClick={(e) => {
                    e.stopPropagation();
                    setZoom((z) => Math.max(z - 0.25, 1));
                  }}
                  disabled={zoom <= 1}
                  aria-label="Diminuir zoom"
                  className="grid place-items-center w-10 h-10 rounded-full border border-border bg-card/60 hover:border-primary hover:text-primary disabled:opacity-40 disabled:cursor-not-allowed transition"
                >
                  <ZoomOut className="w-4 h-4" />
                </button>
                <span className="text-xs tabular-nums text-muted-foreground w-12 text-center">
                  {Math.round(zoom * 100)}%
                </span>
                <button
                  onClick={(e) => {
                    e.stopPropagation();
                    setZoom((z) => Math.min(z + 0.25, 3));
                  }}
                  disabled={zoom >= 3}
                  aria-label="Aumentar zoom"
                  className="grid place-items-center w-10 h-10 rounded-full border border-border bg-card/60 hover:border-primary hover:text-primary disabled:opacity-40 disabled:cursor-not-allowed transition"
                >
                  <ZoomIn className="w-4 h-4" />
                </button>
                <button
                  onClick={(e) => {
                    e.stopPropagation();
                    close();
                  }}
                  aria-label="Fechar"
                  className="grid place-items-center w-10 h-10 rounded-full border border-border bg-card/60 hover:border-primary hover:text-primary transition ml-2"
                >
                  <X className="w-5 h-5" />
                </button>
              </div>
            </div>

            {/* Prev */}
            <button
              onClick={(e) => {
                e.stopPropagation();
                prev();
              }}
              aria-label="Imagem anterior"
              className="absolute left-2 sm:left-6 top-1/2 -translate-y-1/2 z-10 grid place-items-center w-12 h-12 rounded-full border border-border bg-card/60 hover:border-primary hover:text-primary transition"
            >
              <ChevronLeft className="w-6 h-6" />
            </button>

            {/* Next */}
            <button
              onClick={(e) => {
                e.stopPropagation();
                next();
              }}
              aria-label="Próxima imagem"
              className="absolute right-2 sm:right-6 top-1/2 -translate-y-1/2 z-10 grid place-items-center w-12 h-12 rounded-full border border-border bg-card/60 hover:border-primary hover:text-primary transition"
            >
              <ChevronRight className="w-6 h-6" />
            </button>

            <div
              className="absolute inset-0 flex items-center justify-center p-12 sm:p-20 overflow-auto"
              onClick={(e) => e.stopPropagation()}
            >
              <div
                style={{
                  transform: `scale(${zoom})`,
                  cursor: zoom < 3 ? "zoom-in" : "zoom-out",
                }}
              >
                <LandingImage
                  src={items[active].image}
                  alt={items[active].alt || "Galeria"}
                  className="max-w-full max-h-full object-contain rounded-lg shadow-elegant select-none transition-transform duration-200"
                />
              </div>
            </div>

            {/* Caption */}
            <div className="absolute bottom-0 inset-x-0 z-10 px-6 py-5 text-center">
              <p className="text-sm text-muted-foreground">{items[active].alt}</p>
            </div>
          </motion.div>
        )}
      </AnimatePresence>
    </>
  );
}
