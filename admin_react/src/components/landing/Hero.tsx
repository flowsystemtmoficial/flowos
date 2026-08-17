import { ArrowRight, Play } from "lucide-react";
import { Button } from "@/components/ui/button";
import { LandingImage } from "./LandingImage";
import { PublicHeroEnter } from "@/components/public";
import heroImg from "@/assets/landing/hero.jpg";

interface HeroProps {
  data?: {
    tagline?: string;
    title: string;
    subtitle: string;
    backgroundImage?: string;
    stats: Array<{
      value: string;
      label: string;
      source?: "activeStudents" | "yearsSinceFounded";
    }>;
  };
  galleryItems?: Array<{ image?: string }>;
  testimonials?: Array<{ image?: string }>;
}

export function Hero({ data, galleryItems, testimonials }: HeroProps) {
  const tagline = data?.tagline || "Centro de treinamento de elite";
  const title = data?.title || "Forjado no modalidades ativas.\nProvado no ringue.";
  const subtitle =
    data?.subtitle ||
    "MMA, Jiu-Jitsu, Muay Thai e Boxe com mestres formadores de campeões. Disciplina, técnica e resultado — para iniciantes a competidores.";
  const stats =
    data?.stats && Array.isArray(data.stats) && data.stats.length > 0
      ? data.stats
      : [
          { value: "12+", label: "anos de história" },
          { value: "0", label: "alunos ativos" },
          { value: "47", label: "campeões formados" },
        ];

  const bgImages = Array.from(
    new Set(
      [
        data?.backgroundImage,
        ...(galleryItems?.map((g) => g.image) || []),
        ...(testimonials?.map((t) => t.image) || []),
      ].filter(Boolean) as string[],
    ),
  );

  return (
    <section
      id="hero"
      className="relative min-h-screen w-full overflow-hidden flex items-center bg-black"
    >
      <div className="absolute inset-0 w-full h-full overflow-hidden">
        {bgImages.length > 0 ? (
          <div className="absolute inset-0 z-0 opacity-40" aria-hidden="true">
            {/* Build enough columns to fill the full width */}
            <div className="flex h-full w-full gap-2">
              {Array.from({ length: 6 }).map((_, colIdx) => {
                // Cycle through available images
                const col = Array.from({ length: 6 }).map(
                  (__, rowIdx) => bgImages[(colIdx * 6 + rowIdx) % bgImages.length],
                );
                const offsets = [0, -80, -40, -120, -60, -20];
                return (
                  <div
                    key={colIdx}
                    className="flex flex-col gap-2 flex-1 min-w-0"
                    style={{
                      marginTop: offsets[colIdx] ?? 0,
                      marginBottom: -(offsets[colIdx] ?? 0),
                    }}
                  >
                    {col.map((src, rowIdx) => (
                      <div
                        key={`hero-bg-${colIdx}-${rowIdx}`}
                        className="relative flex-shrink-0 overflow-hidden"
                        style={{ aspectRatio: "4/3" }}
                      >
                        <LandingImage
                          src={src}
                          fallback={heroImg}
                          alt=""
                          className="h-full w-full object-cover grayscale-[30%] hover:grayscale-0 transition-all duration-700"
                          width={400}
                          height={300}
                        />
                      </div>
                    ))}
                  </div>
                );
              })}
            </div>
          </div>
        ) : (
          <LandingImage
            src={heroImg}
            fallback={heroImg}
            alt="Lutadores de MMA em treino dentro do octógono"
            className="absolute inset-0 w-full h-full object-cover object-center"
            width={1920}
            height={1080}
          />
        )}
      </div>
      <div className="absolute inset-0 bg-gradient-to-b from-background/70 via-background/40 to-background" />
      <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_center,transparent_0%,oklch(0.1_0.01_264/0.7)_100%)]" />

      <div className="relative container mx-auto px-6 pt-32 pb-20 lg:pt-40 lg:pb-32">
        <PublicHeroEnter className="max-w-3xl">
          <span className="inline-flex items-center gap-2 text-xs uppercase tracking-[0.3em] text-primary mb-6 border border-primary/30 rounded-full px-4 py-2 bg-primary/5">
            <span className="w-1.5 h-1.5 rounded-full bg-primary animate-pulse" />
            {tagline}
          </span>

          <h1 className="font-display text-4xl sm:text-5xl lg:text-6xl xl:text-7xl leading-[0.9] uppercase whitespace-pre-line">
            {title}
          </h1>

          <p className="mt-8 text-lg lg:text-xl text-muted-foreground max-w-xl leading-relaxed">
            {subtitle}
          </p>

          <div className="mt-10 flex flex-wrap items-center gap-4">
            <Button
              asChild
              size="lg"
              className="h-14 px-8 text-base font-semibold shadow-glow group"
            >
              <a href="#cta">
                Aula Experimental
                <ArrowRight className="ml-2 w-5 h-5 group-hover:translate-x-1 transition-transform" />
              </a>
            </Button>
            <Button
              asChild
              size="lg"
              variant="outline"
              className="h-14 px-8 text-base bg-background/40 backdrop-blur"
            >
              <a href="#modalidades">
                <Play className="mr-2 w-4 h-4" />
                Ver modalidades
              </a>
            </Button>
          </div>

          <div className="mt-16 grid grid-cols-3 gap-8 max-w-xl border-t border-border/60 pt-8">
            {stats.map((s, index) => (
              <div key={`${s.label}-${index}`}>
                <div className="font-display text-4xl lg:text-5xl text-gradient-gold">
                  {s.value}
                </div>
                <div className="mt-1 text-xs uppercase tracking-widest text-muted-foreground">
                  {s.label}
                </div>
              </div>
            ))}
          </div>
        </PublicHeroEnter>
      </div>
    </section>
  );
}
