import { useEffect, lazy, Suspense } from "react";
import { Route, Redirect, Switch, useLocation } from "wouter";
import { useQuery } from "convex/react";

import { api } from "@convex/_generated/api";

import NotFound from "@/pages/not-found";
import { CtPageMeta } from "@/components/CtPageMeta";
import { Layout } from "@/components/Layout";
import { useAuth } from "@/hooks/use-auth";
import { PageLoader } from "@/router/PageLoader";
import { isAdminOnlyRoute } from "@/router/routes";
import { AdminRouter } from "@/router/AdminRouter";
import { isAdminRoute, isLegacyAdminRoute, legacyAdminRedirect, parseTenantRoute } from "@/lib/urls";

const Dashboard = lazy(() => import("@/pages/Dashboard"));
const Veiculos = lazy(() => import("@/pages/Veiculos"));
const VeiculoDetalhe = lazy(() => import("@/pages/VeiculoDetalhe"));
const Clientes = lazy(() => import("@/pages/Clientes"));
const ClienteDetalhe = lazy(() => import("@/pages/ClienteDetalhe"));
const Configuracoes = lazy(() => import("@/pages/Configuracoes"));
const Financeiro = lazy(() => import("@/pages/Financeiro"));
const InfinityPayIntegracao = lazy(() => import("@/pages/integracoes/InfinityPayIntegracao"));
const Login = lazy(() => import("@/pages/Login"));
const FirstAccess = lazy(() => import("@/pages/FirstAccess"));
const ForgotPassword = lazy(() => import("@/pages/ForgotPassword"));
const CTLogin = lazy(() => import("@/pages/CTLogin"));
const TenantAutoatendimento = lazy(() => import("@/pages/TenantAutoatendimento"));
const TermsOfUse = lazy(() => import("@/pages/TermsOfUse"));
const PrivacyPolicy = lazy(() => import("@/pages/PrivacyPolicy"));
const Onboarding = lazy(() => import("@/pages/Onboarding"));

function ProtectedRoute({ component: Component, ...rest }: { component: React.ComponentType }) {
  const [location, setLocation] = useLocation();
  const { user, token, isLoading: authLoading } = useAuth();

  const onboardingHint = useQuery(
    api.onboarding.getOnboardingBannerHint,
    token && user?.role === "admin" ? { token } : "skip",
  );

  useEffect(() => {
    if (
      !authLoading &&
      !user &&
      !["/login", "/forgot-password", "/primeiro-acesso"].includes(location)
    ) {
      setLocation("/login");
    }
  }, [user, authLoading, location, setLocation]);

  const needsOnboardingCheck = user?.role === "admin" && !!token;

  if (authLoading || (needsOnboardingCheck && onboardingHint === undefined)) {
    return <PageLoader />;
  }

  if (!user && ["/login", "/forgot-password", "/primeiro-acesso"].includes(location)) {
    return null;
  }

  if (!user) return null;

  if (user.role !== "admin" && isAdminOnlyRoute(location)) {
    return <Redirect to="/" />;
  }

  if (
    user.role === "admin" &&
    onboardingHint?.showOnboardingBanner &&
    location !== "/onboarding"
  ) {
    return <Redirect to="/onboarding" />;
  }

  return (
    <Layout>
      <Suspense fallback={<PageLoader />}>
        <Component {...rest} />
      </Suspense>
    </Layout>
  );
}

export function AppRouter() {
  const [location] = useLocation();
  const { user, isLoading } = useAuth();
  const pathWithoutQuery = location.split("?")[0] ?? location;

  if (isAdminRoute(pathWithoutQuery)) {
    return <AdminRouter />;
  }

  if (isLegacyAdminRoute(location)) {
    return <Redirect to={legacyAdminRedirect(location)} />;
  }

  const tenantRoute = parseTenantRoute(pathWithoutQuery);
  if (tenantRoute) {
    const { slug, rest } = tenantRoute;
    const tenantRest = rest || "/login";
    if (tenantRest === "/login" || tenantRest.startsWith("/login/")) {
      return (
        <Suspense fallback={<PageLoader />}>
          <CTLogin slug={slug} />
        </Suspense>
      );
    }
    if (tenantRest === "/autoatendimento" || tenantRest.startsWith("/autoatendimento")) {
      return (
        <Suspense fallback={<PageLoader />}>
          <TenantAutoatendimento slug={slug} />
        </Suspense>
      );
    }
    if (tenantRest === "/" || tenantRest === "") {
      return <Redirect to={`/t/${encodeURIComponent(slug)}/login`} />;
    }
  }

  if (pathWithoutQuery === "/" && !user && !isLoading) {
    return <Redirect to="/login" />;
  }

  return (
    <Suspense fallback={<PageLoader />}>
      <CtPageMeta />
      <Switch>
        <Route path="/login" component={Login} />
        <Route path="/primeiro-acesso" component={FirstAccess} />
        <Route path="/forgot-password" component={ForgotPassword} />
        <Route path="/termos" component={TermsOfUse} />
        <Route path="/privacidade" component={PrivacyPolicy} />
        <Route path="/">
          {(params) => <ProtectedRoute component={Dashboard} {...params} />}
        </Route>
        <Route path="/veiculo/:id">
          {(params) => <ProtectedRoute component={VeiculoDetalhe} {...params} />}
        </Route>
        <Route path="/veiculos">
          <Redirect to="/veiculos/carros" />
        </Route>
        <Route path="/veiculos/:section">
          {(params) => <ProtectedRoute component={Veiculos} {...params} />}
        </Route>
        <Route path="/clientes/:id">
          {(params) => <ProtectedRoute component={ClienteDetalhe} {...params} />}
        </Route>
        <Route path="/clientes">
          {(params) => <ProtectedRoute component={Clientes} {...params} />}
        </Route>
        <Route path="/financeiro">
          <Redirect to="/financeiro/visao-geral" />
        </Route>
        <Route path="/financeiro/:section">
          {(params) => <ProtectedRoute component={Financeiro} {...params} />}
        </Route>
        <Route path="/configuracoes/integracoes/infinitypay">
          {(params) => <ProtectedRoute component={InfinityPayIntegracao} {...params} />}
        </Route>
        <Route path="/configuracoes/:section">
          {(params) => <ProtectedRoute component={Configuracoes} {...params} />}
        </Route>
        <Route path="/configuracoes">
          <Redirect to="/configuracoes/perfil" />
        </Route>
        <Route path="/administracao">
          <Redirect to="/configuracoes/admin" />
        </Route>
        <Route path="/perfil">
          <Redirect to="/configuracoes/perfil" />
        </Route>
        <Route path="/seguranca">
          <Redirect to="/configuracoes/seguranca" />
        </Route>
        <Route path="/integracoes/infinitypay">
          <Redirect to="/configuracoes/integracoes/infinitypay" />
        </Route>
        <Route path="/integracoes">
          <Redirect to="/configuracoes/integracoes" />
        </Route>
        <Route path="/onboarding">
          {(params) => <ProtectedRoute component={Onboarding} {...params} />}
        </Route>
        <Route component={NotFound} />
      </Switch>
    </Suspense>
  );
}
