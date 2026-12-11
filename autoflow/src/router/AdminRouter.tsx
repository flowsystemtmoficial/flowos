import { Suspense, lazy } from "react";
import { Route, Redirect, Switch, useLocation } from "wouter";

import NotFound from "@/pages/not-found";
import { AdminProtectedRoute } from "@/components/AdminProtectedRoute";
import { AdminLayout } from "@/components/admin/AdminLayout";
import { AdminAuthProvider } from "@/hooks/use-admin-auth";
import { PageLoader } from "@/router/PageLoader";
import { ADMIN_BASE, adminPath } from "@/lib/urls";

const AdminLogin = lazy(() => import("@/pages/admin/Login"));
const CRMLeads = lazy(() => import("@/pages/admin/CRMLeads"));
const CrmActions = lazy(() => import("@/pages/admin/CrmActions"));
const CrmLeadsList = lazy(() => import("@/pages/admin/CrmLeadsList"));
const CrmLeadDetail = lazy(() => import("@/pages/admin/CrmLeadDetail"));
const CrmMessages = lazy(() => import("@/pages/admin/CrmMessages"));
const EditorialCalendar = lazy(() => import("@/pages/admin/EditorialCalendar"));
const PilotoAtivo = lazy(() => import("@/pages/admin/pilots/PilotoAtivo"));
const TestCtFlow = lazy(() => import("@/pages/admin/TestCtFlow"));
const ProspectingMap = lazy(() => import("@/pages/admin/ProspectingMap"));
const AdminTasks = lazy(() => import("@/pages/admin/Tasks"));
const AdminConta = lazy(() => import("@/pages/admin/Conta"));
const AdminBackup = lazy(() => import("@/pages/admin/Backup"));

const ValidationDashboard = lazy(() => import("@/pages/admin/validation/Dashboard"));
const ValidationPilots = lazy(() => import("@/pages/admin/validation/Pilots"));
const ValidationConversations = lazy(
  () => import("@/pages/admin/validation/Conversations"),
);
const ValidationBlockers = lazy(() => import("@/pages/admin/validation/Blockers"));
const ValidationPilotIssues = lazy(() => import("@/pages/admin/validation/PilotIssues"));
const ValidationFeatureRequests = lazy(
  () => import("@/pages/admin/validation/FeatureRequests"),
);
const ValidationLearnings = lazy(() => import("@/pages/admin/validation/Learnings"));
const ValidationScripts = lazy(() => import("@/pages/admin/validation/Scripts"));
const ValidationDecisions = lazy(() => import("@/pages/admin/validation/Decisions"));

const CrmLeadsListRedirect = lazy(() =>
  import("@/pages/admin/CrmRedirect").then((m) => ({
    default: m.CrmLeadsListRedirect,
  })),
);
const CrmLeadDetailRedirect = lazy(() =>
  import("@/pages/admin/CrmRedirect").then((m) => ({
    default: m.CrmLeadDetailRedirect,
  })),
);
const CrmCtDetailRedirect = lazy(() =>
  import("@/pages/admin/CrmRedirect").then((m) => ({
    default: m.CrmCtDetailRedirect,
  })),
);

export function AdminRouter() {
  const [location] = useLocation();
  const loginPath = adminPath("/login");
  const isLoginPage = location === loginPath;

  return (
    <AdminAuthProvider>
      <div>
        <Suspense fallback={<PageLoader />}>
          <Switch>
            <Route path={loginPath}>
              <AdminLogin />
            </Route>
            <Route path={`${ADMIN_BASE}/*`}>
              {isLoginPage ? (
                <AdminLogin />
              ) : (
                <AdminLayout>
                  <Switch>
                    <Route path={adminPath("/crm")}>
                      <AdminProtectedRoute component={CRMLeads} />
                    </Route>
                    <Route path={adminPath("/crm/acoes")}>
                      <AdminProtectedRoute component={CrmActions} />
                    </Route>
                    <Route path={adminPath("/crm/leads")}>
                      <AdminProtectedRoute component={CrmLeadsList} />
                    </Route>
                    <Route path={adminPath("/crm/leads/:id")}>
                      <AdminProtectedRoute component={CrmLeadDetail} />
                    </Route>
                    <Route path={adminPath("/crm/mensagens")}>
                      <AdminProtectedRoute component={CrmMessages} />
                    </Route>
                    <Route path={adminPath("/crm/pilotos")}>
                      <AdminProtectedRoute component={ValidationPilots} />
                    </Route>
                    <Route path={adminPath("/crm/piloto-ativo")}>
                      <AdminProtectedRoute component={PilotoAtivo} />
                    </Route>
                    <Route path={adminPath("/crm/teste")}>
                      <AdminProtectedRoute component={TestCtFlow} />
                    </Route>
                    <Route path={adminPath("/crm/ct/:id")}>
                      <AdminProtectedRoute component={CrmCtDetailRedirect} />
                    </Route>
                    <Route path={adminPath("/mapa")}>
                      <AdminProtectedRoute component={ProspectingMap} />
                    </Route>
                    <Route path={adminPath("/calendario")}>
                      <AdminProtectedRoute component={EditorialCalendar} />
                    </Route>
                    <Route path={adminPath("/tarefas")}>
                      <AdminProtectedRoute component={AdminTasks} />
                    </Route>
                    <Route path={adminPath("/conta")}>
                      <AdminProtectedRoute component={AdminConta} />
                    </Route>
                    <Route path={adminPath("/backup")}>
                      <AdminProtectedRoute component={AdminBackup} />
                    </Route>

                    <Route path={adminPath("/validacao")}>
                      <AdminProtectedRoute component={ValidationDashboard} />
                    </Route>
                    <Route path={adminPath("/validacao/leads")}>
                      <AdminProtectedRoute component={CrmLeadsListRedirect} />
                    </Route>
                    <Route path={adminPath("/validacao/leads/:id")}>
                      <AdminProtectedRoute component={CrmLeadDetailRedirect} />
                    </Route>
                    <Route path={adminPath("/validacao/conversas")}>
                      <AdminProtectedRoute component={ValidationConversations} />
                    </Route>
                    <Route path={adminPath("/validacao/pilotos")}>
                      <Redirect to={adminPath("/crm/pilotos")} />
                    </Route>
                    <Route path={adminPath("/validacao/travas")}>
                      <AdminProtectedRoute component={ValidationBlockers} />
                    </Route>
                    <Route path={adminPath("/validacao/bugs")}>
                      <AdminProtectedRoute component={ValidationPilotIssues} />
                    </Route>
                    <Route path={adminPath("/validacao/pedidos")}>
                      <AdminProtectedRoute component={ValidationFeatureRequests} />
                    </Route>
                    <Route path={adminPath("/validacao/aprendizados")}>
                      <AdminProtectedRoute component={ValidationLearnings} />
                    </Route>
                    <Route path={adminPath("/validacao/scripts")}>
                      <AdminProtectedRoute component={ValidationScripts} />
                    </Route>
                    <Route path={adminPath("/validacao/decisoes")}>
                      <AdminProtectedRoute component={ValidationDecisions} />
                    </Route>

                    <Route path={ADMIN_BASE}>
                      <Redirect to={adminPath("/crm")} />
                    </Route>
                    <Route component={NotFound} />
                  </Switch>
                </AdminLayout>
              )}
            </Route>
            <Route path={ADMIN_BASE}>
              <Redirect to={adminPath("/crm")} />
            </Route>
          </Switch>
        </Suspense>
      </div>
    </AdminAuthProvider>
  );
}
