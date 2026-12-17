"use client";

import { SmoothScroll } from "@/components/vortex/smooth-scroll";
import { Nav } from "@/components/vortex/Nav";
import { Hero } from "@/components/vortex/Hero";
import { Modalidades } from "@/components/vortex/Modalidades";
import { Numeros } from "@/components/vortex/Numeros";
import { Planos } from "@/components/vortex/Planos";
import { Faq } from "@/components/vortex/Faq";
import { CtaFinal } from "@/components/vortex/CtaFinal";
import { Footer } from "@/components/vortex/Footer";
import { WhatsAppFloat } from "@/components/vortex/WhatsAppFloat";

export default function VortexClientPage() {
  return (
    <div className="theme-vortex min-h-screen bg-background text-foreground font-sans antialiased">
      <SmoothScroll />
      <Nav />
      <main>
        <Hero />
        <Modalidades />
        <Numeros />
        <Planos />
        <Faq />
        <CtaFinal />
      </main>
      <Footer />
      <WhatsAppFloat />
    </div>
  );
}
