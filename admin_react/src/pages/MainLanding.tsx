import { Header } from "@/components/main-landing/Header";
import { Hero } from "@/components/main-landing/Hero";
import { SocialProof } from "@/components/main-landing/SocialProof";
import { Pillars } from "@/components/main-landing/Pillars";
import { FeatureBento } from "@/components/main-landing/FeatureBento";
import { ModuleShowcase } from "@/components/main-landing/ModuleShowcase";
import { RoleShowcase } from "@/components/main-landing/RoleShowcase";
import { HowItWorks } from "@/components/main-landing/HowItWorks";
import { LPCreator } from "@/components/main-landing/LPCreator";
import { BetaHighlights } from "@/components/main-landing/BetaHighlights";
import { Testimonials } from "@/components/main-landing/Testimonials";
import { Pricing } from "@/components/main-landing/Pricing";
import { FAQ } from "@/components/main-landing/FAQ";
import { FinalCTA } from "@/components/main-landing/FinalCTA";
import { Footer } from "@/components/main-landing/Footer";
import { WhatsappFloat } from "@/components/landing/WhatsappFloat";
import "@/main-landing.css";
import { handleMainLandingHashOnLoad } from "@/lib/mainLandingNav";
import { FIGHTFLOW_SUPPORT_WHATSAPP } from "@/lib/fightflowSupport";
import { useEffect } from "react";

export default function MainLanding() {
  useEffect(() => {
    document.title = "FitFlow — Gestão completa para academias de artes marciais";
    const metaDescription = document.querySelector('meta[name="description"]');
    if (metaDescription) {
      metaDescription.setAttribute(
        "content",
        "Software de gestão para Unidades e academias de luta: alunos, financeiro, Pix, site automático, eventos, loja e presença facial. Teste grátis 14 dias.",
      );
    }

    const link = document.createElement("link");
    link.rel = "stylesheet";
    link.href =
      "https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&family=Space+Grotesk:wght@500;600;700&display=swap";
    document.head.appendChild(link);

    return () => {
      document.head.removeChild(link);
    };
  }, []);

  useEffect(() => {
    handleMainLandingHashOnLoad();
  }, []);

  return (
    <div className="main-landing">
      <main className="min-h-screen text-foreground">
        <Header />
        <Hero />
        <SocialProof />
        <Pillars />
        <FeatureBento />
        <ModuleShowcase />
        <RoleShowcase />
        <HowItWorks />
        <LPCreator />
        <BetaHighlights />
        <Testimonials />
        <Pricing />
        <FAQ />
        <FinalCTA />
        <Footer />
      </main>
      {FIGHTFLOW_SUPPORT_WHATSAPP ? (
        <WhatsappFloat
          phone={FIGHTFLOW_SUPPORT_WHATSAPP}
          ctName="FitFlow"
          message="Olá! Gostaria de saber mais sobre o FitFlow e o teste grátis."
          hideIfNoPhone
        />
      ) : null}
    </div>
  );
}
