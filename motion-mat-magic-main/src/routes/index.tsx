import { createFileRoute } from "@tanstack/react-router";
import { SiteNav } from "@/components/site-nav";
import { Hero } from "@/components/sections/hero";
import { Marquee, Sobre, Categorias, Programacao } from "@/components/sections/mid";
import { Atletas, Inscricao, Faq, CtaFinal, Rodape } from "@/components/sections/bottom";
import { FormInscricao } from "@/components/sections/form-inscricao";
import { Local } from "@/components/sections/local";
import { Patrocinadores } from "@/components/sections/patrocinadores";
import { evento } from "@/data/event";

const title = "Guarda Aberta Open 2026 — Campeonato de Jiu-Jitsu em Fortaleza";
const description =
  "Dois dias, 12 tatames e R$ 150 mil em premiação. Inscrições abertas para gi, no-gi, kids, master e absoluto no Guarda Aberta Open 2026, em Fortaleza.";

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
    scripts: [
      {
        type: "application/ld+json",
        children: JSON.stringify({
          "@context": "https://schema.org",
          "@type": "SportsEvent",
          name: `${evento.nome} ${evento.edicao}`,
          startDate: evento.dataISO,
          eventStatus: "https://schema.org/EventScheduled",
          eventAttendanceMode: "https://schema.org/OfflineEventAttendanceMode",
          description,
          location: {
            "@type": "Place",
            name: evento.local,
            address: evento.endereco,
          },
        }),
      },
    ],
  }),
  component: Index,
});

function Index() {
  return (
    <div className="min-h-screen bg-background">
      <SiteNav />
      <main>
        <h1 className="sr-only">
          {evento.nome} {evento.edicao} — campeonato de jiu-jitsu em {evento.cidade}
        </h1>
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
        <Faq />
        <CtaFinal />
      </main>
      <Rodape />
    </div>
  );
}
