import { createFileRoute } from "@tanstack/react-router";
import { Hero } from "@/components/booking/hero";
import { ArtistsSection } from "@/components/booking/artists-section";
import { GallerySection } from "@/components/booking/gallery-section";
import { BookingForm } from "@/components/booking/booking-form";
import { SiteFooter } from "@/components/booking/site-footer";
import { useSmoothScroll } from "@/hooks/use-smooth-scroll";

const title = "Agende sua tatuagem — Corvo Negro Estúdio";
const description =
  "Reserve sua sessão no Corvo Negro: escolha estilo, tatuador, data e horário em poucos passos. Blackwork, fine line, old school e realismo.";

export const Route = createFileRoute("/")({
  head: () => ({
    meta: [
      { title },
      { name: "description", content: description },
      { property: "og:title", content: title },
      { property: "og:description", content: description },
    ],
  }),
  component: Index,
});

function Index() {
  useSmoothScroll();

  return (
    <main className="min-h-screen bg-background">
      <Hero />
      <ArtistsSection />
      <GallerySection />
      <BookingForm />
      <SiteFooter />
    </main>
  );
}
