import { useMemo } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useMyCTWithLanding } from "@/hooks/use-my-ct-landing";
import { buildGalleryInitialData } from "@/lib/buildVisualEditorInitialData";
import type { MarketingTab } from "@/lib/marketingRoutes";

function getCurrentMonth(): string {
  const now = new Date();
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, "0")}`;
}

export type MarketingAlert = {
  id: string;
  message: string;
  href: string;
  severity: "warning" | "info";
};

export type MarketingOverviewTutorial = {
  _id: Id<"ctTutorials">;
  title: string;
  active: boolean;
  sourceType: "youtube" | "upload";
};

export type MarketingOverviewSponsor = {
  _id: Id<"sponsors">;
  name: string;
  logoUrl?: string | null;
  showOnSite?: boolean;
  showOnTv?: boolean;
};

export type MarketingOverviewPlan = {
  _id: Id<"sponsorPlans">;
  name: string;
  amount: number;
  active: boolean;
};

function shouldLoadTestimonials(activeTab: MarketingTab) {
  return activeTab === "overview" || activeTab === "depoimentos";
}

function shouldLoadTutorials(activeTab: MarketingTab) {
  return activeTab === "overview";
}

function shouldLoadSponsors(activeTab: MarketingTab) {
  return activeTab === "overview";
}

function shouldLoadPlans(activeTab: MarketingTab) {
  return activeTab === "overview" || activeTab === "pagamentos" || activeTab === "planos";
}

function shouldLoadPayments(activeTab: MarketingTab) {
  return activeTab === "overview" || activeTab === "pagamentos";
}

function shouldLoadLanding(activeTab: MarketingTab) {
  return activeTab === "overview";
}

export function useMarketingOverview(token: string | null, activeTab: MarketingTab = "overview") {
  const myCT = useMyCTWithLanding();
  const loadLanding = shouldLoadLanding(activeTab);

  const testimonials = useQuery(
    api.testimonials.listByCT,
    token && shouldLoadTestimonials(activeTab) ? { token } : "skip",
  );

  const tutorials = useQuery(
    api.tutorials.listAdmin,
    token && shouldLoadTutorials(activeTab) ? { token } : "skip",
  );

  const sponsors = useQuery(
    api.sponsors.list,
    token && shouldLoadSponsors(activeTab) ? { token } : "skip",
  );

  const plans = useQuery(
    api.sponsorPlans.list,
    token && shouldLoadPlans(activeTab) ? { token } : "skip",
  );

  const referenceMonth = getCurrentMonth();
  const payments = useQuery(
    api.sponsorPayments.listByCt,
    token && shouldLoadPayments(activeTab) ? { token, referenceMonth } : "skip",
  );

  return useMemo(() => {
    const testimonialList = testimonials ?? [];
    const tutorialList = tutorials ?? [];
    const sponsorList = sponsors ?? [];
    const planList = plans ?? [];
    const paymentList = payments ?? [];

    const gallery = loadLanding && myCT ? buildGalleryInitialData(myCT.landingPage) : null;
    const hero = loadLanding ? myCT?.landingPage?.hero : undefined;
    const heroImage = hero?.backgroundImageId || hero?.backgroundImage || null;
    const heroTitle = hero?.title?.trim() ?? "";
    const galleryPhotos = gallery?.items.filter((i) => i.image).length ?? 0;
    const galleryAchievements = gallery?.achievements.length ?? 0;

    const pendingTestimonials = testimonialList.filter((t) => t.status === "pending").length;
    const approvedTestimonials = testimonialList.filter((t) => t.status === "approved").length;

    const activeTutorials = tutorialList.filter((t) => t.active);
    const sponsorsOnSite = sponsorList.filter((s) => s.showOnSite).length;
    const sponsorsOnTv = sponsorList.filter((s) => s.showOnTv).length;
    const activePlans = planList.filter((p) => p.active);

    const pendingPayments = paymentList.filter((p) => p.displayStatus === "pending").length;
    const latePayments = paymentList.filter((p) => p.displayStatus === "late").length;
    const monthRevenue = paymentList
      .filter((p) => p.displayStatus === "paid")
      .reduce((sum, p) => sum + (p.expectedAmount ?? 0), 0);

    const healthChecks = [
      Boolean(heroTitle && heroImage),
      galleryPhotos > 0,
      approvedTestimonials > 0,
      activeTutorials.length > 0,
      sponsorsOnSite > 0,
    ];
    const siteHealthScore = Math.round(
      (healthChecks.filter(Boolean).length / healthChecks.length) * 100,
    );

    const alerts: MarketingAlert[] = [];

    if (pendingTestimonials > 0) {
      alerts.push({
        id: "pending-testimonials",
        message: `${pendingTestimonials} depoimento${pendingTestimonials !== 1 ? "s" : ""} aguardando moderação`,
        href: "/marketing/depoimentos",
        severity: "warning",
      });
    }
    if (latePayments > 0) {
      alerts.push({
        id: "late-payments",
        message: `${latePayments} cobrança${latePayments !== 1 ? "s" : ""} inadimplente${latePayments !== 1 ? "s" : ""}`,
        href: "/marketing/pagamentos",
        severity: "warning",
      });
    }
    if (!heroImage) {
      alerts.push({
        id: "no-hero",
        message: "Site sem imagem de capa — personalize o hero",
        href: "/marketing/site",
        severity: "info",
      });
    }
    if (galleryPhotos === 0) {
      alerts.push({
        id: "empty-gallery",
        message: "Galeria de resultados vazia",
        href: "/marketing/resultados",
        severity: "info",
      });
    }

    const isLoading =
      (loadLanding && myCT === undefined) ||
      (token !== null && shouldLoadTestimonials(activeTab) && testimonials === undefined) ||
      (token !== null && shouldLoadTutorials(activeTab) && tutorials === undefined) ||
      (token !== null && shouldLoadSponsors(activeTab) && sponsors === undefined) ||
      (token !== null && shouldLoadPlans(activeTab) && plans === undefined) ||
      (token !== null && shouldLoadPayments(activeTab) && payments === undefined);

    return {
      isLoading,
      siteHealthScore,
      stats: {
        heroTitle,
        heroImage,
        galleryPhotos,
        galleryAchievements,
        testimonialsTotal: testimonialList.length,
        pendingTestimonials,
        approvedTestimonials,
        tutorialsTotal: tutorialList.length,
        activeTutorials: activeTutorials.length,
        sponsorsTotal: sponsorList.length,
        sponsorsOnSite,
        sponsorsOnTv,
        plansTotal: planList.length,
        activePlans: activePlans.length,
        pendingPayments,
        latePayments,
        monthRevenue,
        monthCharges: paymentList.length,
      },
      alerts,
      previews: {
        galleryImages: (gallery?.items ?? [])
          .filter((i) => i.image)
          .slice(0, 3)
          .map((i) => i.image),
        activeTutorials: activeTutorials.slice(0, 6) as MarketingOverviewTutorial[],
        sponsorLogos: sponsorList
          .filter((s) => s.logoUrl)
          .slice(0, 8) as MarketingOverviewSponsor[],
        activePlans: activePlans.slice(0, 3) as MarketingOverviewPlan[],
      },
    };
  }, [myCT, testimonials, tutorials, sponsors, plans, payments, token, activeTab, loadLanding]);
}
