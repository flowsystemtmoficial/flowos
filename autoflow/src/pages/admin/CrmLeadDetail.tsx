import React, { useState, useEffect, useRef } from "react";
import { useRoute, useLocation } from "wouter";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { motion, AnimatePresence } from "framer-motion";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Badge } from "@/components/ui/badge";
import { Switch } from "@/components/ui/switch";
import {
  ArrowLeft,
  ChevronDown,
  ChevronUp,
  UserCheck,
  CalendarDays,
  ShoppingBag,
  RefreshCcw,
  Mail,
  Phone,
  Instagram,
  MapPin,
  TrendingUp,
  Target,
  Zap,
  CheckCircle2,
  AlertCircle,
  MessageSquare,
  ClipboardList,
  Activity,
  Plus,
  Rocket,
  Settings2,
  Link2,
  ExternalLink,
} from "lucide-react";
import { useToast } from "@/hooks/use-toast";
import { cn } from "@/lib/utils";
import { StatusBadge } from "@/components/crm/StatusBadge";
import { PriorityBadge } from "@/components/crm/PriorityBadge";
import { StatusSelect } from "@/components/crm/StatusSelect";
import {
  NextActionForm,
  validateNextActionForm,
  type NextActionFormValues,
} from "@/components/crm/NextActionForm";
import { LeadQuickActions } from "@/components/crm/LeadQuickActions";
import { RegisterConversationSheet } from "@/components/crm/RegisterConversationSheet";
import {
  VALIDATION_LEVEL_LABELS,
  formatNextActionLabel,
} from "@/lib/crm/constants";
import { normalizeLeadStatus } from "@/lib/crm/statusUtils";
import type { CrmLeadStatus } from "@/lib/crm/constants";
import { buildFirstAccessInviteUrl } from "@/lib/urls";
import { adminPath } from "@/lib/urls";

