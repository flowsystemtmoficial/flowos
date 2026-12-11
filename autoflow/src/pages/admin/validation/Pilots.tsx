import React, { useMemo, useState } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { 
  Dialog, 
  DialogContent, 
  DialogDescription,
  DialogHeader, 
  DialogTitle, 
  DialogTrigger 
} from "@/components/ui/dialog";
import { 
  Select, 
  SelectContent, 
  SelectItem, 
  SelectTrigger, 
  SelectValue 
} from "@/components/ui/select";
import {
  Command,
  CommandEmpty,
  CommandGroup,
  CommandInput,
  CommandItem,
  CommandList,
} from "@/components/ui/command";
import {
  Popover,
  PopoverContent,
  PopoverTrigger,
} from "@/components/ui/popover";
import { 
  Plane, 
  Calendar, 
  CheckCircle2, 
  AlertCircle, 
  Plus, 
  Target, 
  Users, 
  DollarSign, 
  Clock,
  ChevronRight,
  AlertTriangle,
  ArrowUpRight,
  Loader2,
  Search,
  Check,
  ChevronsUpDown
} from "lucide-react";
import { format, differenceInCalendarDays, startOfDay } from "date-fns";
import { ptBR } from "date-fns/locale";
import { toast } from "@/lib/notify";
import { cn, formatCurrency } from "@/lib/utils";
import { useLocation } from "wouter";
import { adminPath } from "@/lib/urls";
import type { Id } from "@convex/_generated/dataModel";

const PILOT_STATUS_OPTIONS = [
  { value: "piloto_aceito", label: "Piloto aceito" },
  { value: "configuracao_pendente", label: "Configuração pendente" },
  { value: "ct_configurado", label: "CT configurado" },
  { value: "placa_qrcode_instalada", label: "Placa QR Code instalada" },
  { value: "piloto_ativo_alunos_reais", label: "Piloto ativo com alunos reais" },
  { value: "pix_real_confirmado", label: "Pix real confirmado" },
  { value: "valor_validado", label: "Valor validado" },
  { value: "cliente_pagante", label: "Cliente pagante" },
  { value: "piloto_encerrado", label: "Piloto encerrado" },
  // Legado (compatibilidade com registros antigos)
  { value: "convidado", label: "Convidado (legado)" },
  { value: "acesso criado", label: "Acesso criado (legado)" },
  { value: "onboarding iniciado", label: "Onboarding iniciado (legado)" },
  { value: "planos configurados", label: "Planos configurados (legado)" },
  { value: "link enviado", label: "Link enviado (legado)" },
  { value: "alunos cadastrados", label: "Alunos cadastrados (legado)" },
  { value: "Pix realizado", label: "Pix realizado (legado)" },
  { value: "piloto ativo", label: "Piloto ativo (legado)" },
  { value: "convertido", label: "Convertido (legado)" },
  { value: "perdido", label: "Perdido (legado)" },
];

