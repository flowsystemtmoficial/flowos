import React, { useEffect, useMemo, useState } from "react";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Tabs, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { CrmAlertList } from "@/components/crm/CrmAlertList";
import { CrmTodayTable } from "@/components/crm/CrmTodayTable";
import { CrmBulkActionBar } from "@/components/crm/CrmBulkActionBar";
import { RegisterConversationSheet } from "@/components/crm/RegisterConversationSheet";
import { StatusSelect } from "@/components/crm/StatusSelect";
import {
  CrmActionFilters,
  defaultActionFilters,
  type CrmActionFiltersState,
} from "@/components/crm/CrmActionFilters";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import {
  NextActionForm,
  validateNextActionForm,
  type NextActionFormValues,
} from "@/components/crm/NextActionForm";
import { ListTodo, Loader2 } from "lucide-react";
import { toast } from "@/lib/notify";
import type { Id } from "@convex/_generated/dataModel";
import type { CrmLeadStatus } from "@/lib/crm/constants";

type ActionWindow = "today" | "overdue" | "upcoming" | "all";

export default function CrmActions() {
  const { adminPassword } = useAdminAuth();
  const [window, setWindow] = useState<ActionWindow>("today");
  const [filters, setFilters] = useState<CrmActionFiltersState>(defaultActionFilters);

  const filterOptions = useQuery(
    api.crmExecution.listCrmFilterOptions,
    adminPassword ? { adminPassword } : "skip",
  );

  const queryArgs = useMemo(() => {
    if (!adminPassword) return "skip" as const;
    return {
      adminPassword,
      now: Date.now(),
      window,
      priority: filters.priority !== "all" ? filters.priority : undefined,
      nextAction: filters.nextAction !== "all" ? filters.nextAction : undefined,
      internalResponsible:
        filters.internalResponsible !== "all"
          ? filters.internalResponsible
          : undefined,
      limit: 100,
    };
  }, [adminPassword, window, filters]);

  const actionData = useQuery(api.crmExecution.getCrmActionLeads, queryArgs);
  const alerts = useQuery(
    api.crmExecution.getCrmAlerts,
    adminPassword ? { adminPassword, now: Date.now() } : "skip",
  );

  const setQuickStatus = useMutation(api.crmExecution.setQuickStatus);
  const updateCrmLead = useMutation(api.crmExecution.updateCrmLead);

  const [selectedLeadIds, setSelectedLeadIds] = useState<Set<Id<"crmLeads">>>(
    () => new Set(),
  );
  const [convLeadId, setConvLeadId] = useState<Id<"crmLeads"> | null>(null);
  const [nextActionLeadId, setNextActionLeadId] =
    useState<Id<"crmLeads"> | null>(null);
  const [bulkNextActionOpen, setBulkNextActionOpen] = useState(false);
  const [bulkStatusOpen, setBulkStatusOpen] = useState(false);
  const [bulkStatus, setBulkStatus] = useState<CrmLeadStatus>("contatado");
  const [nextActionForm, setNextActionForm] = useState<NextActionFormValues>({});
  const [isBulkSaving, setIsBulkSaving] = useState(false);

  const selectedCount = selectedLeadIds.size;
  const bulkLeadIds = useMemo(
    () => Array.from(selectedLeadIds),
    [selectedLeadIds],
  );

  useEffect(() => {
    setSelectedLeadIds(new Set());
  }, [window, filters]);

  useEffect(() => {
    if (!actionData?.leads) return;
    const visible = new Set(actionData.leads.map((l) => l._id));
    setSelectedLeadIds((prev) => {
      const next = new Set([...prev].filter((id) => visible.has(id)));
      return next.size === prev.size ? prev : next;
    });
  }, [actionData?.leads]);

  const openSingleNextAction = (leadId: Id<"crmLeads">) => {
    setBulkNextActionOpen(false);
    setNextActionLeadId(leadId);
    const lead = actionData?.leads.find((l) => l._id === leadId);
    setNextActionForm({
      nextAction: lead?.nextAction,
      nextActionDate: lead?.nextActionDate
        ? new Date(lead.nextActionDate).toISOString().slice(0, 10)
        : "",
      nextActionNotes: lead?.nextActionNotes,
    });
  };

  const openBulkNextAction = () => {
    setNextActionLeadId(null);
    setNextActionForm({});
    setBulkNextActionOpen(true);
  };

  const closeNextActionDialog = () => {
    setNextActionLeadId(null);
    setBulkNextActionOpen(false);
    setNextActionForm({});
  };

  const handleQuickStatus = async (id: Id<"crmLeads">, status: string) => {
    if (!adminPassword) return;
    await setQuickStatus({ adminPassword, id, status: status as CrmLeadStatus });
  };

  const saveNextAction = async () => {
    if (!adminPassword) return;
    const validationError = validateNextActionForm(nextActionForm);
    if (validationError) {
      toast.error(validationError);
      return;
    }

    const ts = nextActionForm.nextActionDate
      ? new Date(nextActionForm.nextActionDate).getTime()
      : undefined;

    const payload = {
      nextAction: nextActionForm.nextAction as Parameters<
        typeof updateCrmLead
      >[0]["nextAction"],
      nextActionDate: ts,
      nextActionNotes: nextActionForm.nextActionNotes,
    };

    if (bulkNextActionOpen && bulkLeadIds.length > 0) {
      setIsBulkSaving(true);
      try {
        await Promise.all(
          bulkLeadIds.map((id) =>
            updateCrmLead({ adminPassword, id, ...payload }),
          ),
        );
        toast.success(
          `Próxima ação definida para ${bulkLeadIds.length} lead(s).`,
        );
        setSelectedLeadIds(new Set());
        closeNextActionDialog();
      } catch {
        toast.error("Erro ao atualizar alguns leads.");
      } finally {
        setIsBulkSaving(false);
      }
      return;
    }

    if (!nextActionLeadId) return;
    try {
      await updateCrmLead({
        adminPassword,
        id: nextActionLeadId,
        ...payload,
      });
      toast.success("Próxima ação salva.");
      closeNextActionDialog();
    } catch {
      toast.error("Erro ao salvar próxima ação.");
    }
  };

  const saveBulkStatus = async () => {
    if (!adminPassword || bulkLeadIds.length === 0) return;
    setIsBulkSaving(true);
    try {
      await Promise.all(
        bulkLeadIds.map((id) =>
          setQuickStatus({
            adminPassword,
            id,
            status: bulkStatus,
          }),
        ),
      );
      toast.success(`Status atualizado em ${bulkLeadIds.length} lead(s).`);
      setSelectedLeadIds(new Set());
      setBulkStatusOpen(false);
    } catch {
      toast.error("Erro ao atualizar status.");
    } finally {
      setIsBulkSaving(false);
    }
  };

  const counts = actionData?.counts;
  const emptyMessages: Record<ActionWindow, string> = {
    today: "Nenhuma ação agendada para hoje.",
    overdue: "Nenhuma ação atrasada.",
    upcoming: "Nenhuma ação nos próximos 7 dias.",
    all: "Nenhum lead com próxima ação definida.",
  };

  const nextActionDialogOpen = !!nextActionLeadId || bulkNextActionOpen;
  const nextActionDialogTitle = bulkNextActionOpen
    ? `Próxima ação — ${bulkLeadIds.length} leads`
    : "Próxima ação";

  return (
    <div className="p-6 space-y-6 max-w-7xl mx-auto">
      <div>
        <h1 className="text-3xl font-bold tracking-tight flex items-center gap-2">
          <ListTodo className="h-8 w-8 text-primary" />
          Tela de Ações
        </h1>
        <p className="text-muted-foreground">
          Execução diária — selecione vários leads para aplicar a mesma ação
        </p>
      </div>

      {alerts && <CrmAlertList counts={alerts.counts} />}

      <CrmActionFilters
        filters={filters}
        onChange={setFilters}
        responsibles={filterOptions?.responsibles ?? []}
      />

      <Tabs
        value={window}
        onValueChange={(v) => setWindow(v as ActionWindow)}
        className="space-y-4"
      >
        <TabsList>
          <TabsTrigger value="today">
            Hoje{counts ? ` (${counts.today})` : ""}
          </TabsTrigger>
          <TabsTrigger value="overdue">
            Atrasadas{counts ? ` (${counts.overdue})` : ""}
          </TabsTrigger>
          <TabsTrigger value="upcoming">
            Próximas{counts ? ` (${counts.upcoming})` : ""}
          </TabsTrigger>
          <TabsTrigger value="all">
            Todas{counts ? ` (${counts.all})` : ""}
          </TabsTrigger>
        </TabsList>
      </Tabs>

      <Card>
        <CardHeader>
          <CardTitle className="text-lg">
            {window === "today" && "Ações de hoje"}
            {window === "overdue" && "Ações atrasadas"}
            {window === "upcoming" && "Próximas ações (7 dias)"}
            {window === "all" && "Todas as ações pendentes"}
          </CardTitle>
        </CardHeader>
        <CardContent>
          <CrmBulkActionBar
            count={selectedCount}
            onClear={() => setSelectedLeadIds(new Set())}
            onSetNextAction={openBulkNextAction}
            onSetStatus={() => setBulkStatusOpen(true)}
          />
          {actionData === undefined ? (
            <p className="text-sm text-muted-foreground py-4 text-center">
              Carregando...
            </p>
          ) : (
            <CrmTodayTable
              leads={actionData.leads}
              showOverdueBadge={window === "overdue" || window === "all"}
              emptyMessage={emptyMessages[window]}
              selectable
              selectedIds={selectedLeadIds}
              onSelectedIdsChange={setSelectedLeadIds}
              onQuickStatus={handleQuickStatus}
              onSetNextAction={openSingleNextAction}
              onRegisterConversation={setConvLeadId}
            />
          )}
        </CardContent>
      </Card>

      <RegisterConversationSheet
        leadId={convLeadId}
        open={!!convLeadId}
        onOpenChange={(o) => !o && setConvLeadId(null)}
      />

      <Dialog
        open={nextActionDialogOpen}
        onOpenChange={(o) => !o && closeNextActionDialog()}
      >
        <DialogContent fullscreenMobile>
          <DialogHeader>
            <DialogTitle>{nextActionDialogTitle}</DialogTitle>
            {bulkNextActionOpen && (
              <DialogDescription>
                A mesma próxima ação será aplicada a todos os leads selecionados.
              </DialogDescription>
            )}
          </DialogHeader>
          <NextActionForm values={nextActionForm} onChange={setNextActionForm} />
          <Button
            onClick={() => void saveNextAction()}
            disabled={isBulkSaving}
          >
            {isBulkSaving ? (
              <>
                <Loader2 className="h-4 w-4 mr-2 animate-spin" />
                Salvando…
              </>
            ) : bulkNextActionOpen ? (
              `Aplicar a ${bulkLeadIds.length} leads`
            ) : (
              "Salvar"
            )}
          </Button>
        </DialogContent>
      </Dialog>

      <Dialog open={bulkStatusOpen} onOpenChange={setBulkStatusOpen}>
        <DialogContent fullscreenMobile>
          <DialogHeader>
            <DialogTitle>Alterar status — {bulkLeadIds.length} leads</DialogTitle>
            <DialogDescription>
              O status escolhido será aplicado a todos os leads selecionados.
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-2">
            <StatusSelect
              value={bulkStatus}
              onValueChange={(v) => setBulkStatus(v as CrmLeadStatus)}
              className="w-full"
            />
          </div>
          <Button onClick={() => void saveBulkStatus()} disabled={isBulkSaving}>
            {isBulkSaving ? (
              <>
                <Loader2 className="h-4 w-4 mr-2 animate-spin" />
                Salvando…
              </>
            ) : (
              `Aplicar a ${bulkLeadIds.length} leads`
            )}
          </Button>
        </DialogContent>
      </Dialog>
    </div>
  );
}
