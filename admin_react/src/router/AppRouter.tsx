import { useEffect, lazy, Suspense } from "react";
import { Route, Switch, useLocation } from "wouter";
import { useCtDomain } from "@/hooks/use-ct-domain";
import { getCtRoutingContext } from "@/lib/ct-routing";
import { PageLoader } from "@/router/PageLoader";
import { MainLandingPage, PatrocinadoresTelaoPage } from "@/router/nativeBuildLazy";
import { getAppFlutterUrl } from "@/lib/appFlutterUrl";

const LandingPage = lazy(() => import("@/pages/LandingPage"));
const TermsOfUse = lazy(() => import("@/pages/TermsOfUse"));
const PrivacyPolicy = lazy(() => import("@/pages/PrivacyPolicy"));

function AppFlutterRedirect() {
  const [location] = useLocation();

  useEffect(() => {
    window.location.href = getAppFlutterUrl(location);
  }, [location]);

  return <PageLoader />;
}

export function AppRouter() {
  const [location] = useLocation();
  const ctDomain = useCtDomain();
  const { subdomain, isCTSubdomain, isCTCustomDomain, customDomainHostname } =
    getCtRoutingContext(ctDomain);

  if (ctDomain.isLoading) {
    return <PageLoader />;
  }

  if (isCTSubdomain || isCTCustomDomain) {
    if (location === "/telao-patrocinadores") {
      return (
        <Suspense fallback={<PageLoader />}>
          <PatrocinadoresTelaoPage />
        </Suspense>
      );
    }
    if (location === "/") {
      return (
        <Suspense fallback={<PageLoader />}>
          <LandingPage subdomain={subdomain} customDomain={customDomainHostname} />
        </Suspense>
      );
    }
  }

  return (
    <Suspense fallback={<PageLoader />}>
      <Switch>
        <Route path="/" component={MainLandingPage} />
        <Route path="/termos" component={TermsOfUse} />
        <Route path="/privacidade" component={PrivacyPolicy} />
        <Route path="/telao-patrocinadores">
          {() => (
            <Suspense fallback={<PageLoader />}>
              <PatrocinadoresTelaoPage />
            </Suspense>
          )}
        </Route>
        {/* Redireciona qualquer rota administrativa ou desconhecida para o app_flutter */}
        <Route component={AppFlutterRedirect} />
      </Switch>
    </Suspense>
  );
}
