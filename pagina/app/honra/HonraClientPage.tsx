"use client";

import { useLenis } from "@/hooks/use-lenis";
import { Navbar } from "@/components/honra/navbar";
import { Hero } from "@/components/honra/hero";
import { Stats } from "@/components/honra/stats";
import { Modalities } from "@/components/honra/modalities";
import { About } from "@/components/honra/about";
import { Instructors } from "@/components/honra/instructors";
import { Testimonials } from "@/components/honra/testimonials";
import { Schedule } from "@/components/honra/schedule";
import { CtaSection } from "@/components/honra/cta-section";
import { Footer } from "@/components/honra/footer";

export default function HonraClientPage() {
  useLenis();

  return (
    <div className="theme-honra min-h-screen bg-background text-foreground font-sans antialiased">
      <Navbar />
      <Hero />
      <Stats />
      <Modalities />
      <About />
      <Instructors />
      <Testimonials />
      <Schedule />
      <CtaSection />
      <Footer />
    </div>
  );
}
