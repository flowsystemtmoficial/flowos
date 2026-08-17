import type { HeroStat } from "@/lib/landingStats";
import {
  formatYearsOfHistory,
  isYearsSinceFoundedStat,
  isActiveStudentsStat,
} from "@/lib/landingStats";

const DEFAULT_ABOUT_DESCRIPTION =
  "Desde 2013, o Unidade Vanguarda transforma vidas pelo combate. Aqui não existe atalho — só treino duro, técnica refinada e a disciplina que atravessa o modalidades ativas e entra na sua vida.";

const DEFAULT_BADGE_YEAR = "2013";

export function isGenericAboutDescription(description: string | undefined): boolean {
  if (!description?.trim()) return true;
  const d = description.trim();
  return d === DEFAULT_ABOUT_DESCRIPTION || /Desde\s+2013/i.test(d);
}

export function isGenericBadgeYear(badgeYear: string | undefined): boolean {
  if (!badgeYear?.trim()) return true;
  return badgeYear.trim() === DEFAULT_BADGE_YEAR;
}

export function buildDefaultAboutDescription(ctName: string, foundedYear: number): string {
  return `Desde ${foundedYear}, o ${ctName} transforma vidas pelo combate. Aqui não existe atalho — só treino duro, técnica refinada e a disciplina que atravessa o modalidades ativas e entra na sua vida.`;
}

export type LandingPageLike = {
  hero?: {
    tagline?: string;
    title?: string;
    subtitle?: string;
    backgroundImage?: string;
    backgroundImageId?: string;
    stats?: HeroStat[];
  };
  about?: {
    title?: string;
    subtitle?: string;
    description?: string;
    image?: string;
    badgeYear?: string;
    badgeLabel?: string;
    features?: Array<{
      title: string;
      description: string;
      icon?: string;
    }>;
  };
  contact?: {
    whatsapp?: string;
    googleMapsUrl?: string;
  };
  [key: string]: unknown;
};

export function seedLandingPageFromFoundedYear(
  existing: LandingPageLike | undefined,
  foundedYear: number,
  ctName: string,
): LandingPageLike {
  const lp = { ...(existing ?? {}) };
  const about = { ...(lp.about ?? {}) };
  const hero = { ...(lp.hero ?? {}) };

  if (isGenericBadgeYear(about.badgeYear)) {
    about.badgeYear = String(foundedYear);
  }
  if (isGenericAboutDescription(about.description)) {
    about.description = buildDefaultAboutDescription(ctName, foundedYear);
  }
  if (!about.title?.trim()) {
    about.title = "Mais que uma academia.\nUma irmandade.";
  }
  if (!about.subtitle?.trim()) {
    about.subtitle = "Sobre o Unidade";
  }

  const stats = [...(hero.stats ?? [])];
  const historyIdx = stats.findIndex(isYearsSinceFoundedStat);
  const historyStat: HeroStat = {
    value: formatYearsOfHistory(foundedYear),
    label: "Anos de História",
    source: "yearsSinceFounded",
  };

  if (historyIdx >= 0) {
    stats[historyIdx] = { ...stats[historyIdx], ...historyStat };
  } else {
    const withoutLegacyHistory = stats.filter(
      (s) => !isYearsSinceFoundedStat(s) && !/^0\+?$/.test(s.value.trim()),
    );
    stats.length = 0;
    stats.push(historyStat, ...withoutLegacyHistory);
  }

  const hasActiveStudents = stats.some(isActiveStudentsStat);
  if (!hasActiveStudents) {
    stats.push({
      value: "0",
      label: "Alunos Ativos",
      source: "activeStudents",
    });
  }

  hero.stats = stats;
  lp.about = about;
  lp.hero = hero;
  return lp;
}

export function defaultHeroStatsForFoundedYear(foundedYear?: number): HeroStat[] {
  const historyValue = foundedYear ? formatYearsOfHistory(foundedYear) : "0+";
  return [
    {
      value: historyValue,
      label: "Anos de História",
      source: "yearsSinceFounded",
    },
    {
      value: "0",
      label: "Alunos Ativos",
      source: "activeStudents",
    },
  ];
}

export function defaultBadgeYear(foundedYear?: number): string {
  return foundedYear ? String(foundedYear) : DEFAULT_BADGE_YEAR;
}

export function defaultAboutDescription(ctName: string, foundedYear?: number): string {
  if (foundedYear) {
    return buildDefaultAboutDescription(ctName, foundedYear);
  }
  return DEFAULT_ABOUT_DESCRIPTION;
}
