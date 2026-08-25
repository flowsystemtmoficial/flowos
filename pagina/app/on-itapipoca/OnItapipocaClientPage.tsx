"use client";

import { LenisProvider } from "@/components/on-itapipoca/lenis-provider";
import { SiteNav } from "@/components/on-itapipoca/site-nav";
import { Hero } from "@/components/on-itapipoca/sections/hero";
import { Marquee, Sobre, Categorias, Programacao } from "@/components/on-itapipoca/sections/mid";
import { Atletas, Inscricao, Faq, CtaFinal, Rodape } from "@/components/on-itapipoca/sections/bottom";
import { FormInscricao } from "@/components/on-itapipoca/sections/form-inscricao";
import { Local } from "@/components/on-itapipoca/sections/local";
import { Patrocinadores } from "@/components/on-itapipoca/sections/patrocinadores";

export default function OnItapipocaClientPage() {
  return (
    <div className="theme-on-itapipoca min-h-screen bg-background text-foreground antialiased selection:bg-blood selection:text-primary-foreground">
      <LenisProvider>
        <SiteNav />
        <main>
          <Hero />
          <Marquee />
          <Sobre />
          <Categorias />
          <Programacao />
          <Atletas />
          <Inscricao />
          <FormInscricao />
          <Local />
          <Patrocinadores />
          <CtaFinal />
        </main>
        <Rodape />
      </LenisProvider>
    </div>
  );
}
