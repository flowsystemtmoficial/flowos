// @ts-nocheck
import React, { useState } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { Checkbox } from "@/components/ui/checkbox";
import { 
  Dialog, 
  DialogContent, 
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
  AlertCircle, 
  Plus, 
  Search, 
  Filter, 
  LayoutGrid, 
  List, 
  User, 
  HelpCircle, 
  Clock, 
  Zap, 
  CheckCircle2, 
  MessageSquare,
  BarChart3,
  Loader2
} from "lucide-react";
import { toast } from "@/lib/notify";
import { cn } from "@/lib/utils";

const STEP_OPTIONS = [
  { value: "convite", label: "Convite" },
  { value: "cadastro do CT", label: "Cadastro do CT" },
  { value: "login", label: "Login" },
  { value: "primeiro acesso ao painel", label: "1º Acesso ao Painel" },
  { value: "configuração de planos", label: "Configuração de Planos" },
  { value: "configuração de turmas", label: "Configuração de Turmas" },
  { value: "copiar link", label: "Copiar Link" },
  { value: "enviar link para alunos", label: "Enviar Link Alunos" },
  { value: "alunos não entenderam", label: "Alunos não entenderam" },
  { value: "outro", label: "Outro" },
];

const REASON_OPTIONS = [
  { value: "falta de tempo", label: "Falta de tempo" },
  { value: "falta de clareza", label: "Falta de clareza" },
  { value: "medo de errar", label: "Medo de errar" },
  { value: "dificuldade técnica", label: "Dificuldade técnica" },
  { value: "falta de prioridade", label: "Falta de prioridade" },
  { value: "não viu valor suficiente", label: "Não viu valor suficiente" },
  { value: "outro", label: "Outro" },
];

const IMPACT_OPTIONS = [
  { value: "baixo", label: "Baixo", color: "bg-blue-500/10 text-blue-400" },
  { value: "médio", label: "Médio", color: "bg-yellow-500/10 text-yellow-400" },
  { value: "alto", label: "Alto", color: "bg-red-500/10 text-red-400" },
];

