import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { Button } from "@/components/ui/button";
import { Skeleton } from "@/components/ui/skeleton";
import { buildScheduleFromCategories } from "@/lib/landingSchedule";

import { Header } from "@/components/landing/Header";
import { Hero } from "@/components/landing/Hero";
import { Sobre } from "@/components/landing/Sobre";
import { Modalidades } from "@/components/landing/Modalidades";
import { Professores } from "@/components/landing/Professores";
import { Planos } from "@/components/landing/Planos";
import { Contato } from "@/components/landing/Contato";
import { Footer } from "@/components/landing/Footer";
import { WhatsappFloat } from "@/components/landing/WhatsappFloat";
import { Galeria } from "@/components/landing/Galeria";
import { Comunidade } from "@/components/landing/Comunidade";
import { Depoimentos } from "@/components/landing/Depoimentos";
import { Horarios } from "@/components/landing/Horarios";
import { CtaExperimental } from "@/components/landing/CtaExperimental";
import { EventosLanding } from "@/components/landing/Eventos";
import { SponsorsMarquee } from "@/components/landing/SponsorsMarquee";

interface LandingPageProps {
  subdomain: string;
  customDomain?: string;
}

export default function LandingPage({ subdomain, customDomain }: LandingPageProps) {
  const unidade = useQuery(
    api.cts.getByDomain,
    customDomain
      ? { domain: customDomain, isCustom: true, publicLanding: true }
      : { domain: subdomain, publicLanding: true },
  );
  const siteActive = !!unidade && !!unidade.siteEnabled;
  const landingBundle = useQuery(
    api.publicLanding.getPublicLandingBundle,
    siteActive ? { ctId: unidade._id } : "skip",
  );

  const categories = landingBundle?.categories;
  const plans = landingBundle?.plans;
  const studentTestimonials = landingBundle?.testimonials;
  const publicSponsors = landingBundle?.sponsors;
  const studentsWithPhotos = landingBundle?.studentsWithPhotos;

  if (unidade === undefined) {
    return (
      <div className="min-h-screen bg-background p-10 space-y-10">
        <Skeleton className="h-20 w-full" />
        <Skeleton className="h-[500px] w-full" />
        <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
          <Skeleton className="h-64" />
          <Skeleton className="h-64" />
          <Skeleton className="h-64" />
        </div>
      </div>
    );
  }

  if (unidade && !unidade.siteEnabled) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[#0D1016] text-white p-6 text-center">
        <div className="max-w-md">
          <h1 className="text-4xl font-black mb-4 uppercase tracking-tighter">Site desativado</h1>
          <p className="text-[#B8BDC7] mb-8 text-lg">
            A página pública de <strong>{unidade.name}</strong> está temporariamente indisponível.
          </p>
        </div>
      </div>
    );
  }

  if (unidade === null) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[#0D1016] text-white p-6 text-center">
        <div className="max-w-md">
          <h1 className="text-4xl font-black mb-4 uppercase tracking-tighter">
            Unidade não encontrado
          </h1>
          <p className="text-[#B8BDC7] mb-8 text-lg">
            O endereço que você tentou acessar não está vinculado a nenhum Centro de Treinamento
            ativo no FitFlow.
          </p>
          <Button
            size="lg"
            className="bg-orange-500 hover:bg-orange-600 font-bold"
            onClick={() => {
              const hostname = window.location.hostname;
              const protocol = window.location.protocol;
              const port = window.location.port;
              const parts = hostname.split(".");

              let mainDomain = hostname;
              if (parts.length > 2) {
                mainDomain = parts.slice(-2).join(".");
              }

              const fullDomain = port ? `${mainDomain}:${port}` : mainDomain;
              window.location.href = `${protocol}//${fullDomain}`;
            }}
          >
            Voltar para o Início
          </Button>
        </div>
      </div>
    );
  }

  const horariosData = buildScheduleFromCategories(categories ?? undefined);

  const hasProfessores =
    Array.isArray(unidade.landingPage?.teachers) && unidade.landingPage.teachers.length > 0;

  const hasSponsors = (publicSponsors?.length ?? 0) > 0;

  const hasComunidade = (studentsWithPhotos?.length ?? 0) > 0;

  const plansData =
    plans && Array.isArray(plans)
      ? plans.map((p) => ({
          name: p.name || "",
          price: p.amount || 0,
          type: p.type || "monthly",
          description: p.description || "",
          highlight:
            (p.name || "").toLowerCase().includes("completo") ||
            (p.name || "").toLowerCase().includes("vip"),
          features: [] as string[],
        }))
      : [];

  const landingTestimonials = Array.isArray(unidade.landingPage?.testimonials)
    ? unidade.landingPage.testimonials
    : [];

  const studentTestimonialItems = Array.isArray(studentTestimonials)
    ? studentTestimonials.map((t) => ({
        name: t.studentName,
        title: t.title,
        text: t.text,
        role: t.studentRole,
        image: t.studentAvatar,
        rating: t.rating,
      }))
    : [];

  const allTestimonials = [...landingTestimonials, ...studentTestimonialItems];

  const showTriboNav = hasProfessores || hasComunidade || hasSponsors;

  return (
    <div className="min-h-screen bg-background selection:bg-primary/30">
      <Header
        ctName={unidade.name}
        logoUrl={unidade.logo}
        showComunidade={showTriboNav}
        showEventsLink={!!unidade.eventsEnabled}
        showStoreLink={!!unidade.storeEnabled}
      />

      <main>
        <Hero
          data={unidade.landingPage?.hero}
          galleryItems={unidade.landingPage?.gallery?.items}
          testimonials={allTestimonials}
        />
        {hasSponsors && <SponsorsMarquee sponsors={publicSponsors} />}
        <Sobre data={unidade.landingPage?.about} />
        <Modalidades data={unidade.landingPage?.modalities} />
        <Professores data={unidade.landingPage?.teachers} />
        <Horarios data={horariosData} isLoading={categories === undefined} />
        <Planos data={plansData} />
        <Galeria data={unidade.landingPage?.gallery} />
        {hasComunidade && studentsWithPhotos && <Comunidade students={studentsWithPhotos} />}

        {unidade.eventsEnabled && (
          <EventosLanding
            subdomain={subdomain}
            customDomain={customDomain}
            data={unidade.landingPage?.events}
          />
        )}

        {allTestimonials.length > 0 && <Depoimentos data={allTestimonials} />}

        <CtaExperimental phone={unidade.phone} ctName={unidade.name} />
        <Contato
          data={{
            address: unidade.address,
            phone: unidade.phone,
            email: unidade.email,
            instagram: unidade.instagram,
            facebook: unidade.facebook,
            youtube: unidade.youtube,
            googleMapsUrl: unidade.landingPage?.contact?.googleMapsUrl,
          }}
        />
      </main>

      <Footer ctName={unidade.name} logoUrl={unidade.logo} />
      <WhatsappFloat phone={unidade.phone} ctName={unidade.name} />
    </div>
  );
}
