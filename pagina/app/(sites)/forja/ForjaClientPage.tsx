"use client";

import { SmoothScroll } from "@/components/forja/smooth-scroll";
import { Contato, Footer } from "@/components/forja/contato";
import { Depoimentos } from "@/components/forja/depoimentos";
import { Estrutura } from "@/components/forja/estrutura";
import { Hero } from "@/components/forja/hero";
import { Modalidades } from "@/components/forja/modalidades";
import { Navbar } from "@/components/forja/navbar";
import { Planos } from "@/components/forja/planos";
import { MarqueeStrip, Stats } from "@/components/forja/stats";
import { Time } from "@/components/forja/time";

export default function ForjaClientPage() {
  return (
    <div className="theme-forja min-h-screen bg-background text-foreground font-sans antialiased">
      <SmoothScroll />
      <Navbar />
      <Hero />
      <MarqueeStrip />
      <Stats />
      <Modalidades />
      <Estrutura />
      <Planos />
      <Depoimentos />
      <Time />
      <Contato />
      <Footer />
    </div>
  );
}
