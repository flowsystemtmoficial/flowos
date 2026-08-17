import type { HeroStat } from "@/lib/landingStats";
import { parseLandingModalities } from "@/lib/landingModalities";
import {
  defaultAboutDescription,
  defaultBadgeYear,
  defaultHeroStatsForFoundedYear,
  type LandingPageLike,
} from "@/lib/ctLandingDefaults";
import type { MyCTWithLanding } from "@/hooks/use-my-ct-landing";

export interface GalleryData {
  title: string;
  subtitle: string;
  items: Array<{
    image: string;
    span?: string;
    alt?: string;
  }>;
  achievements: Array<{
    value: string;
    label: string;
  }>;
  showAchievements?: boolean;
}

export const DEFAULT_GALLERY: GalleryData = {
  title: "Resultados no papel",
  subtitle: "Galeria & Conquistas",
  items: [
    { image: "", span: "row-span-2", alt: "Galeria 1" },
    { image: "", span: "col-span-2", alt: "Galeria 2" },
    { image: "", span: "", alt: "Galeria 3" },
    { image: "", span: "col-span-2", alt: "Galeria 4" },
    { image: "", span: "row-span-2", alt: "Galeria 5" },
    { image: "", span: "", alt: "Galeria 6" },
  ],
  achievements: [
    { value: "47", label: "Campeões formados" },
    { value: "12", label: "Atletas no UFC/ONE" },
    { value: "180+", label: "Medalhas IBJJF" },
    { value: "5", label: "Cinturões nacionais" },
  ],
};

export function buildGalleryInitialData(landing?: LandingPageLike): GalleryData {
  const gallery = landing?.gallery;
  if (isGalleryData(gallery)) {
    return gallery;
  }
  return DEFAULT_GALLERY;
}

function isGalleryData(gallery: unknown): gallery is GalleryData {
  return (
    typeof gallery === "object" &&
    gallery !== null &&
    !Array.isArray(gallery) &&
    "title" in gallery &&
    "subtitle" in gallery &&
    "items" in gallery &&
    "achievements" in gallery &&
    Array.isArray((gallery as GalleryData).items)
  );
}

export interface VisualEditorLandingData {
  hero: {
    tagline?: string;
    title: string;
    subtitle: string;
    backgroundImage?: string;
    backgroundImageId?: string;
    stats: HeroStat[];
  };
  about: {
    title: string;
    subtitle?: string;
    description: string;
    image?: string;
    badgeYear?: string;
    badgeLabel?: string;
    features?: Array<{
      title: string;
      description: string;
      icon?: string;
    }>;
  };
  testimonials: Array<{
    name: string;
    text: string;
    role: string;
    image?: string;
    alt?: string;
  }>;
  modalities: {
    title: string;
    subtitle?: string;
    items: Array<{
      alt?: string;
      name: string;
      description: string;
      image?: string;
      icon?: string;
    }>;
  };
  contact: {
    whatsapp?: string;
    googleMapsUrl?: string;
  };
  events?: {
    enabled?: boolean;
    title?: string;
    subtitle?: string;
  };
}

const DEFAULT_ABOUT_FEATURES = [
  {
    title: "Metodologia campeã",
    description: "Programa estruturado com base em equipes que formam campeões mundiais.",
    icon: "Trophy",
  },
  {
    title: "Estrutura completa",
    description: "Modalidades Ativas profissional, ringue, octógono, sala de força e vestiários.",
    icon: "Dumbbell",
  },
  {
    title: "Turmas reduzidas",
    description: "Acompanhamento individual com correção técnica em cada treino.",
    icon: "Users",
  },
  {
    title: "Ambiente seguro",
    description: "Zero tolerância à toxicidade. Respeito é a primeira lição.",
    icon: "ShieldCheck",
  },
] as const;

export function buildVisualEditorInitialData(myCT: MyCTWithLanding): VisualEditorLandingData {
  const landing = myCT.landingPage as LandingPageLike | undefined;
  const hero = landing?.hero;
  const events = landing?.events as VisualEditorLandingData["events"] | undefined;
  const testimonials = landing?.testimonials as VisualEditorLandingData["testimonials"] | undefined;

  return {
    hero: {
      tagline: hero?.tagline ?? "Centro de treinamento de elite",
      title: hero?.title ?? "Forjado no modalidades ativas.\nProvado no ringue.",
      subtitle:
        hero?.subtitle ??
        "MMA, Jiu-Jitsu, Muay Thai e Boxe com mestres formadores de campeões. Disciplina, técnica e resultado — para iniciantes a competidores.",
      backgroundImage: hero?.backgroundImage ?? "",
      backgroundImageId: hero?.backgroundImageId ?? "",
      stats:
        hero?.stats && hero.stats.length > 0
          ? hero.stats
          : defaultHeroStatsForFoundedYear(myCT.foundedYear),
    },
    about: {
      title: landing?.about?.title ?? "Mais que uma academia.\nUma irmandade.",
      subtitle: landing?.about?.subtitle ?? "SOBRE O Unidade",
      description:
        landing?.about?.description ?? defaultAboutDescription(myCT.name, myCT.foundedYear),
      image: landing?.about?.image ?? "",
      badgeYear: landing?.about?.badgeYear ?? defaultBadgeYear(myCT.foundedYear),
      badgeLabel: landing?.about?.badgeLabel ?? "FORJANDO ATLETAS",
      features:
        landing?.about?.features && landing.about.features.length > 0
          ? landing.about.features
          : [...DEFAULT_ABOUT_FEATURES],
    },
    testimonials: testimonials ?? [],
    contact: {
      whatsapp: myCT.phone ?? "",
      googleMapsUrl: landing?.contact?.googleMapsUrl ?? "",
    },
    modalities: parseLandingModalities(landing?.modalities),
    events: {
      enabled: myCT.eventsEnabled ? (events?.enabled ?? true) : false,
      title: events?.title ?? "Próximos Eventos",
      subtitle: events?.subtitle ?? "Faça parte da nossa história",
    },
  };
}
