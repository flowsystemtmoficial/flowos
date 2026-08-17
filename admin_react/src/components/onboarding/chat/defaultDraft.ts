import { DEFAULT_NOTIFICATION_PREFS } from "@/components/settings/NotificationPrefsPanel";
import { applyModalitySectionHeaders, MODALITY_SECTION_SUBTITLE } from "@/lib/landingModalities";
import { defaultHeroStatsForFoundedYear } from "@/lib/ctLandingDefaults";
import type { OnboardingDraft } from "./types";

export function createDefaultDraft(): OnboardingDraft {
  return {
    notificationPrefs: { ...DEFAULT_NOTIFICATION_PREFS },
    modulePrefs: {
      storeEnabled: false,
      eventsEnabled: false,
      siteEnabled: false,
      sponsorsEnabled: false,
    },
    draftPlanName: "",
    draftPlanDescription: "",
    draftPlanAmount: 99,
    draftPlanType: "monthly",
    createdPlanNames: [],
    turmaForm: {
      name: "",
      schedule: "",
      time: "",
      startTime: "19:00",
      endTime: "20:00",
      selectedDays: [],
      selectedModalities: [],
      selectedTargets: ["Adulto"],
      selectedGenders: ["Misto"],
      target: "Adulto",
      iconType: "karate",
    },
    modalitiesEditor: applyModalitySectionHeaders({
      sectionTitle: "",
      sectionSubtitle: MODALITY_SECTION_SUBTITLE,
      items: [],
    }),
    modalitiesList: [],
    settingsForm: {
      phone: "",
      foundedYear: "",
      address: "",
      instagram: "",
      facebook: "",
      youtube: "",
      logo: "",
    },
    landingForm: {
      heroTitle: "",
      heroSubtitle: "",
      heroBackgroundImage: "",
      heroBackgroundImageId: "",
      heroStats: defaultHeroStatsForFoundedYear(),
    },
    shareAck: false,
  };
}