export default function ValidationPilots() {
  const { adminPassword } = useAdminAuth();
  const [, setLocation] = useLocation();
  const pilots = useQuery(api.validation.listPilots, { adminPassword: adminPassword || "" });
  const leads = useQuery(api.validation.listValidationLeads, { adminPassword: adminPassword || "" });
  const createPilot = useMutation(api.validation.createPilot);
  const updatePilot = useMutation(api.validation.updatePilot);

  const pilotCtIds = useMemo(() => {
    if (!pilots) return [];
    const ids = pilots
      .map((p: (typeof pilots)[number] & { ctId?: Id<"cts"> }) => p.ctId)
      .filter((id): id is Id<"cts"> => Boolean(id));
    return Array.from(new Set(ids));
  }, [pilots]);

  const issueStatsByCt = useQuery(
    api.pilotIssues.getStatsByCts,
    adminPassword && pilotCtIds.length
      ? { adminPassword: adminPassword || "", ctIds: pilotCtIds }
      : "skip",
  );

  const [isNewPilotOpen, setIsNewPilotOpen] = useState(false);
  const [openLeadSelect, setOpenLeadSelect] = useState(false);
  const [newPilot, setNewPilot] = useState({
    leadId: "" as any,
    objective: "",
    minGoal: "",
  });

  const handleRegisterPilot = async (pilot: {
    leadId: Id<"crmLeads">;
    objective?: string;
    minGoal?: string;
  }) => {
    if (!adminPassword) return;
    try {
      await createPilot({
        adminPassword,
        leadId: pilot.leadId,
        objective: pilot.objective?.trim() || "Ativação do CT no piloto",
        minGoal: pilot.minGoal?.trim() || "Validar uso real",
      });
      toast.success("Piloto registrado!");
    } catch {
      toast.error("Erro ao registrar piloto.");
    }
  };

  const handleUpdateStatus = async (
    pilot: { _id: Id<"validationPilots">; leadId: Id<"crmLeads">; isLeadOnly?: boolean },
    status: string,
  ) => {
    if (pilot.isLeadOnly) {
      await handleRegisterPilot({
        leadId: pilot.leadId,
      });
      return;
    }
    try {
      await updatePilot({
        adminPassword: adminPassword || "",
        id: pilot._id,
        status,
      });
      toast.success("Status atualizado!");
    } catch {
      toast.error("Erro ao atualizar status.");
    }
  };

  const sortedPilots = useMemo(() => {
    if (!pilots) return [];
    const score = (p: (typeof pilots)[number]) => {
      let s = 0;
      if (p.hasOpenBlocker) s += 100;
      if (p.isLeadOnly) s += 50;
      if (p.status !== "convertido" && p.status !== "perdido") {
        const ref = p.lastActivityAt ?? p.lastInteractionAt;
        const days = differenceInCalendarDays(
          startOfDay(new Date()),
          startOfDay(new Date(ref)),
        );
        if (days >= 2) s += 30 + days;
      }
      return s;
    };
    return [...pilots].sort((a, b) => score(b) - score(a));
  }, [pilots]);

  if (!pilots || !leads) {
    return (
      <div className="flex items-center justify-center h-[400px]">
        <Loader2 className="w-8 h-8 animate-spin text-primary" />
      </div>
    );
  }

  const handleCreatePilot = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!newPilot.leadId) {
      toast.error("Selecione um lead.");
      return;
    }
    try {
      await createPilot({
        adminPassword: adminPassword || "",
        ...newPilot
      });
      toast.success("Piloto iniciado!");
      setIsNewPilotOpen(false);
      setNewPilot({ leadId: "" as any, objective: "", minGoal: "" });
    } catch (error) {
      toast.error("Erro ao iniciar piloto.");
    }
  };

  const handleToggleCheck = async (
    pilot: { _id: Id<"validationPilots">; leadId: Id<"crmLeads">; isLeadOnly?: boolean },
    field: string,
    currentValue: boolean,
  ) => {
    if (pilot.isLeadOnly) {
      toast.info("Registre o piloto formalmente para editar o checklist.");
      return;
    }
    try {
      await updatePilot({
        adminPassword: adminPassword || "",
        id: pilot._id,
        [field]: !currentValue,
      });
    } catch {
      toast.error("Erro ao atualizar checklist.");
    }
  };

  const getStuckAlert = (
    pilot: NonNullable<typeof pilots>[number],
  ) => {
    if (pilot.hasOpenBlocker) {
      const n = pilot.openBlockerCount ?? 1;
      return {
        message:
          n === 1
            ? "Trava de onboarding aberta"
            : `${n} travas de onboarding abertas`,
        color: "text-red-400",
      };
    }

    const referenceAt = pilot.lastActivityAt ?? pilot.lastInteractionAt;
    const daysSinceActivity = differenceInCalendarDays(
      startOfDay(new Date()),
      startOfDay(new Date(referenceAt)),
    );

    if (daysSinceActivity >= 2 && pilot.status !== 'convertido' && pilot.status !== 'perdido') {
      return { message: `Sem avanço há ${daysSinceActivity} dias`, color: "text-red-400" };
    }
    
    if (pilot.createdAccess && !pilot.sentLinkToStudents) {
      return { message: "Criou acesso mas não enviou link", color: "text-primary" };
    }
    
    if (pilot.sentLinkToStudents && !pilot.studentsRegistered) {
      return { message: "Link enviado mas nenhum aluno cadastrou", color: "text-primary" };
    }
    
    if (pilot.studentsRegistered && !pilot.firstPixHappened) {
      return { message: "Alunos cadastrados mas nenhum Pix", color: "text-primary" };
    }

    return null;
  };

  return (
    <div className="space-y-8 p-14">
      <div className="flex justify-between items-end">
        <div className="flex flex-col gap-2">
          <h1 className="text-3xl font-bold text-white tracking-tight flex items-center gap-3">
            <Plane className="w-8 h-8 text-primary" />
            CTs Pilotos
          </h1>
          <p className="text-[#B8BDC7]">
            Todos os CTs em piloto — fichas formais, funil CRM e travas de onboarding.
          </p>
        </div>
        <Dialog open={isNewPilotOpen} onOpenChange={setIsNewPilotOpen}>
          <DialogTrigger asChild>
            <Button className="bg-primary hover:brightness-110 text-white font-bold gap-2 shadow-lg shadow-primary/20">
              <Plus className="w-4 h-4" />
              Novo Piloto
            </Button>
          </DialogTrigger>
          <DialogContent fullscreenMobile className="bg-card border-card-border text-white max-w-md rounded-2xl shadow-card">
            <DialogHeader>
              <DialogTitle className="text-xl font-bold">Iniciar Novo Piloto</DialogTitle>
              <DialogDescription className="sr-only">
                Preencha os dados abaixo para iniciar o acompanhamento de um novo piloto.
              </DialogDescription>
            </DialogHeader>
            <form onSubmit={handleCreatePilot} className="space-y-4 py-4">
              <div className="space-y-2">
                <Label className="text-xs font-bold uppercase text-[#6A7180]">CT / Lead</Label>
                <Popover open={openLeadSelect} onOpenChange={setOpenLeadSelect}>
                  <PopoverTrigger asChild>
                    <Button
                      variant="outline"
                      role="combobox"
                      aria-expanded={openLeadSelect}
                      className="w-full justify-between bg-background border-card-border h-11 text-left font-normal"
                    >
                      <span className="truncate">
                        {newPilot.leadId
                          ? leads.find((lead) => lead._id === newPilot.leadId)?.name
                          : "Selecione o lead..."}
                      </span>
                      <ChevronsUpDown className="ml-2 h-4 w-4 shrink-0 opacity-50" />
                    </Button>
                  </PopoverTrigger>
                  <PopoverContent className="w-[var(--radix-popover-trigger-width)] p-0 bg-card border-card-border" align="start">
                    <Command className="bg-card">
                      <CommandInput placeholder="Pesquisar lead..." className="h-11" />
                      <CommandList className="max-h-[300px] overflow-y-auto custom-scrollbar">
                        <CommandEmpty>Nenhum lead encontrado.</CommandEmpty>
                        <CommandGroup>
                          {leads
                            .filter(l => l.status !== 'Piloto')
                            .map((lead) => (
                            <CommandItem
                              key={lead._id}
                              value={lead.name}
                              onSelect={() => {
                                setNewPilot({ ...newPilot, leadId: lead._id });
                                setOpenLeadSelect(false);
                              }}
                              className="text-white hover:bg-white/5 cursor-pointer"
                            >
                              <Check
                                className={cn(
                                  "mr-2 h-4 w-4",
                                  newPilot.leadId === lead._id ? "opacity-100" : "opacity-0"
                                )}
                              />
                              {lead.name}
                            </CommandItem>
                          ))}
                        </CommandGroup>
                      </CommandList>
                    </Command>
                  </PopoverContent>
                </Popover>
              </div>
              <div className="space-y-2">
                <Label className="text-xs font-bold uppercase text-[#6A7180]">Objetivo do Piloto</Label>
                <Input 
                  className="bg-background border-card-border h-11 focus:ring-primary/20" 
                  placeholder="Ex: Validar cobrança automática"
                  value={newPilot.objective}
                  onChange={(e) => setNewPilot({...newPilot, objective: e.target.value})}
                />
              </div>
              <div className="space-y-2">
                <Label className="text-xs font-bold uppercase text-[#6A7180]">Meta Mínima</Label>
                <Input 
                  className="bg-background border-card-border h-11 focus:ring-primary/20" 
                  placeholder="Ex: 5 alunos cadastrados"
                  value={newPilot.minGoal}
                  onChange={(e) => setNewPilot({...newPilot, minGoal: e.target.value})}
                />
              </div>
              <Button type="submit" className="w-full bg-primary hover:brightness-110 text-white font-bold py-6 shadow-lg shadow-primary/20">
                Iniciar Piloto
              </Button>
            </form>
          </DialogContent>
        </Dialog>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        {sortedPilots.map((pilot) => {
          const stuckAlert = getStuckAlert(pilot);
          return (
            <Card key={pilot.isLeadOnly ? `lead-${pilot.leadId}` : pilot._id} className={cn(
              "bg-card border-card-border rounded-2xl shadow-card relative overflow-hidden transition-all hover:bg-white/5",
              (stuckAlert || pilot.isLeadOnly) && "border-l-4 border-l-red-500"
            )}>
              <CardHeader className="pb-2">
                <div className="flex justify-between items-start gap-2">
                  <div className="min-w-0">
                    <CardTitle className="text-lg font-bold text-white">{pilot.leadName}</CardTitle>
                    <div className="flex flex-wrap gap-1 mt-1">
                      {pilot.isLeadOnly && (
                        <Badge variant="outline" className="text-[9px] border-amber-500/40 text-amber-400">
                          Sem ficha — funil/trava
                        </Badge>
                      )}
                      {pilot.hasOpenBlocker && (
                        <Badge variant="outline" className="text-[9px] border-red-500/40 text-red-400">
                          Travado
                        </Badge>
                      )}
                      {(() => {
                        const ctId = (pilot as typeof pilot & { ctId?: Id<"cts"> }).ctId;
                        if (!ctId || !issueStatsByCt) return null;
                        const s = issueStatsByCt[ctId];
                        if (!s) return null;
                        const critical = (s.openP0 ?? 0) + (s.openP1 ?? 0);
                        if (critical <= 0) return null;
                        return (
                          <Badge
                            variant="outline"
                            className="text-[9px] border-primary/40 text-primary"
                          >
                            {critical === 1 ? "1 bug P0/P1" : `${critical} bugs P0/P1`}
                          </Badge>
                        );
                      })()}
                    </div>
                    <div className="text-[10px] text-[#6A7180] flex items-center gap-1 mt-1">
                      <Calendar className="w-3 h-3" />
                      Início: {format(pilot.startDate, "dd/MM/yy")}
                    </div>
                  </div>
                  <Select 
                    value={pilot.status} 
                    onValueChange={(val) => handleUpdateStatus(pilot, val)}
                  >
                    <SelectTrigger className="h-7 text-[10px] bg-white/5 border-card-border w-fit min-w-[120px]">
                      <SelectValue />
                    </SelectTrigger>
                    <SelectContent className="bg-card border-card-border text-white">
                      {PILOT_STATUS_OPTIONS.map(o => (
                        <SelectItem key={o.value} value={o.value} className="text-[10px]">
                          {o.label}
                        </SelectItem>
                      ))}
                    </SelectContent>
                  </Select>
                </div>
              </CardHeader>
              <CardContent className="space-y-4">
                {stuckAlert && (
                  <div className={cn("p-2 rounded-xl bg-red-500/10 border border-red-500/20 flex items-center gap-2 text-xs font-bold animate-pulse", stuckAlert.color)}>
                    <AlertTriangle className="w-4 h-4" />
                    {stuckAlert.message}
                  </div>
                )}

                <div className="grid grid-cols-3 gap-2">
                  <div className="bg-white/5 p-2 rounded-xl border border-card-border">
                    <div className="text-[8px] text-[#6A7180] uppercase font-bold mb-1 flex items-center gap-1">
                      <Users className="w-2.5 h-2.5" /> Alunos
                    </div>
                    <div className="text-sm font-bold text-white">{pilot.registeredStudentsCount}</div>
                  </div>
                  <div className="bg-white/5 p-2 rounded-xl border border-card-border">
                    <div className="text-[8px] text-[#6A7180] uppercase font-bold mb-1 flex items-center gap-1">
                      <Target className="w-2.5 h-2.5" /> Pix
                    </div>
                    <div className="text-sm font-bold text-white">{pilot.pixPaymentsCount}</div>
                  </div>
                  <div className="bg-white/5 p-2 rounded-xl border border-card-border">
                    <div className="text-[8px] text-[#6A7180] uppercase font-bold mb-1 flex items-center gap-1">
                      <DollarSign className="w-2.5 h-2.5" /> Total
                    </div>
                    <div className="text-sm font-bold text-white">{formatCurrency(pilot.totalProcessedValue)}</div>
                  </div>
                </div>

                <div className="space-y-1">
                  <div className="text-[9px] font-bold text-[#6A7180] uppercase mb-2">Checklist de Sucesso</div>
                  <div className="grid grid-cols-2 gap-x-4 gap-y-1.5">
                    <CheckItem label="Convite" checked={pilot.receivedInvite} onToggle={() => handleToggleCheck(pilot, "receivedInvite", pilot.receivedInvite)} />
                    <CheckItem label="Acesso" checked={pilot.createdAccess} onToggle={() => handleToggleCheck(pilot, "createdAccess", pilot.createdAccess)} />
                    <CheckItem label="Painel" checked={pilot.enteredPanel} onToggle={() => handleToggleCheck(pilot, "enteredPanel", pilot.enteredPanel)} />
                    <CheckItem label="Planos" checked={pilot.configuredPlans} onToggle={() => handleToggleCheck(pilot, "configuredPlans", pilot.configuredPlans)} />
                    <CheckItem label="Link" checked={pilot.sentLinkToStudents} onToggle={() => handleToggleCheck(pilot, "sentLinkToStudents", pilot.sentLinkToStudents)} />
                    <CheckItem label="Alunos" checked={pilot.studentsRegistered} onToggle={() => handleToggleCheck(pilot, "studentsRegistered", pilot.studentsRegistered)} />
                    <CheckItem label="Pix" checked={pilot.firstPixHappened} onToggle={() => handleToggleCheck(pilot, "firstPixHappened", pilot.firstPixHappened)} />
                    <CheckItem label="Pagou" checked={pilot.acceptedToPay} onToggle={() => handleToggleCheck(pilot, "acceptedToPay", pilot.acceptedToPay)} />
                  </div>
                </div>

                <div className="pt-3 border-t border-card-border flex justify-between items-center gap-2">
                  <div className="text-[10px] text-[#6A7180] italic truncate max-w-[120px]">
                    Meta: {pilot.minGoal}
                  </div>
                  <div className="flex gap-1 shrink-0">
                    {pilot.isLeadOnly && (
                      <Button
                        variant="outline"
                        size="sm"
                        className="h-7 text-[10px] border-primary/30 text-primary"
                        onClick={() =>
                          void handleRegisterPilot({
                            leadId: pilot.leadId,
                            objective: pilot.objective,
                            minGoal: pilot.minGoal,
                          })
                        }
                      >
                        Registrar piloto
                      </Button>
                    )}
                    <Button 
                      variant="ghost" 
                      size="sm" 
                      className="h-7 text-xs text-primary hover:text-primary hover:bg-primary/5"
                      onClick={() => setLocation(adminPath(`/crm/leads/${pilot.leadId}`))}
                    >
                      Detalhes <ChevronRight className="w-3 h-3 ml-1" />
                    </Button>
                  </div>
                </div>
              </CardContent>
            </Card>
          );
        })}
        {sortedPilots.length === 0 && (
          <div className="col-span-full text-center py-20 bg-card rounded-3xl border-2 border-dashed border-card-border shadow-card">
            <Plane className="w-12 h-12 text-[#6A7180] mx-auto mb-4" />
            <h3 className="text-[#B8BDC7] font-bold">Nenhum piloto no funil.</h3>
            <p className="text-[#6A7180] text-sm">
              Inicie um piloto ou registre uma trava de onboarding para um lead.
            </p>
          </div>
        )}
      </div>
    </div>
  );
}

function CheckItem({ label, checked, onToggle }: { label: string, checked: boolean, onToggle: () => void }) {
  return (
    <div 
      className={cn(
        "flex items-center gap-2 cursor-pointer group select-none",
        checked ? "text-green-500" : "text-[#6A7180]"
      )}
      onClick={onToggle}
    >
      <div className={cn(
        "w-3 h-3 rounded-sm border flex items-center justify-center transition-colors",
        checked ? "bg-green-500 border-green-500" : "border-card-border group-hover:border-[#B8BDC7]"
      )}>
        {checked && <CheckCircle2 className="w-2.5 h-2.5 text-white" />}
      </div>
      <span className="text-[10px] font-medium">{label}</span>
    </div>
  );
}
