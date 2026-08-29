import { createFileRoute } from "@tanstack/react-router";
import { useScroll, useSpring } from "motion/react";
import { Marquee, ProgressBar } from "@/components/ui/aceternity";
import { Navbar } from "@/components/site/navbar";
import { Hero } from "@/components/site/hero";
import { Sobre } from "@/components/site/sobre";
import { Galeria } from "@/components/site/galeria";
import { Diferenciais } from "@/components/site/diferenciais";
import { Depoimentos } from "@/components/site/depoimentos";
import { Local } from "@/components/site/local";
import { CtaFooter } from "@/components/site/cta-footer";
import { useLenis } from "@/hooks/use-lenis";
import { info, sabores } from "@/lib/site-data";

const title = "Churrascaria O Riva — Churrasco na brasa em Itapipoca, CE";
const description =
  "Churrascaria O Riva, na Praça da Prefeitura em Itapipoca (CE). Carne na brasa, salão ventilado, take away e entrega. Pix e cartão. (88) 99993-3484.";

export const Route = createFileRoute("/")({
  component: Index,
  head: () => ({
    meta: [
      { title },
      { name: "description", content: description },
      { property: "og:title", content: title },
      { property: "og:description", content: description },
      { property: "og:type", content: "restaurant" },
      { property: "og:url", content: "/" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
    links: [{ rel: "canonical", href: "/" }],
    scripts: [
      {
        type: "application/ld+json",
        children: JSON.stringify({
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
        }),
      },
    ],
  }),
});

function Index() {
  useLenis();
  const { scrollYProgress } = useScroll();
  const progress = useSpring(scrollYProgress, { stiffness: 120, damping: 30, mass: 0.3 });

  return (
    <main id="top" className="relative">
      <ProgressBar progress={progress} />
      <Navbar />
      <Hero />
      <Marquee items={sabores} />
      <Sobre />
      <Galeria />
      <Diferenciais />
      <Depoimentos />
      <Local />
      <CtaFooter />
    </main>
  );
}
