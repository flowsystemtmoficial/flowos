"use client";

import { Reveal } from "@/components/ui/reveal";

interface GallerySectionProps {
  businessType: 'barber' | 'tattoo';
}

export function GallerySection({ businessType }: GallerySectionProps) {
  const isBarber = businessType === "barber";
  
  const images = isBarber
    ? [
        { src: "/assets/barbearia/barber-1.jpg", alt: "Corte fade clássico" },
        { src: "/assets/barbearia/barber-2.jpg", alt: "Barba desenhada na navalha" },
        { src: "/assets/barbearia/barber-3.jpg", alt: "Penteado modelado premium" },
        { src: "/assets/barbearia/hero-barbershop.jpg", alt: "Ambiente premium da barbearia" },
      ]
    : [
        { src: "/assets/tatuagem/work-1.jpg", alt: "Tatuagem blackwork geométrica" },
        { src: "/assets/tatuagem/work-2.jpg", alt: "Tatuagem fine line botânica" },
        { src: "/assets/tatuagem/work-3.jpg", alt: "Tatuagem old school de adaga" },
        { src: "/assets/tatuagem/work-4.jpg", alt: "Tatuagem de retrato realismo" },
        { src: "/assets/tatuagem/work-5.jpg", alt: "Braço fechado estilo japonês" },
        { src: "/assets/tatuagem/work-6.jpg", alt: "Mandala ornamental em dotwork" },
      ];

  return (
    <section id="galeria" className="border-t border-border py-28 bg-background">
      <div className="mx-auto max-w-6xl px-6">
        <Reveal>
          <p className="font-mono text-xs uppercase tracking-[0.4em] text-primary">
            02 — Galeria
          </p>
          <h2 className="mt-4 text-4xl font-bold sm:text-5xl text-white">
            {isBarber ? "Trabalhos de Destaque" : "Nossa Galeria"}
          </h2>
        </Reveal>

        <div className="mt-14 grid gap-4 sm:grid-cols-2 md:grid-cols-3">
          {images.map((img, i) => (
            <Reveal key={img.src} delay={i * 0.08}>
              <div className="group relative overflow-hidden aspect-[4/5] border border-border">
                <img
                  src={img.src}
                  alt={img.alt}
                  className="h-full w-full object-cover grayscale transition-all duration-700 group-hover:scale-105 group-hover:grayscale-0"
                  loading="lazy"
                />
                <div className="absolute inset-0 bg-gradient-to-t from-background/80 via-transparent to-transparent opacity-0 transition-opacity duration-300 group-hover:opacity-100 flex items-end p-6">
                  <p className="font-mono text-xs uppercase tracking-wider text-white">
                    {img.alt}
                  </p>
                </div>
              </div>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}
