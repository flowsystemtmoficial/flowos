import { useEffect } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { Link } from "wouter";
import { Button } from "@/components/ui/button";
import { Skeleton } from "@/components/ui/skeleton";

import { Header } from "@/components/landing/Header";
import { Footer } from "@/components/landing/Footer";
import { WhatsappFloat } from "@/components/landing/WhatsappFloat";
import { TriboHero } from "@/components/tribo/TriboHero";
import { TriboSectionNav } from "@/components/tribo/TriboSectionNav";
import { TriboInstructors } from "@/components/tribo/TriboInstructors";
import { TriboStudents } from "@/components/tribo/TriboStudents";
import { TriboSponsors, type TriboSponsor } from "@/components/tribo/TriboSponsors";
import { TriboCTA } from "@/components/tribo/TriboCTA";

interface TriboPublicaProps {
  subdomain: string;
  customDomain?: string;
}

export default function TriboPublica({ subdomain, customDomain }: TriboPublicaProps) {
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

  useEffect(() => {
    if (unidade?.name) {
      document.title = `A Tribo | ${unidade.name}`;
    } else {
      document.title = "A Tribo";
    }
  }, [unidade?.name]);

  if (unidade === undefined) {
    return (
      <div className="min-h-screen bg-background p-10 space-y-10">
        <Skeleton className="h-20 w-full" />
        <Skeleton className="h-[500px] w-full" />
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
          <Button size="lg" className="bg-orange-500 hover:bg-orange-600 font-bold" asChild>
            <Link href="/">Voltar ao início</Link>
          </Button>
        </div>
      </div>
    );
  }

  const teachers = Array.isArray(unidade.landingPage?.teachers) ? unidade.landingPage.teachers : [];
  const studentsWithPhotos = landingBundle?.studentsWithPhotos ?? [];
  const sponsors: TriboSponsor[] = (landingBundle?.sponsors ?? []).map((s) => ({
    _id: s._id,
    name: s.name,
    logoUrl: s.logoUrl,
    website: s.website,
    planName: s.planName,
  }));
  const stats = landingBundle?.stats ?? {
    activeStudentCount: 0,
    visibleInstructorCount: teachers.length,
    visibleSponsorCount: sponsors.length,
  };

  return (
    <div className="min-h-screen bg-background selection:bg-primary/30 pb-safe-min-md">
      <Header
        ctName={unidade.name}
        logoUrl={unidade.logo}
        homeHref="/"
        navVariant="tribo"
        showExperimentalCta={false}
        showEventsLink={!!unidade.eventsEnabled}
        showStoreLink={!!unidade.storeEnabled}
      />

      <main>
        <TriboHero
          ctName={unidade.name}
          primaryColor={unidade.primaryColor}
          stats={stats}
          instructors={teachers}
          students={studentsWithPhotos}
        />
        <TriboSectionNav />
        <TriboInstructors instructors={teachers} />
        <TriboStudents
          students={studentsWithPhotos}
          activeStudentCount={stats.activeStudentCount}
        />
        <TriboSponsors sponsors={sponsors} />
        <TriboCTA />
      </main>

      <Footer
        ctName={unidade.name}
        logoUrl={unidade.logo}
        socials={{
          instagram: unidade.instagram,
          facebook: unidade.facebook,
          youtube: unidade.youtube,
        }}
      />
      <WhatsappFloat phone={unidade.phone} ctName={unidade.name} />
    </div>
  );
}
