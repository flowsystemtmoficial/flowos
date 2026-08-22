import { GlowCard } from "@/components/ui/glow-card";
import { Reveal } from "@/components/ui/reveal";
import { artists } from "./studio-data";

export function ArtistsSection() {
  return (
    <section id="tatuadores" className="border-t border-border py-28">
      <div className="mx-auto max-w-6xl px-6">
        <Reveal>
          <p className="font-mono text-xs uppercase tracking-[0.4em] text-primary">
            01 — Equipe
          </p>
          <h2 className="mt-4 text-4xl font-bold sm:text-5xl">Quem segura a máquina</h2>
        </Reveal>

        <div className="mt-14 grid gap-6 md:grid-cols-3">
          {artists.map((artist, i) => (
            <Reveal key={artist.id} delay={i * 0.1}>
              <GlowCard className="h-full">
                <div className="overflow-hidden">
                  <img
                    src={artist.image}
                    alt={`Retrato do tatuador ${artist.name}`}
                    width={800}
                    height={1000}
                    loading="lazy"
                    className="h-80 w-full object-cover grayscale transition-all duration-700 group-hover:scale-105 group-hover:grayscale-0"
                  />
                </div>
                <div className="relative z-20 p-6">
                  <h3 className="text-xl font-semibold">{artist.name}</h3>
                  <p className="mt-1 font-mono text-xs uppercase tracking-[0.2em] text-primary">
                    {artist.style}
                  </p>
                  <p className="mt-3 text-sm text-muted-foreground">{artist.bio}</p>
                </div>
              </GlowCard>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}