"use client";

import { useState } from "react";
import { GlowCard } from "@/components/ui/glow-card";
import { Reveal } from "@/components/ui/reveal";
import { cn } from "@/lib/utils";

interface Professional {
  id: string;
  name: string;
  role: string;
  photo_url?: string | null;
}

interface ProfessionalsSectionProps {
  professionals: Professional[];
  businessType: 'barber' | 'tattoo';
}

export function ProfessionalsSection({ professionals, businessType }: ProfessionalsSectionProps) {
  const isBarber = businessType === "barber";
  const [hovered, setHovered] = useState<number | null>(null);

  const defaultImages = isBarber
    ? [
        "/assets/barbearia/barber-1.jpg",
        "/assets/barbearia/barber-2.jpg",
        "/assets/barbearia/barber-3.jpg"
      ]
    : [
        "/assets/tatuagem/artist-1.jpg",
        "/assets/tatuagem/artist-2.jpg",
        "/assets/tatuagem/artist-3.jpg"
      ];

  return (
    <section id="equipe" className="border-t border-border py-28 bg-background">
      <div className="mx-auto max-w-6xl px-6">
        <Reveal>
          <p className="font-mono text-xs uppercase tracking-[0.4em] text-primary">
            01 — Equipe
          </p>
          <h2 className="mt-4 text-4xl font-bold sm:text-5xl text-white">
            {isBarber ? "Quem cuida do seu estilo" : "Quem segura a máquina"}
          </h2>
        </Reveal>

        {professionals.length === 0 ? (
          <div className="mt-14 text-center text-muted-foreground">
            Nenhum profissional cadastrado no momento.
          </div>
        ) : (
          <div className="mt-14 grid gap-6 sm:grid-cols-2 md:grid-cols-3">
            {professionals.map((prof, i) => {
              // Fallback dinâmico para a foto do profissional
              const imageSrc = prof.photo_url || defaultImages[i % defaultImages.length];
              const isHovered = hovered === i;
              const isAnyHovered = hovered !== null;

              return (
                <Reveal key={prof.id} delay={i * 0.1}>
                  <div
                    onMouseEnter={() => setHovered(i)}
                    onMouseLeave={() => setHovered(null)}
                    className={cn(
                      "transition-all duration-500 ease-out h-full",
                      isAnyHovered && !isHovered ? "blur-[2px] opacity-40 scale-[0.98]" : "blur-0 opacity-100 scale-100"
                    )}
                  >
                    <GlowCard className="h-full rounded-lg border border-border bg-card">
                      <div className="overflow-hidden relative h-80 w-full">
                        <img
                          src={imageSrc}
                          alt={`Retrato de ${prof.name}`}
                          className={cn(
                            "h-full w-full object-cover grayscale transition-all duration-700",
                            isHovered ? "scale-105 grayscale-0" : "scale-100"
                          )}
                          loading="lazy"
                        />
                      </div>
                      <div className="relative z-20 p-6">
                        <h3 className="text-xl font-semibold text-white">{prof.name}</h3>
                        <p className="mt-1 font-mono text-xs uppercase tracking-[0.2em] text-primary">
                          {prof.role || (isBarber ? "Barbeiro" : "Tatuador")}
                        </p>
                      </div>
                    </GlowCard>
                  </div>
                </Reveal>
              );
            })}
          </div>
        )}
      </div>
    </section>
  );
}
