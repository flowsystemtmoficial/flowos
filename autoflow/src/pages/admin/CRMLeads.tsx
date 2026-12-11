import React from "react";
import { useLocation } from "wouter";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { CrmMetricCards } from "@/components/crm/CrmMetricCards";
import { CrmFunnelChart } from "@/components/crm/CrmFunnelChart";
import { List, MessageSquare, ListTodo } from "lucide-react";
import { adminPath } from "@/lib/urls";

export default function CRMLeads() {
  const { adminPassword } = useAdminAuth();
  const [, setLocation] = useLocation();

  const dashboard = useQuery(
    api.crmExecution.getCrmDashboard,
    adminPassword ? { adminPassword, now: Date.now() } : "skip",
  );

  const migrate = useMutation(api.crmExecution.migrateCrmLeadStatuses);

  return (
    <div className="p-6 space-y-8 max-w-7xl mx-auto">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-3xl font-bold tracking-tight">CRM FightFlow</h1>
          <p className="text-muted-foreground">
            Visão estratégica — métricas e funil de conversão
          </p>
        </div>
        <div className="flex flex-wrap gap-2">
          <Button onClick={() => setLocation(adminPath("/crm/acoes"))}>
            <ListTodo className="h-4 w-4 mr-2" />
            Tela de Ações
          </Button>
          <Button variant="outline" onClick={() => setLocation(adminPath("/crm/leads"))}>
            <List className="h-4 w-4 mr-2" />
            Todos os leads
          </Button>
          <Button variant="outline" onClick={() => setLocation(adminPath("/crm/mensagens"))}>
            <MessageSquare className="h-4 w-4 mr-2" />
            Mensagens
          </Button>
          <Button
            variant="secondary"
            onClick={() => {
              if (adminPassword) {
                void migrate({ adminPassword }).then((r) =>
                  alert(`Migração: ${r.statusMigrated} status atualizados de ${r.total}`),
                );
              }
            }}
          >
            Migrar status
          </Button>
        </div>
      </div>

      {dashboard && (
        <CrmMetricCards
          summaryCards={dashboard.summaryCards}
          metrics={dashboard.metrics}
        />
      )}

      {dashboard && (
        <Card>
          <CardHeader>
            <CardTitle>Funil do CRM</CardTitle>
          </CardHeader>
          <CardContent>
            <CrmFunnelChart steps={dashboard.funnelWithRates} />
          </CardContent>
        </Card>
      )}
    </div>
  );
}
