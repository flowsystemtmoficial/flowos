"use client";

import { useScroll, useSpring } from "motion/react";
import { Marquee, ProgressBar } from "@/components/riva/aceternity";
import { SmoothScroll } from "@/components/riva/smooth-scroll";
import { Navbar } from "@/components/riva/navbar";
import { Hero } from "@/components/riva/hero";
import { Sobre } from "@/components/riva/sobre";
import { Galeria } from "@/components/riva/galeria";
import { Diferenciais } from "@/components/riva/diferenciais";
import { Depoimentos } from "@/components/riva/depoimentos";
import { Local } from "@/components/riva/local";
import { CtaFooter } from "@/components/riva/cta-footer";
import { CardapioDestaques } from "@/components/riva/cardapio-destaques";
import { info, sabores } from "@/components/riva/site-data";

const jsonLd = {
  "@context": "https://schema.org",
  "@type": "Restaurant",
  name: info.nome,
  servesCuisine: "Churrasco",
  priceRange: "R$ 40 - 140",
  telephone: "+5588999933484",
  address: {
    "@type": "PostalAddress",
    streetAddress: "R. Caio Prado, 722",
    addressLocality: "Itapipoca",
    addressRegion: "CE",
    postalCode: "62500-000",
    addressCountry: "BR",
  },
  openingHoursSpecification: [
    {
      "@type": "OpeningHoursSpecification",
      dayOfWeek: [
        "Monday",
        "Tuesday",
        "Wednesday",
        "Thursday",
        "Friday",
        "Saturday",
        "Sunday",
      ],
      opens: "09:00",
      closes: "23:30",
    },
  ],
  aggregateRating: {
    "@type": "AggregateRating",
    ratingValue: "3.9",
    reviewCount: "11",
  },
  sameAs: ["https://instagram.com/churrascariaoriva"],
};

export default function RivaClientPage() {
  const { scrollYProgress } = useScroll();
  const progress = useSpring(scrollYProgress, { stiffness: 120, damping: 30, mass: 0.3 });

  return (
    <div className="theme-riva min-h-screen bg-background text-foreground antialiased">
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }}
      />
      <SmoothScroll />
      <main id="top" className="relative overflow-x-hidden">
        <ProgressBar progress={progress} />
        <Navbar />
        <Hero />
        <Marquee items={sabores} />
        <Sobre />
        <CardapioDestaques />
        <Galeria />
        <Diferenciais />
        <Depoimentos />
        <Local />
        <CtaFooter />
      </main>
    </div>
  );
}