export default function ValidationBlockers() {
  const { adminPassword } = useAdminAuth();
  const blockers = useQuery(api.validation.listOnboardingBlockers, { adminPassword: adminPassword || "" });
  const leads = useQuery(api.validation.listValidationLeads, { adminPassword: adminPassword || "" });
  const createBlocker = useMutation(api.validation.createOnboardingBlocker);
  const updateStatus = useMutation(api.validation.updateBlockerStatus);

  const [viewMode, setViewMode] = useState<"list" | "grid">("grid");
  const [isNewBlockerOpen, setIsNewBlockerOpen] = useState(false);
  const [newBlocker, setNewBlocker] = useState({
    leadId: "" as any,
    step: "configuração de planos" as any,
    description: "",
    probableReason: "falta de clareza" as any,
    impact: "médio" as any,
    askedForHelp: false,
    assistedOnboardingNeeded: false,
    needsProductChange: false,
    needsMessageChange: false,
    needsTutorialChange: false,
  });

  if (!blockers || !leads) {
    return (
      <div className="flex items-center justify-center h-[400px]">
        <Loader2 className="w-8 h-8 animate-spin text-primary" />
      </div>
    );
  }

  const handleCreateBlocker = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!newBlocker.leadId) {
      toast.error("Selecione um lead.");
      return;
    }
    try {
      await createBlocker({
        adminPassword: adminPassword || "",
        ...newBlocker
      });
      toast.success("Trava registrada!");
      setIsNewBlockerOpen(false);
      resetForm();
    } catch (error) {
      toast.error("Erro ao registrar trava.");
    }
  };

  const resetForm = () => {
    setNewBlocker({
      leadId: "" as any,
      step: "configuração de planos",
      description: "",
      probableReason: "falta de clareza",
      impact: "médio",
      askedForHelp: false,
      assistedOnboardingNeeded: false,
      needsProductChange: false,
      needsMessageChange: false,
      needsTutorialChange: false,
    });
  };

  const groupedBlockers = blockers.reduce((acc, blocker) => {
    const step = blocker.step;
    if (!acc[step]) acc[step] = [];
    acc[step].push(blocker);
    return acc;
  }, {} as Record<string, typeof blockers>);

  return (
    <div className="space-y-8 p-14">
      <div className="flex justify-between items-end">
        <div className="flex flex-col gap-2">
          <h1 className="text-3xl font-bold text-white tracking-tight flex items-center gap-3">
            <AlertCircle className="w-8 h-8 text-red-500" />
            Travas de Onboarding
          </h1>
          <p className="text-[#B8BDC7]">Identifique onde os professores estão abandonando o barco.</p>
        </div>
        <div className="flex gap-4">
          <div className="flex bg-white/5 rounded-xl p-1 border border-card-border">
            <Button 
              variant="ghost" 
              size="sm" 
              className={cn("h-8 w-8 p-0 rounded-lg", viewMode === 'grid' ? "bg-white/10 text-white" : "text-[#6A7180] hover:text-[#B8BDC7]")}
              onClick={() => setViewMode('grid')}
            >
              <LayoutGrid className="w-4 h-4" />
            </Button>
            <Button 
              variant="ghost" 
              size="sm" 
              className={cn("h-8 w-8 p-0 rounded-lg", viewMode === 'list' ? "bg-white/10 text-white" : "text-[#6A7180] hover:text-[#B8BDC7]")}
              onClick={() => setViewMode('list')}
            >
              <List className="w-4 h-4" />
            </Button>
          </div>
          <Dialog open={isNewBlockerOpen} onOpenChange={setIsNewBlockerOpen}>
            <DialogTrigger asChild>
              <Button className="bg-red-600 hover:bg-red-700 text-white font-bold gap-2 shadow-lg shadow-red-600/20">
                <Plus className="w-4 h-4" />
                Registrar Trava
              </Button>
            </DialogTrigger>
            <DialogContent fullscreenMobile className="bg-card border-card-border text-white max-w-2xl rounded-2xl shadow-card">
              <DialogHeader>
                <DialogTitle className="text-xl font-bold">Registrar Trava de Onboarding</DialogTitle>
              </DialogHeader>
              <form onSubmit={handleCreateBlocker} className="space-y-4 py-4">
                <div className="grid grid-cols-2 gap-4">
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">CT / Lead</Label>
                    <Select value={newBlocker.leadId} onValueChange={(val) => setNewBlocker({...newBlocker, leadId: val as any})}>
                      <SelectTrigger className="bg-background border-card-border h-11">
                        <SelectValue placeholder="Selecione o lead..." />
                      </SelectTrigger>
                      <SelectContent className="bg-card border-card-border text-white">
                        {leads.map(lead => (
                          <SelectItem key={lead._id} value={lead._id}>{lead.name}</SelectItem>
                        ))}
                      </SelectContent>
                    </Select>
                  </div>
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Etapa da Trava</Label>
                    <Select value={newBlocker.step} onValueChange={(val) => setNewBlocker({...newBlocker, step: val as any})}>
                      <SelectTrigger className="bg-background border-card-border h-11">
                        <SelectValue />
                      </SelectTrigger>
                      <SelectContent className="bg-card border-card-border text-white">
                        {STEP_OPTIONS.map(o => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}
                      </SelectContent>
                    </Select>
                  </div>
                </div>

                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Descrição da Trava</Label>
                  <Textarea 
                    className="bg-background border-card-border focus:ring-primary/20" 
                    placeholder="O que exatamente aconteceu?"
                    value={newBlocker.description}
                    onChange={(e) => setNewBlocker({...newBlocker, description: e.target.value})}
                  />
                </div>

                <div className="grid grid-cols-2 gap-4">
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Motivo Provável</Label>
                    <Select value={newBlocker.probableReason} onValueChange={(val) => setNewBlocker({...newBlocker, probableReason: val as any})}>
                      <SelectTrigger className="bg-background border-card-border h-11">
                        <SelectValue />
                      </SelectTrigger>
                      <SelectContent className="bg-card border-card-border text-white">
                        {REASON_OPTIONS.map(o => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}
                      </SelectContent>
                    </Select>
                  </div>
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Impacto</Label>
                    <Select value={newBlocker.impact} onValueChange={(val) => setNewBlocker({...newBlocker, impact: val as any})}>
                      <SelectTrigger className="bg-background border-card-border h-11">
                        <SelectValue />
                      </SelectTrigger>
                      <SelectContent className="bg-card border-card-border text-white">
                        {IMPACT_OPTIONS.map(o => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}
                      </SelectContent>
                    </Select>
                  </div>
                </div>

                <div className="grid grid-cols-2 gap-4 pt-2">
                  <CheckItem label="Pediu ajuda?" checked={newBlocker.askedForHelp} onToggle={() => setNewBlocker({...newBlocker, askedForHelp: !newBlocker.askedForHelp})} />
                  <CheckItem label="Precisa de Onboarding Assistido?" checked={newBlocker.assistedOnboardingNeeded} onToggle={() => setNewBlocker({...newBlocker, assistedOnboardingNeeded: !newBlocker.assistedOnboardingNeeded})} />
                  <CheckItem label="Precisa mudar o Produto?" checked={newBlocker.needsProductChange} onToggle={() => setNewBlocker({...newBlocker, needsProductChange: !newBlocker.needsProductChange})} />
                  <CheckItem label="Precisa mudar a Mensagem?" checked={newBlocker.needsMessageChange} onToggle={() => setNewBlocker({...newBlocker, needsMessageChange: !newBlocker.needsMessageChange})} />
                  <CheckItem label="Precisa mudar o Tutorial?" checked={newBlocker.needsTutorialChange} onToggle={() => setNewBlocker({...newBlocker, needsTutorialChange: !newBlocker.needsTutorialChange})} />
                </div>

                <Button type="submit" className="w-full bg-red-600 hover:bg-red-700 text-white font-bold py-6 shadow-lg shadow-red-600/20">
                  Registrar Trava de Onboarding
                </Button>
              </form>
            </DialogContent>
          </Dialog>
        </div>
      </div>

      {viewMode === 'grid' ? (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          {Object.entries(groupedBlockers).map(([step, stepBlockers]) => (
            <div key={step} className="space-y-4">
              <div className="flex items-center justify-between px-1">
                <h3 className="text-xs font-bold text-[#6A7180] uppercase tracking-wider">{step}</h3>
                <Badge variant="outline" className="text-[10px] border-card-border text-[#6A7180]">{stepBlockers.length}</Badge>
              </div>
              {stepBlockers.map((blocker) => (
                <Card key={blocker._id} className="bg-card border-card-border rounded-2xl shadow-card transition-all hover:bg-white/5">
                  <CardContent className="pt-6 space-y-4">
                    <div className="flex justify-between items-start">
                      <div className="flex items-center gap-2">
                        <div className="w-8 h-8 rounded-lg bg-white/5 flex items-center justify-center text-primary">
                          <User className="w-4 h-4" />
                        </div>
                        <span className="text-sm font-bold text-white">{blocker.leadName}</span>
                      </div>
                      <Badge className={cn(
                        "text-[10px] px-2 py-0.5",
                        IMPACT_OPTIONS.find(o => o.value === blocker.impact)?.color
                      )}>
                        {blocker.impact}
                      </Badge>
                    </div>

                    <p className="text-sm text-[#B8BDC7] line-clamp-2 leading-relaxed italic">
                      "{blocker.description}"
                    </p>

                    <div className="flex flex-wrap gap-2 pt-2 border-t border-card-border">
                      {blocker.askedForHelp && <Badge variant="secondary" className="text-[9px] bg-blue-500/10 text-blue-400 border-none">Pediu Ajuda</Badge>}
                      {blocker.needsProductChange && <Badge variant="secondary" className="text-[9px] bg-purple-500/10 text-purple-400 border-none">Alt. Produto</Badge>}
                      {blocker.assistedOnboardingNeeded && <Badge variant="secondary" className="text-[9px] bg-primary/10 text-primary border-none">Assistido</Badge>}
                    </div>

                    <div className="flex items-center justify-between pt-2">
                      <div className="flex items-center gap-1 text-[10px] text-[#6A7180]">
                        <Clock className="w-3 h-3" />
                        {new Date(blocker._creationTime).toLocaleDateString()}
                      </div>
                      <Select 
                        value={blocker.status} 
                        onValueChange={(val) => updateStatus({ adminPassword: adminPassword || "", id: blocker._id, status: val as any })}
                      >
                        <SelectTrigger className="h-7 text-[10px] bg-white/5 border-card-border w-fit">
                          <SelectValue />
                        </SelectTrigger>
                        <SelectContent className="bg-card border-card-border text-white">
                          <SelectItem value="identificado">Identificado</SelectItem>
                          <SelectItem value="em análise">Em Análise</SelectItem>
                          <SelectItem value="resolvido">Resolvido</SelectItem>
                          <SelectItem value="ignorado">Ignorado</SelectItem>
                        </SelectContent>
                      </Select>
                    </div>
                  </CardContent>
                </Card>
              ))}
            </div>
          ))}
        </div>
      ) : (
        <Card className="bg-card border-card-border rounded-2xl shadow-card overflow-hidden">
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse">
              <thead>
                <tr className="border-b border-card-border bg-white/5">
                  <th className="p-4 text-xs font-bold text-[#6A7180] uppercase">Lead</th>
                  <th className="p-4 text-xs font-bold text-[#6A7180] uppercase">Etapa</th>
                  <th className="p-4 text-xs font-bold text-[#6A7180] uppercase">Motivo</th>
                  <th className="p-4 text-xs font-bold text-[#6A7180] uppercase">Impacto</th>
                  <th className="p-4 text-xs font-bold text-[#6A7180] uppercase">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-card-border">
                {blockers.map((blocker) => (
                  <tr key={blocker._id} className="hover:bg-white/5 transition-colors group">
                    <td className="p-4">
                      <div className="font-bold text-white text-sm">{blocker.leadName}</div>
                      <div className="text-[10px] text-[#6A7180]">{new Date(blocker._creationTime).toLocaleDateString()}</div>
                    </td>
                    <td className="p-4">
                      <Badge variant="outline" className="text-[10px] border-card-border text-[#B8BDC7]">{blocker.step}</Badge>
                    </td>
                    <td className="p-4 text-sm text-[#B8BDC7]">{blocker.probableReason}</td>
                    <td className="p-4">
                      <Badge className={cn(
                        "text-[10px]",
                        IMPACT_OPTIONS.find(o => o.value === blocker.impact)?.color
                      )}>
                        {blocker.impact}
                      </Badge>
                    </td>
                    <td className="p-4">
                      <Select 
                        value={blocker.status} 
                        onValueChange={(val) => updateStatus({ adminPassword: adminPassword || "", id: blocker._id, status: val as any })}
                      >
                        <SelectTrigger className="h-8 text-[10px] bg-white/5 border-card-border">
                          <SelectValue />
                        </SelectTrigger>
                        <SelectContent className="bg-card border-card-border text-white">
                          <SelectItem value="identificado">Identificado</SelectItem>
                          <SelectItem value="em análise">Em Análise</SelectItem>
                          <SelectItem value="resolvido">Resolvido</SelectItem>
                          <SelectItem value="ignorado">Ignorado</SelectItem>
                        </SelectContent>
                      </Select>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </Card>
      )}

      {blockers.length === 0 && (
        <div className="text-center py-20 bg-card rounded-3xl border-2 border-dashed border-card-border shadow-card">
          <Zap className="w-12 h-12 text-[#6A7180] mx-auto mb-4" />
          <h3 className="text-[#B8BDC7] font-bold">Tudo fluindo bem!</h3>
          <p className="text-[#6A7180] text-sm">Nenhuma trava de onboarding registrada recentemente.</p>
        </div>
      )}
    </div>
  );
}

function CheckItem({ label, checked, onToggle }: { label: string, checked: boolean, onToggle: () => void }) {
  return (
    <div 
      className={cn(
        "flex items-center gap-2 cursor-pointer group select-none p-2 rounded-xl transition-colors",
        checked ? "bg-green-500/5 text-green-500" : "hover:bg-white/5 text-[#6A7180]"
      )}
      onClick={onToggle}
    >
      <div className={cn(
        "w-4 h-4 rounded border flex items-center justify-center transition-colors",
        checked ? "bg-green-500 border-green-500" : "border-card-border group-hover:border-[#B8BDC7]"
      )}>
        {checked && <CheckCircle2 className="w-3 h-3 text-white" />}
      </div>
      <span className="text-xs font-medium">{label}</span>
    </div>
  );
}