export default function CrmLeadDetail() {
  const [, params] = useRoute("/admin/crm/leads/:id");
  const [, setLocation] = useLocation();
  const { adminPassword } = useAdminAuth();
  const { toast } = useToast();
  const leadId = params?.id as Id<"crmLeads">;

  const lead = useQuery(
    api.crmExecution.getCrmLeadFull,
    adminPassword && leadId ? { adminPassword, id: leadId } : "skip",
  );

  const updateCrmLead = useMutation(api.crmExecution.updateCrmLead);
  const setQuickStatus = useMutation(api.crmExecution.setQuickStatus);
  const sendAccessEmail = useMutation(api.crm.sendLeadAccessEmail);
  const generateAccessLink = useMutation(api.crm.generateLeadAccessLink);
  const addNote = useMutation(api.crm.addNote);
  const linkLeadToCt = useMutation(api.crmExecution.linkCrmLeadToCtBySubdomain);
  const syncLeadCtLink = useMutation(api.crmExecution.syncCrmLeadCtLink);
  const resetLeadCtAndUser = useMutation(api.crm.resetLeadCtAndUser);

  const [showCtOps, setShowCtOps] = useState(true);
  const [linkSubdomain, setLinkSubdomain] = useState("");
  const [isLinkingCt, setIsLinkingCt] = useState(false);
  const [isAutoSyncing, setIsAutoSyncing] = useState(false);
  const [isResetting, setIsResetting] = useState(false);
  const autoSyncAttemptedRef = useRef(false);
  const [convOpen, setConvOpen] = useState(false);
  const [newNote, setNewNote] = useState("");
  const [nextActionForm, setNextActionForm] = useState<NextActionFormValues>({});

  useEffect(() => {
    if (!lead || lead.ct || !adminPassword || autoSyncAttemptedRef.current) {
      return;
    }
    autoSyncAttemptedRef.current = true;
    setIsAutoSyncing(true);
    void syncLeadCtLink({ adminPassword, leadId })
      .then((result) => {
        if (result.linked) {
          toast({
            title: "CT vinculado automaticamente",
            description: result.subdomain
              ? `${result.ctName} (${result.subdomain})`
              : result.ctName,
          });
        }
      })
      .finally(() => setIsAutoSyncing(false));
  }, [lead, lead?.ct, adminPassword, leadId, syncLeadCtLink]);

  useEffect(() => {
    if (lead) {
      setNextActionForm({
        nextAction: lead.nextAction,
        nextActionDate: lead.nextActionDate
          ? format(lead.nextActionDate, "yyyy-MM-dd")
          : "",
        nextActionNotes: lead.nextActionNotes,
      });
    }
  }, [lead?._id, lead?.nextAction, lead?.nextActionDate, lead?.nextActionNotes]);

  if (lead === undefined) {
    return (
      <div className="flex items-center justify-center min-h-[400px]">
        <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-primary"></div>
      </div>
    );
  }
  if (!lead) {
    return (
      <div className="flex flex-col items-center justify-center min-h-[400px] space-y-4">
        <AlertCircle className="h-12 w-12 text-red-500" />
        <h2 className="text-xl font-semibold text-white">Lead não encontrado</h2>
        <Button onClick={() => setLocation(adminPath("/crm/leads"))} variant="outline">
          Voltar para lista
        </Button>
      </div>
    );
  }

  const displayStatus = normalizeLeadStatus(lead.displayStatus ?? lead.status);

  const saveLead = async (patch: Partial<Parameters<typeof updateCrmLead>[0]>) => {
    if (!adminPassword) return;
    try {
      await updateCrmLead({ adminPassword, id: leadId, ...patch });
      toast({ title: "Informações atualizadas" });
    } catch (error: any) {
      toast({ variant: "destructive", title: "Erro ao salvar", description: error.message });
    }
  };

  const saveNextAction = async () => {
    const validationError = validateNextActionForm(nextActionForm);
    if (validationError) {
      toast({ variant: "destructive", title: validationError });
      return;
    }
    const ts = nextActionForm.nextActionDate
      ? new Date(nextActionForm.nextActionDate).getTime()
      : undefined;
    await saveLead({
      nextAction: nextActionForm.nextAction as any,
      nextActionDate: ts,
      nextActionNotes: nextActionForm.nextActionNotes,
    });
  };

  const handleDetectCt = async () => {
    if (!adminPassword) return;
    setIsAutoSyncing(true);
    try {
      const result = await syncLeadCtLink({ adminPassword, leadId });
      if (result.linked) {
        toast({
          title: "CT vinculado",
          description: result.subdomain
            ? `${result.ctName} — subdomínio ${result.subdomain}`
            : result.ctName,
        });
      } else {
        toast({
          variant: "destructive",
          title: "CT não detectado",
          description:
            "Preencha e-mail e nome do dono iguais ao /perfil ou vincule pelo subdomínio.",
        });
      }
    } catch (error: any) {
      toast({
        variant: "destructive",
        title: "Erro ao detectar CT",
        description: error.message,
      });
    } finally {
      setIsAutoSyncing(false);
    }
  };

  const handleLinkCtBySubdomain = async () => {
    if (!adminPassword || !linkSubdomain.trim()) return;
    setIsLinkingCt(true);
    try {
      const result = await linkLeadToCt({
        adminPassword,
        leadId,
        subdomain: linkSubdomain.trim(),
      });
      toast({
        title: "CT vinculado",
        description: `${result.ctName} (${result.subdomain})`,
      });
      setLinkSubdomain("");
    } catch (error: any) {
      toast({
        variant: "destructive",
        title: "Não foi possível vincular",
        description: error.message,
      });
    } finally {
      setIsLinkingCt(false);
    }
  };

  const handleResetLeadCt = async () => {
    if (!adminPassword) return;
    const confirm = window.confirm(
      "ATENÇÃO: Isso apagará o CT vinculado, todos os dados (alunos, turmas, planos) e os usuários administradores criados para este lead. O lead voltará ao estado inicial de 'Acesso não criado'. Deseja continuar?",
    );
    if (!confirm) return;

    setIsResetting(true);
    try {
      await resetLeadCtAndUser({ adminPassword, leadId });
      toast({
        title: "Reset concluído",
        description: "CT, usuários e dados foram excluídos com sucesso.",
      });
    } catch (error: any) {
      toast({
        variant: "destructive",
        title: "Erro ao resetar",
        description: error.message,
      });
    } finally {
      setIsResetting(false);
    }
  };

  const handleGenerateAccessLink = async () => {
    if (!adminPassword) return;
    try {
      const result = await generateAccessLink({ adminPassword, leadId });
      if (result.token && result.email) {
        const inviteLink = buildFirstAccessInviteUrl(result.token, result.email);

        // Tenta copiar para o clipboard
        try {
          if (navigator.clipboard && window.isSecureContext) {
            await navigator.clipboard.writeText(inviteLink);
          } else {
            // Fallback para navegadores antigos ou contextos não seguros
            const textArea = document.createElement("textarea");
            textArea.value = inviteLink;
            textArea.style.position = "fixed";
            textArea.style.left = "-999999px";
            textArea.style.top = "-999999px";
            document.body.appendChild(textArea);
            textArea.focus();
            textArea.select();
            document.execCommand("copy");
            textArea.remove();
          }

          toast({
            title: "Link gerado e copiado!",
            description: "O link de acesso foi copiado para sua área de transferência.",
          });
        } catch (copyErr) {
          console.error("Erro ao copiar:", copyErr);
          // Se falhar a cópia, pelo menos mostra o link no console ou em um prompt
          window.prompt("Link gerado (não foi possível copiar automaticamente):", inviteLink);
        }
      }
    } catch (error: any) {
      toast({
        variant: "destructive",
        title: "Erro ao gerar link",
        description: error.message,
      });
    }
  };

  const journey = lead.pilotJourney ?? {
    accessCreated: lead.accessCreated,
    onboardingCompleted:
      (lead as { onboarding?: { status?: string } | null }).onboarding?.status ===
        "completed" ||
      Boolean((lead as { onboardingCompleted?: boolean }).onboardingCompleted),
    linkSentToStudents: lead.linkSentToStudents,
    studentsRegistered: lead.studentsRegistered,
    realPixHappened: lead.realPixHappened,
    willingToPay: lead.willingToPay,
  };

  const pilotSteps = [
    { label: "Acesso criado", ok: journey.accessCreated, icon: Link2 },
    { label: "Onboarding concluído", ok: journey.onboardingCompleted, icon: CheckCircle2 },
    { label: "Link enviado", ok: journey.linkSentToStudents, icon: ExternalLink },
    { label: "Alunos cadastrados", ok: journey.studentsRegistered, icon: UserCheck },
    { label: "Pix real", ok: journey.realPixHappened, icon: Activity },
    { label: "Cliente pagante", ok: journey.willingToPay, icon: TrendingUp },
  ];

  return (
    <motion.div 
      initial={{ opacity: 0, y: 10 }}
      animate={{ opacity: 1, y: 0 }}
      className="p-4 sm:p-8 max-w-7xl mx-auto space-y-8 bg-[#050505] min-h-screen text-slate-200"
    >
      {/* Header Section */}
      <div className="flex flex-col md:flex-row md:items-end justify-between gap-6 pb-2 border-b border-white/5">
        <div className="space-y-4">
          <Button 
            variant="ghost" 
            onClick={() => setLocation(adminPath("/crm/leads"))}
            className="h-8 px-2 text-slate-400 hover:text-white -ml-2"
          >
            <ArrowLeft className="h-4 w-4 mr-2" />
            Voltar ao CRM
          </Button>
          
          <div className="space-y-1">
            <h1 className="text-3xl font-bold tracking-tight text-white">{lead.name}</h1>
            <div className="flex items-center gap-2 text-slate-400">
              <span className="flex items-center gap-1.5">
                <Target className="h-3.5 w-3.5 text-primary" />
                {lead.ownerName || "Proprietário não informado"}
              </span>
              <span className="text-white/10">•</span>
              <span className="flex items-center gap-1.5">
                <MapPin className="h-3.5 w-3.5 text-blue-400" />
                {lead.city}
              </span>
            </div>
          </div>
        </div>

        <div className="flex items-center gap-3 bg-[#0F0F0F] p-2 rounded-2xl border border-white/5 shadow-2xl">
          <LeadQuickActions
            leadId={leadId}
            whatsapp={lead.whatsapp}
            onRegisterConversation={() => setConvOpen(true)}
            onUpdateStatus={(s) =>
              void setQuickStatus({
                adminPassword: adminPassword!,
                id: leadId,
                status: s as CrmLeadStatus,
              })
            }
            onSetNextAction={() => document.getElementById("next-action")?.scrollIntoView({ behavior: 'smooth' })}
          />
        </div>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-8">
        {/* Left Column - Main Info */}
        <div className="lg:col-span-8 space-y-8">
          
          {/* Quick Stats Grid */}
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
            <Card className="bg-[#0F0F0F] border-white/5 overflow-hidden group relative">
              <div className="absolute top-0 left-0 w-1 h-full bg-primary" />
              <CardContent className="pt-6">
                <p className="text-xs font-medium text-slate-500 uppercase tracking-wider mb-1">Status Atual</p>
                <div className="flex items-center justify-between">
                  <StatusBadge status={displayStatus} className="text-sm py-1" />
                </div>
              </CardContent>
            </Card>

            <Card className="bg-[#0F0F0F] border-white/5 overflow-hidden relative">
              <div className="absolute top-0 left-0 w-1 h-full bg-blue-500" />
              <CardContent className="pt-6">
                <p className="text-xs font-medium text-slate-500 uppercase tracking-wider mb-1">Prioridade</p>
                <div className="flex items-center justify-between">
                  <PriorityBadge priority={lead.priority} />
                </div>
              </CardContent>
            </Card>

            <Card className="bg-[#0F0F0F] border-white/5 overflow-hidden relative">
              <div className="absolute top-0 left-0 w-1 h-full bg-emerald-500" />
              <CardContent className="pt-6">
                <p className="text-xs font-medium text-slate-500 uppercase tracking-wider mb-1">Validação</p>
                <div className="flex items-center gap-2">
                  <span className="text-2xl font-bold text-white">{lead.validationLevel ?? 0}</span>
                  <span className="text-[10px] text-slate-400 leading-tight">
                    Nível de<br />Compromisso
                  </span>
                </div>
              </CardContent>
            </Card>
          </div>

          {/* Identification Details */}
          <Card className="bg-[#0F0F0F] border-white/5 shadow-xl">
            <CardHeader className="pb-4">
              <div className="flex items-center gap-2">
                <div className="p-2 bg-primary/10 rounded-lg">
                  <ClipboardList className="h-4 w-4 text-primary" />
                </div>
                <CardTitle className="text-lg text-white">Identificação e Contato</CardTitle>
              </div>
            </CardHeader>
            <CardContent className="grid md:grid-cols-2 gap-6">
              <div className="space-y-4">
                <div className="space-y-1.5">
                  <Label className="text-slate-400 text-xs">Nome do Responsável</Label>
                  <Input
                    className="bg-black/40 border-white/10 focus:border-primary/50 transition-colors text-white"
                    defaultValue={lead.ownerName ?? ""}
                    placeholder="Nome igual ao /perfil"
                    onBlur={(e) => void saveLead({ ownerName: e.target.value || undefined })}
                  />
                </div>
                <div className="space-y-1.5">
                  <Label className="text-slate-400 text-xs">E-mail de Acesso</Label>
                  <div className="relative group">
                    <Mail className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-slate-500 group-focus-within:text-primary transition-colors" />
                    <Input
                      className="bg-black/40 border-white/10 focus:border-primary/50 pl-10 transition-colors text-white"
                      defaultValue={lead.email ?? ""}
                      placeholder="email@exemplo.com"
                      onBlur={(e) => void saveLead({ email: e.target.value || undefined })}
                    />
                  </div>
                </div>
                <div className="space-y-1.5">
                  <Label className="text-slate-400 text-xs">Subdomínio do CT</Label>
                  <div className="relative group">
                    <Link2 className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-slate-500 group-focus-within:text-primary transition-colors" />
                    <Input
                      className="bg-black/40 border-white/10 focus:border-primary/50 pl-10 transition-colors text-white"
                      defaultValue={lead.subdomain ?? ""}
                      placeholder="ex: ctgabriel"
                      onBlur={(e) => void saveLead({ subdomain: e.target.value.trim().toLowerCase() || undefined })}
                    />
                  </div>
                </div>
              </div>

              <div className="space-y-4 pt-1">
                <div className="grid grid-cols-2 gap-4">
                  <div className="p-3 bg-black/20 rounded-xl border border-white/5">
                    <p className="text-[10px] text-slate-500 uppercase mb-1">WhatsApp</p>
                    <div className="flex items-center gap-2 text-sm text-slate-200">
                      <Phone className="h-3.5 w-3.5 text-green-500" />
                      {lead.whatsapp}
                    </div>
                  </div>
                  <div className="p-3 bg-black/20 rounded-xl border border-white/5">
                    <p className="text-[10px] text-slate-500 uppercase mb-1">Instagram</p>
                    <div className="flex items-center gap-2 text-sm text-slate-200 truncate">
                      <Instagram className="h-3.5 w-3.5 text-pink-500" />
                      {lead.instagram || "—"}
                    </div>
                  </div>
                </div>
                <div className="p-3 bg-black/20 rounded-xl border border-white/5">
                  <p className="text-[10px] text-slate-500 uppercase mb-1">Modalidades</p>
                  <p className="text-sm text-slate-200">
                    {lead.mainModality ?? lead.modalities?.join(", ") ?? "—"}
                  </p>
                </div>
                <div className="p-3 bg-black/20 rounded-xl border border-white/5">
                  <p className="text-[10px] text-slate-500 uppercase mb-1">Estimativa de Alunos</p>
                  <p className="text-sm text-slate-200 font-semibold">
                    {lead.estimatedStudents ?? "—"} alunos
                  </p>
                </div>
              </div>
            </CardContent>
          </Card>

          {/* Pilot Progress Wizard */}
          <Card className="bg-[#0F0F0F] border-white/5 shadow-xl">
            <CardHeader className="pb-4">
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2">
                  <div className="p-2 bg-blue-500/10 rounded-lg">
                    <Rocket className="h-4 w-4 text-blue-500" />
                  </div>
                  <CardTitle className="text-lg text-white">Jornada do Piloto</CardTitle>
                </div>
                {lead.pilot && (
                  <Badge variant="outline" className="border-blue-500/30 text-blue-400 bg-blue-500/5">
                    {lead.pilot.status}
                  </Badge>
                )}
              </div>
            </CardHeader>
            <CardContent>
              <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
                {pilotSteps.map((step, idx) => (
                  <div 
                    key={idx}
                    className={cn(
                      "flex flex-col items-center justify-center p-4 rounded-2xl border transition-all duration-300",
                      step.ok 
                        ? "bg-emerald-500/5 border-emerald-500/20 text-emerald-400 shadow-[0_0_15px_-3px_rgba(16,185,129,0.1)]" 
                        : "bg-black/40 border-white/5 text-slate-500"
                    )}
                  >
                    <step.icon className={cn("h-6 w-6 mb-2", step.ok ? "text-emerald-500" : "text-slate-600")} />
                    <span className="text-[10px] font-bold uppercase tracking-tighter text-center leading-none">
                      {step.label}
                    </span>
                    {step.ok && <CheckCircle2 className="h-3 w-3 mt-1.5 text-emerald-500" />}
                  </div>
                ))}
              </div>
              
              {lead.pilot && (
                <div className="mt-4 pt-4 border-t border-white/5 flex justify-end">
                  <Button 
                    variant="link" 
                    size="sm" 
                    onClick={() => setLocation(adminPath("/crm/pilotos"))}
                    className="text-blue-400 hover:text-blue-300 h-auto p-0"
                  >
                    Ver detalhes no painel de pilotos
                    <ExternalLink className="ml-1.5 h-3 w-3" />
                  </Button>
                </div>
              )}
            </CardContent>
          </Card>

          {/* Pain points section */}
          <Card className="bg-[#0F0F0F] border-white/5 shadow-xl">
            <CardHeader className="pb-4">
              <div className="flex items-center gap-2">
                <div className="p-2 bg-red-500/10 rounded-lg">
                  <Zap className="h-4 w-4 text-red-500" />
                </div>
                <CardTitle className="text-lg text-white">Dores e Problemas</CardTitle>
              </div>
            </CardHeader>
            <CardContent className="grid md:grid-cols-2 gap-6">
              <div className="space-y-4">
                <div className="p-4 bg-black/40 rounded-2xl border border-white/5 space-y-1">
                  <Label className="text-slate-500 text-[10px] uppercase tracking-wider font-bold">Dor Principal</Label>
                  <p className="text-slate-200 font-medium italic">"{lead.mainPain || "Não identificada"}"</p>
                </div>
                <div className="grid grid-cols-2 gap-4">
                  <div className="p-4 bg-black/40 rounded-2xl border border-white/5 space-y-1">
                    <Label className="text-slate-500 text-[10px] uppercase tracking-wider font-bold">Intensidade</Label>
                    <div className="capitalize">
                      <Badge 
                        variant="outline" 
                        className={cn(
                          "border-0 px-0 text-sm",
                          lead.painIntensity === 'forte' ? "text-red-500" : 
                          lead.painIntensity === 'média' ? "text-amber-500" : "text-slate-400"
                        )}
                      >
                        {lead.painIntensity || "—"}
                      </Badge>
                    </div>
                  </div>
                  <div className="p-4 bg-black/40 rounded-2xl border border-white/5 space-y-1">
                    <Label className="text-slate-500 text-[10px] uppercase tracking-wider font-bold">Ferramenta Atual</Label>
                    <p className="text-slate-200 text-sm">{lead.currentTool || "—"}</p>
                  </div>
                </div>
              </div>

              <div className="space-y-3">
                {[
                  { label: "Como cobra mensalidades", value: lead.conversations[0]?.howChargesLates },
                  { label: "Impacto financeiro (dinheiro parado)", value: lead.conversations[0]?.moneyStalled, icon: TrendingUp },
                  { label: "Impacto operacional (tempo perdido)", value: lead.conversations[0]?.timeLost, icon: Activity },
                ].map((item, i) => (
                  <div key={i} className="flex items-start gap-3 p-3 bg-black/20 rounded-xl border border-white/5">
                    {item.icon && <item.icon className="h-4 w-4 text-primary/50 mt-0.5" />}
                    <div className="space-y-0.5">
                      <p className="text-[10px] text-slate-500 font-bold uppercase">{item.label}</p>
                      <p className="text-sm text-slate-300">{item.value || "—"}</p>
                    </div>
                  </div>
                ))}
              </div>
            </CardContent>
          </Card>
        </div>

        {/* Right Column - Actions & History */}
        <div className="lg:col-span-4 space-y-8">
          
          {/* Next Action Card */}
          <Card className="bg-[#0F0F0F] border-white/5 border-l-4 border-l-primary shadow-xl overflow-hidden relative">
            <CardHeader className="pb-4 bg-primary/5">
              <div className="flex items-center gap-2">
                <div className="p-2 bg-primary/20 rounded-lg">
                  <Activity className="h-4 w-4 text-primary" />
                </div>
                <CardTitle className="text-lg text-white">Próxima Ação</CardTitle>
              </div>
            </CardHeader>
            <CardContent className="pt-6 space-y-4">
              <div id="next-action" className="space-y-4">
                <NextActionForm values={nextActionForm} onChange={setNextActionForm} />
                <Button 
                  className="w-full bg-gradient-gold hover:brightness-110 text-white font-bold h-10 shadow-lg shadow-primary-900/20" 
                  onClick={saveNextAction}
                >
                  Salvar Agendamento
                </Button>
                
                {lead.nextAction && (
                  <div className="p-3 bg-black/40 rounded-xl border border-white/5 space-y-1">
                    <p className="text-[10px] text-slate-500 font-bold uppercase">Agendado para:</p>
                    <div className="flex items-center justify-between text-sm">
                      <span className="text-primary font-medium">
                        {formatNextActionLabel(lead.nextAction)}
                      </span>
                      {lead.nextActionDate && (
                        <span className="text-slate-400">
                          {format(lead.nextActionDate, "dd 'de' MMMM", { locale: ptBR })}
                        </span>
                      )}
                    </div>
                  </div>
                )}
              </div>
            </CardContent>
          </Card>

          {/* CT Operations */}
          <Card className="bg-[#0F0F0F] border-white/5 shadow-xl">
            <CardHeader 
              className="pb-4 cursor-pointer hover:bg-white/5 transition-colors"
              onClick={() => setShowCtOps(!showCtOps)}
            >
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2">
                  <div className="p-2 bg-slate-500/10 rounded-lg">
                    <Settings2 className="h-4 w-4 text-slate-400" />
                  </div>
                  <CardTitle className="text-lg text-white">Gestão Técnica</CardTitle>
                </div>
                {showCtOps ? <ChevronUp className="h-4 w-4" /> : <ChevronDown className="h-4 w-4" />}
              </div>
            </CardHeader>
            <AnimatePresence>
              {showCtOps && (
                <motion.div
                  initial={{ height: 0, opacity: 0 }}
                  animate={{ height: 'auto', opacity: 1 }}
                  exit={{ height: 0, opacity: 0 }}
                  className="overflow-hidden"
                >
                  <CardContent className="space-y-6 pt-2">
                    <div className="grid grid-cols-1 gap-2">
                      <Button
                        variant="outline"
                        className="bg-black/40 border-white/10 hover:bg-white/5 justify-start text-xs font-bold text-white"
                        onClick={() => void sendAccessEmail({ adminPassword: adminPassword!, leadId })}
                      >
                        <Mail className="h-3.5 w-3.5 mr-2 text-primary" />
                        Enviar convite por e-mail
                      </Button>
                      <Button
                        variant="outline"
                        className="bg-black/40 border-white/10 hover:bg-white/5 justify-start text-xs font-bold text-white"
                        onClick={() => void handleGenerateAccessLink()}
                      >
                        <Link2 className="h-3.5 w-3.5 mr-2 text-blue-500" />
                        Gerar link de acesso
                      </Button>
                      <Button
                        variant="outline"
                        className="bg-red-500/5 border-red-500/20 text-red-500 hover:bg-red-500/10 justify-start text-xs font-bold"
                        disabled={isResetting}
                        onClick={() => void handleResetLeadCt()}
                      >
                        <RefreshCcw className={cn("h-3.5 w-3.5 mr-2", isResetting && "animate-spin")} />
                        Resetar CT e Usuário
                      </Button>
                    </div>

                    <div className="space-y-4 pt-4 border-t border-white/5">
                      <p className="text-[10px] text-slate-500 leading-relaxed">
                        Vincule este lead a um CT existente usando o subdomínio abaixo:
                      </p>
                      <div className="space-y-2">
                        <Input
                          className="bg-black/40 border-white/10 text-xs h-9 text-white"
                          value={linkSubdomain}
                          onChange={(e) => setLinkSubdomain(e.target.value)}
                          placeholder="ex: ctgabriel"
                        />
                        <div className="flex gap-2">
                          <Button
                            className="flex-1 text-xs h-8 bg-white/5 hover:bg-white/10 text-white"
                            variant="ghost"
                            disabled={isAutoSyncing}
                            onClick={() => void handleDetectCt()}
                          >
                            Auto-Detectar
                          </Button>
                          <Button
                            className="flex-1 text-xs h-8 bg-blue-600 hover:bg-blue-500 text-white font-bold"
                            disabled={isLinkingCt || !linkSubdomain.trim()}
                            onClick={() => void handleLinkCtBySubdomain()}
                          >
                            Vincular
                          </Button>
                        </div>
                      </div>
                    </div>
                  </CardContent>
                </motion.div>
              )}
            </AnimatePresence>
          </Card>

          {/* Notes & Timeline */}
          <Card className="bg-[#0F0F0F] border-white/5 shadow-xl">
            <CardHeader className="pb-4">
              <div className="flex items-center gap-2">
                <div className="p-2 bg-emerald-500/10 rounded-lg">
                  <MessageSquare className="h-4 w-4 text-emerald-500" />
                </div>
                <CardTitle className="text-lg text-white">Timeline</CardTitle>
              </div>
            </CardHeader>
            <CardContent className="space-y-6">
              <div className="space-y-3">
                <div className="flex gap-2">
                  <Input
                    className="bg-black/40 border-white/10 text-sm h-10 text-white"
                    value={newNote}
                    onChange={(e) => setNewNote(e.target.value)}
                    placeholder="Escrever nota..."
                  />
                  <Button
                    size="icon"
                    className="shrink-0 bg-emerald-600 hover:bg-emerald-500"
                    onClick={() => {
                      if (!newNote.trim() || !adminPassword) return;
                      void addNote({ adminPassword, leadId, content: newNote }).then(() => {
                        setNewNote("");
                        toast({ title: "Nota registrada" });
                      });
                    }}
                  >
                    <Plus className="h-4 w-4" />
                  </Button>
                </div>

                <div className="space-y-4 pt-4 max-h-[400px] overflow-y-auto pr-2 scrollbar-thin scrollbar-thumb-white/10">
                  {/* Notes Timeline */}
                  {[...lead.notes, ...lead.conversations]
                    .sort((a, b) => {
                      const dateA = 'date' in a ? a.date : a.createdAt;
                      const dateB = 'date' in b ? b.date : b.createdAt;
                      return dateB - dateA;
                    })
                    .map((item, idx) => {
                      const isConv = 'notes' in item && 'date' in item;
                      const date = 'date' in item ? item.date : item.createdAt;
                      const content = 'notes' in item ? item.notes : item.content;

                      return (
                        <div key={idx} className="relative pl-6 pb-2 group">
                          {/* Timeline Line */}
                          <div className="absolute left-0 top-0 bottom-0 w-[1px] bg-white/5 group-last:bottom-4" />
                          {/* Timeline Dot */}
                          <div className={cn(
                            "absolute left-[-3.5px] top-1.5 h-2 w-2 rounded-full border-2 border-[#0F0F0F]",
                            isConv ? "bg-primary shadow-[0_0_8px_rgba(201,168,76,0.4)]" : "bg-slate-700"
                          )} />
                          
                          <div className="space-y-1">
                            <div className="flex items-center justify-between">
                              <span className="text-[10px] font-bold text-slate-500 uppercase tracking-tighter">
                                {format(date, "dd 'de' MMM, HH:mm", { locale: ptBR })}
                              </span>
                              {isConv && (
                                <Badge variant="outline" className="text-[8px] h-3.5 px-1 border-primary/30 text-primary">
                                  CONVERSA
                                </Badge>
                              )}
                            </div>
                            <p className="text-sm text-slate-300 leading-relaxed">
                              {content}
                            </p>
                          </div>
                        </div>
                      );
                    })}
                  
                  {lead.notes.length === 0 && lead.conversations.length === 0 && (
                    <div className="text-center py-8">
                      <p className="text-sm text-slate-600 italic">Nenhum registro encontrado.</p>
                    </div>
                  )}
                </div>
              </div>
            </CardContent>
          </Card>
        </div>
      </div>

      <RegisterConversationSheet
        leadId={leadId}
        open={convOpen}
        onOpenChange={setConvOpen}
      />
    </motion.div>
  );
}
