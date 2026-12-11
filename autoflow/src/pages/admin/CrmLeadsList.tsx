import React, { useMemo, useState, useEffect } from "react";
import { useLocation, useSearch } from "wouter";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { usePaginatedQuery, useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { LayoutGrid, List, Plus } from "lucide-react";
import { adminPath } from "@/lib/urls";
import { CrmCreateLeadDialog } from "@/components/crm/CrmCreateLeadDialog";
import {
  CrmLeadFilters,
  defaultFilters,
  type CrmLeadFiltersState,
} from "@/components/crm/CrmLeadFilters";
import { CrmLeadTable } from "@/components/crm/CrmLeadTable";
import { CrmKanbanBoard } from "@/components/crm/CrmKanbanBoard";
import { RegisterConversationSheet } from "@/components/crm/RegisterConversationSheet";
import {
  Dialog,
  DialogContent,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import {
  NextActionForm,
  validateNextActionForm,
  type NextActionFormValues,
} from "@/components/crm/NextActionForm";
import type { CrmLeadStatus } from "@/lib/crm/constants";
import { toast } from "@/lib/notify";

function parseSearchParams(search: string): Partial<CrmLeadFiltersState> {
  const p = new URLSearchParams(search);
  const partial: Partial<CrmLeadFiltersState> = {};
  if (p.get("noAction") === "1") partial.withoutNextAction = true;
  if (p.get("pilot") === "1") partial.pilotAccepted = true;
  if (p.get("noResponse") === "1") partial.noResponse = true;
  return partial;
}

export default function CrmLeadsList() {
  const { adminPassword } = useAdminAuth();
  const search = useSearch();
  const [, setLocation] = useLocation();
  const view = new URLSearchParams(search).get("view") === "kanban" ? "kanban" : "list";

  const [filters, setFilters] = useState<CrmLeadFiltersState>({
    ...defaultFilters,
    ...parseSearchParams(search),
  });

  useEffect(() => {
    setFilters((f) => ({ ...f, ...parseSearchParams(search) }));
  }, [search]);

  const filterOptions = useQuery(
    api.crmExecution.listCrmFilterOptions,
    adminPassword ? { adminPassword } : "skip",
  );

  const tomorrowStart = useMemo(() => {
    const d = new Date();
    d.setDate(d.getDate() + 1);
    d.setHours(0, 0, 0, 0);
    return d.getTime();
  }, []);
  const tomorrowEnd = tomorrowStart + 24 * 60 * 60 * 1000 - 1;

  const queryArgs = useMemo(() => {
    if (!adminPassword) return "skip" as const;
    const isTomorrow = new URLSearchParams(search).get("tomorrow") === "1";
    return {
      adminPassword,
      search: filters.search || undefined,
      status: filters.status !== "all" ? filters.status : undefined,
      priority: filters.priority !== "all" ? filters.priority : undefined,
      nextAction: filters.nextAction !== "all" ? filters.nextAction : undefined,
      city: filters.city !== "all" ? filters.city : undefined,
      modality: filters.modality !== "all" ? filters.modality : undefined,
      validWhatsAppOnly: filters.validWhatsAppOnly || undefined,
      withoutNextAction: filters.withoutNextAction || undefined,
      pilotAccepted: filters.pilotAccepted || undefined,
      configPending: filters.configPending || undefined,
      noResponse: filters.noResponse || undefined,
      hasExistingSystem: filters.hasExistingSystem || undefined,
      minValidationLevel: filters.minValidationLevel
        ? parseInt(filters.minValidationLevel, 10)
        : undefined,
      dueAfter: isTomorrow ? tomorrowStart : undefined,
      dueBefore: isTomorrow ? tomorrowEnd : undefined,
    };
  }, [adminPassword, filters, search, tomorrowStart, tomorrowEnd]);

  const { results, status, loadMore } = usePaginatedQuery(
    api.crmExecution.listLeadsForCrm,
    queryArgs === "skip" ? "skip" : queryArgs,
    { initialNumItems: 30 },
  );

  const setQuickStatus = useMutation(api.crmExecution.setQuickStatus);
  const updateCrmLead = useMutation(api.crmExecution.updateCrmLead);

  const [convLeadId, setConvLeadId] = useState<Id<"crmLeads"> | null>(null);
  const [nextActionLeadId, setNextActionLeadId] = useState<Id<"crmLeads"> | null>(null);
  const [nextActionForm, setNextActionForm] = useState<NextActionFormValues>({});
  const [createOpen, setCreateOpen] = useState(false);

  const leads = results ?? [];

  const handleQuickStatus = async (id: Id<"crmLeads">, status: string) => {
    if (!adminPassword) return;
    await setQuickStatus({ adminPassword, id, status: status as CrmLeadStatus });
  };

  const saveNextAction = async () => {
    if (!adminPassword || !nextActionLeadId) return;
    const validationError = validateNextActionForm(nextActionForm);
    if (validationError) {
      toast.error(validationError);
      return;
    }
    const dateStr = nextActionForm.nextActionDate;
    const ts = dateStr ? new Date(dateStr).getTime() : undefined;
    await updateCrmLead({
      adminPassword,
      id: nextActionLeadId,
      nextAction: nextActionForm.nextAction as NextActionFormValues["nextAction"],
      nextActionDate: ts,
      nextActionNotes: nextActionForm.nextActionNotes,
    });
    setNextActionLeadId(null);
  };

  return (
    <div className="p-6 space-y-6 max-w-[1600px] mx-auto">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold">Leads</h1>
          <p className="text-sm text-muted-foreground">
            Prospecção de imobiliárias e corretores
          </p>
        </div>
        <div className="flex gap-2">
          <Button onClick={() => setCreateOpen(true)}>
            <Plus className="h-4 w-4 mr-1" />
            Novo lead
          </Button>
          <Button
            variant={view === "list" ? "default" : "outline"}
            size="sm"
            onClick={() => setLocation(adminPath("/crm/leads"))}
          >
            <List className="h-4 w-4 mr-1" />
            Lista
          </Button>
          <Button
            variant={view === "kanban" ? "default" : "outline"}
            size="sm"
            onClick={() => setLocation(adminPath("/crm/leads?view=kanban"))}
          >
            <LayoutGrid className="h-4 w-4 mr-1" />
            Kanban
          </Button>
          <Button variant="outline" size="sm" onClick={() => setLocation(adminPath("/crm"))}>
            Dashboard
          </Button>
        </div>
      </div>

      <CrmLeadFilters
        filters={filters}
        onChange={setFilters}
        cities={filterOptions?.cities ?? []}
        modalities={filterOptions?.modalities ?? []}
      />

      <Card>
        <CardHeader>
          <CardTitle className="text-base">
            {leads.length} leads {status === "CanLoadMore" ? "(carregando...)" : ""}
          </CardTitle>
        </CardHeader>
        <CardContent>
          {view === "kanban" ? (
            <CrmKanbanBoard
              leads={leads}
              onStatusClick={(id, s) => void handleQuickStatus(id as Id<"crmLeads">, s)}
            />
          ) : (
            <CrmLeadTable
              leads={leads}
              onQuickStatus={handleQuickStatus}
              onSetNextAction={setNextActionLeadId}
              onRegisterConversation={setConvLeadId}
            />
          )}
          {status === "CanLoadMore" && (
            <Button className="mt-4" variant="outline" onClick={() => loadMore(30)}>
              Carregar mais
            </Button>
          )}
        </CardContent>
      </Card>

      <RegisterConversationSheet
        leadId={convLeadId}
        open={!!convLeadId}
        onOpenChange={(o) => !o && setConvLeadId(null)}
      />

      <Dialog open={!!nextActionLeadId} onOpenChange={(o) => !o && setNextActionLeadId(null)}>
        <DialogContent fullscreenMobile>
          <DialogHeader>
            <DialogTitle>Próxima ação</DialogTitle>
          </DialogHeader>
          <NextActionForm values={nextActionForm} onChange={setNextActionForm} />
          <Button onClick={() => void saveNextAction()}>Salvar</Button>
        </DialogContent>
      </Dialog>

      <CrmCreateLeadDialog open={createOpen} onOpenChange={setCreateOpen} />
    </div>
  );
}




