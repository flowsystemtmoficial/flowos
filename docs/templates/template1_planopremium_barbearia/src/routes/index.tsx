import { createFileRoute } from "@tanstack/react-router";

import { SiteNav } from "@/components/booking/site-nav";
import { Hero } from "@/components/booking/hero";
import { ServicesSection } from "@/components/booking/services-section";
import { BarbersSection } from "@/components/booking/barbers-section";
import { BookingSection } from "@/components/booking/booking-section";
import { TestimonialsSection } from "@/components/booking/testimonials-section";
import { LocationSection } from "@/components/booking/location-section";

const title = "Navalha Barber Studio — Agende seu corte em Fortaleza";
const description =
  "Agende corte, barba navalhada ou combo completo com o barbeiro da sua escolha. Horários reais, atendimento no tempo marcado.";

export const Route = createFileRoute("/")({
  head: () => ({
    meta: [
      { title },
      { name: "description", content: description },
      { property: "og:title", content: title },
      { property: "og:description", content: description },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Index,
});

function Index() {
  return (
    <main className="min-h-screen bg-background">
      <SiteNav />
      <Hero />
      <ServicesSection />
      <BarbersSection />
      <BookingSection />
      <TestimonialsSection />
      <LocationSection />
    </main>
  );
}
