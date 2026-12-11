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
  Gavel, 
  Plus, 
  CheckCircle2, 
  XCircle, 
  Clock, 
  Target, 
  Zap, 
  ArrowRight, 
  AlertTriangle,
  Info,
  TrendingUp,
  BrainCircuit,
  Settings,
  Loader2
} from "lucide-react";
import { toast } from "@/lib/notify";
import { cn } from "@/lib/utils";

const TYPE_OPTIONS = [
  { value: "construir", label: "Construir" },
  { value: "não construir", label: "Não Construir" },
  { value: "validar manualmente", label: "Validar Manualmente" },
  { value: "melhorar onboarding", label: "Melhorar Onboarding" },
  { value: "melhorar mensagem", label: "Melhorar Mensagem" },
  { value: "cortar", label: "Cortar" },
  { value: "adiar", label: "Adiar" },
];

const EVIDENCE_LEVELS = [
  { value: "baixa", label: "Baixa" },
  { value: "média", label: "Média" },
  { value: "alta", label: "Alta" },
];

const EFFORT_OPTIONS = [
  { value: "baixo", label: "Baixo" },
  { value: "médio", label: "Médio" },
  { value: "alto", label: "Alto" },
];

const PRIORITY_OPTIONS = [
  { value: "baixa", label: "Baixa" },
  { value: "média", label: "Média" },
  { value: "alta", label: "Alta" },
];

const STATUS_OPTIONS = [
  { value: "proposta", label: "Proposta" },
  { value: "aprovada", label: "Aprovada" },
  { value: "em execução", label: "Em Execução" },
  { value: "concluída", label: "Concluída" },
  { value: "descartada", label: "Descartada" },
];

export default function ValidationDecisions() {
  const { adminPassword } = useAdminAuth();
  const decisions = useQuery(api.validation.listDecisions, { adminPassword: adminPassword || "" });
  const createDecision = useMutation(api.validation.createDecision);
  const updateDecision = useMutation(api.validation.updateDecision);

  const [isModalOpen, setIsModalOpen] = useState(false);
  const [formData, setFormData] = useState({
    title: "",
    type: "construir" as any,
    description: "",
    evidenceUsed: "",
    evidenceLevel: "média" as any,
    expectedImpact: "",
    estimatedEffort: "médio" as any,
    priority: "média" as any,
    rationale: "",
    status: "proposta" as any,
  });

  if (!decisions) {
    return (
      <div className="flex items-center justify-center h-[400px]">
        <Loader2 className="w-8 h-8 animate-spin text-primary" />
      </div>
    );
  }

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      await createDecision({
        adminPassword: adminPassword || "",
        ...formData
      });
      toast.success("Decisão registrada!");
      setIsModalOpen(false);
      resetForm();
    } catch (error) {
      toast.error("Erro ao registrar decisão.");
    }
  };

  const resetForm = () => {
    setFormData({
      title: "",
      type: "construir",
      description: "",
      evidenceUsed: "",
      evidenceLevel: "média",
      expectedImpact: "",
      estimatedEffort: "médio",
      priority: "média",
      rationale: "",
      status: "proposta",
    });
  };

  const getMatrixRecommendation = (evidence: string, effort: string) => {
    if (evidence === 'alta' && effort === 'baixo') return { label: "Priorizar", color: "text-green-500 bg-green-500/10" };
    if (evidence === 'alta' && effort === 'alto') return { label: "Planejar", color: "text-blue-500 bg-blue-500/10" };
    if (evidence === 'baixa' && effort === 'baixo') return { label: "Testar Manualmente", color: "text-yellow-500 bg-yellow-500/10" };
    if (evidence === 'baixa' && effort === 'alto') return { label: "Cortar por Enquanto", color: "text-red-500 bg-red-500/10" };
    return { label: "Analisar", color: "text-[#6A7180] bg-white/5" };
  };

  return (
    <div className="space-y-8 p-14">
      <div className="flex justify-between items-end">
        <div className="flex flex-col gap-2">
          <h1 className="text-3xl font-bold text-white tracking-tight flex items-center gap-3">
            <Gavel className="w-8 h-8 text-[#B8BDC7]" />
            Decisões de Produto
          </h1>
          <p className="text-[#B8BDC7]">Decisões tomadas com base em evidências e fatos da validação.</p>
        </div>
        <Dialog open={isModalOpen} onOpenChange={setIsModalOpen}>
          <DialogTrigger asChild>
            <Button className="bg-white hover:bg-[#B8BDC7] text-black font-bold gap-2 shadow-lg shadow-white/10">
              <Plus className="w-4 h-4" />
              Nova Decisão
            </Button>
          </DialogTrigger>
          <DialogContent fullscreenMobile className="bg-card border-card-border text-white max-w-3xl rounded-2xl shadow-card">
            <DialogHeader>
              <DialogTitle className="text-xl font-bold">Registrar Decisão de Produto</DialogTitle>
            </DialogHeader>
            <form onSubmit={handleSubmit} className="space-y-6 py-4">
              <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                <div className="space-y-4">
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Título da Decisão</Label>
                    <Input 
                      required
                      className="bg-background border-card-border h-11 focus:ring-primary/20" 
                      placeholder="Ex: Criar checkout simplificado"
                      value={formData.title}
                      onChange={(e) => setFormData({...formData, title: e.target.value})}
                    />
                  </div>
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Tipo de Ação</Label>
                    <Select value={formData.type} onValueChange={(val) => setFormData({...formData, type: val as any})}>
                      <SelectTrigger className="bg-background border-card-border h-11">
                        <SelectValue />
                      </SelectTrigger>
                      <SelectContent className="bg-card border-card-border text-white">
                        {TYPE_OPTIONS.map(o => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}
                      </SelectContent>
                    </Select>
                  </div>
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Descrição da Decisão</Label>
                    <Textarea 
                      className="bg-background border-card-border h-24 focus:ring-primary/20" 
                      placeholder="O que foi decidido exatamente?"
                      value={formData.description}
                      onChange={(e) => setFormData({...formData, description: e.target.value})}
                    />
                  </div>
                </div>

                <div className="space-y-4">
                  <div className="grid grid-cols-2 gap-4">
                    <div className="space-y-2">
                      <Label className="text-xs font-bold uppercase text-[#6A7180]">Nível de Evidência</Label>
                      <Select value={formData.evidenceLevel} onValueChange={(val) => setFormData({...formData, evidenceLevel: val as any})}>
                        <SelectTrigger className="bg-background border-card-border h-11">
                          <SelectValue />
                        </SelectTrigger>
                        <SelectContent className="bg-card border-card-border text-white">
                          {EVIDENCE_LEVELS.map(o => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}
                        </SelectContent>
                      </Select>
                    </div>
                    <div className="space-y-2">
                      <Label className="text-xs font-bold uppercase text-[#6A7180]">Esforço Estimado</Label>
                      <Select value={formData.estimatedEffort} onValueChange={(val) => setFormData({...formData, estimatedEffort: val as any})}>
                        <SelectTrigger className="bg-background border-card-border h-11">
                          <SelectValue />
                        </SelectTrigger>
                        <SelectContent className="bg-card border-card-border text-white">
                          {EFFORT_OPTIONS.map(o => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}
                        </SelectContent>
                      </Select>
                    </div>
                  </div>

                  <div className="p-4 rounded-2xl bg-white/5 border border-card-border space-y-2">
                    <div className="text-[10px] font-bold text-[#6A7180] uppercase">Matriz de Priorização</div>
                    <div className={cn("text-xs font-bold px-3 py-1 rounded-full w-fit", getMatrixRecommendation(formData.evidenceLevel, formData.estimatedEffort).color)}>
                      Recomendação: {getMatrixRecommendation(formData.evidenceLevel, formData.estimatedEffort).label}
                    </div>
                  </div>

                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Evidências Usadas</Label>
                    <Textarea 
                      className="bg-background border-card-border h-20 focus:ring-primary/20" 
                      placeholder="Quais fatos ou conversas sustentam isso?"
                      value={formData.evidenceUsed}
                      onChange={(e) => setFormData({...formData, evidenceUsed: e.target.value})}
                    />
                  </div>
                </div>
              </div>

              <div className="bg-white/5 p-6 rounded-2xl border border-card-border space-y-4">
                <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Impacto Esperado</Label>
                    <Input 
                      className="bg-background border-card-border h-11 focus:ring-primary/20" 
                      placeholder="Ex: Aumento de 20% na conversão de pilotos"
                      value={formData.expectedImpact}
                      onChange={(e) => setFormData({...formData, expectedImpact: e.target.value})}
                    />
                  </div>
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Motivo da Decisão (Rationale)</Label>
                    <Input 
                      className="bg-background border-card-border h-11 focus:ring-primary/20" 
                      placeholder="Por que estamos decidindo isso agora?"
                      value={formData.rationale}
                      onChange={(e) => setFormData({...formData, rationale: e.target.value})}
                    />
                  </div>
                </div>
                <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Prioridade</Label>
                    <Select value={formData.priority} onValueChange={(val) => setFormData({...formData, priority: val as any})}>
                      <SelectTrigger className="bg-background border-card-border h-11">
                        <SelectValue />
                      </SelectTrigger>
                      <SelectContent className="bg-card border-card-border text-white">
                        {PRIORITY_OPTIONS.map(o => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}
                      </SelectContent>
                    </Select>
                  </div>
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Status Atual</Label>
                    <Select value={formData.status} onValueChange={(val) => setFormData({...formData, status: val as any})}>
                      <SelectTrigger className="bg-background border-card-border h-11">
                        <SelectValue />
                      </SelectTrigger>
                      <SelectContent className="bg-card border-card-border text-white">
                        {STATUS_OPTIONS.map(o => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}
                      </SelectContent>
                    </Select>
                  </div>
                </div>
              </div>

              <Button type="submit" className="w-full bg-white hover:bg-[#B8BDC7] text-black font-bold py-6 text-lg shadow-lg shadow-white/10">
                Registrar Decisão Final
              </Button>
            </form>
          </DialogContent>
        </Dialog>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-8">
        {decisions.map((decision) => {
          const recommendation = getMatrixRecommendation(decision.evidenceLevel, decision.estimatedEffort);
          return (
            <Card key={decision._id} className="bg-card border-card-border rounded-2xl shadow-card overflow-hidden hover:bg-white/5 transition-all group">
              <div className={cn("h-1.5 w-full", 
                decision.status === 'concluída' ? 'bg-green-500' : 
                decision.status === 'descartada' ? 'bg-red-500' : 'bg-blue-500'
              )} />
              <CardHeader className="pb-3">
                <div className="flex justify-between items-start">
                  <div className="space-y-1">
                    <Badge variant="outline" className="text-[10px] border-card-border text-[#6A7180] uppercase bg-white/5">
                      {decision.type}
                    </Badge>
                    <CardTitle className="text-xl font-bold text-white leading-tight">
                      {decision.title}
                    </CardTitle>
                  </div>
                  <div className={cn("text-[10px] font-bold px-2 py-0.5 rounded-full", recommendation.color)}>
                    {recommendation.label}
                  </div>
                </div>
              </CardHeader>
              <CardContent className="space-y-4">
                <p className="text-sm text-[#B8BDC7] leading-relaxed italic">
                  "{decision.description}"
                </p>

                <div className="grid grid-cols-3 gap-4">
                  <div className="p-3 rounded-2xl bg-white/5 border border-card-border">
                    <div className="text-[8px] text-[#6A7180] uppercase font-bold mb-1">Impacto</div>
                    <div className="text-xs text-white font-medium truncate">{decision.expectedImpact}</div>
                  </div>
                  <div className="p-3 rounded-2xl bg-white/5 border border-card-border">
                    <div className="text-[8px] text-[#6A7180] uppercase font-bold mb-1">Prioridade</div>
                    <Badge className={cn(
                      "text-[9px] w-full justify-center h-5",
                      decision.priority === 'alta' ? 'bg-red-500/10 text-red-400' : decision.priority === 'média' ? 'bg-yellow-500/10 text-yellow-400' : 'bg-blue-500/10 text-blue-400'
                    )}>
                      {decision.priority}
                    </Badge>
                  </div>
                  <div className="p-3 rounded-2xl bg-white/5 border border-card-border">
                    <div className="text-[8px] text-[#6A7180] uppercase font-bold mb-1">Evidência</div>
                    <div className="text-xs text-white font-medium truncate capitalize">{decision.evidenceLevel}</div>
                  </div>
                </div>

                <div className="bg-white/5 p-4 rounded-2xl border border-card-border space-y-3">
                  <div className="flex items-start gap-2">
                    <Info className="w-4 h-4 text-[#6A7180] mt-0.5 shrink-0" />
                    <div className="space-y-1">
                      <div className="text-[8px] text-[#6A7180] uppercase font-bold">Raciocínio</div>
                      <p className="text-[11px] text-[#B8BDC7] leading-relaxed">{decision.rationale}</p>
                    </div>
                  </div>
                </div>

                <div className="flex items-center justify-between pt-2">
                  <div className="text-[10px] text-[#6A7180] flex items-center gap-1">
                    <Clock className="w-3 h-3" />
                    {new Date(decision._creationTime).toLocaleDateString()}
                  </div>
                  <Select 
                    value={decision.status} 
                    onValueChange={(val) => updateDecision({ adminPassword: adminPassword || "", id: decision._id, status: val as any })}
                  >
                    <SelectTrigger className="h-8 text-[10px] bg-white/5 border-card-border w-fit">
                      <SelectValue />
                    </SelectTrigger>
                    <SelectContent className="bg-card border-card-border text-white">
                      {STATUS_OPTIONS.map(o => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}
                    </SelectContent>
                  </Select>
                </div>
              </CardContent>
            </Card>
          );
        })}
        {decisions.length === 0 && (
          <div className="col-span-full text-center py-20 bg-card rounded-3xl border-2 border-dashed border-card-border shadow-card">
            <Gavel className="w-12 h-12 text-[#6A7180] mx-auto mb-4" />
            <h3 className="text-[#B8BDC7] font-bold">Nenhuma decisão.</h3>
            <p className="text-[#6A7180] text-sm">O conselho ainda não se reuniu? Registre aqui as definições de produto.</p>
          </div>
        )}
      </div>

      {/* Matriz de Referência Visual */}
      <Card className="bg-card border-card-border p-6 rounded-2xl shadow-card">
        <CardHeader className="px-0 pt-0">
          <CardTitle className="text-sm font-bold text-[#6A7180] uppercase tracking-widest">Matriz de Priorização Estratégica</CardTitle>
        </CardHeader>
        <CardContent className="px-0 pb-0 grid grid-cols-2 md:grid-cols-4 gap-4">
          <div className="p-4 rounded-2xl bg-green-500/5 border border-green-500/10">
            <div className="text-[10px] font-bold text-green-500 uppercase mb-1">Priorizar</div>
            <p className="text-[9px] text-[#6A7180]">Alta evidência + Baixo esforço</p>
          </div>
          <div className="p-4 rounded-2xl bg-blue-500/5 border border-blue-500/10">
            <div className="text-[10px] font-bold text-blue-500 uppercase mb-1">Planejar</div>
            <p className="text-[9px] text-[#6A7180]">Alta evidência + Alto esforço</p>
          </div>
          <div className="p-4 rounded-2xl bg-yellow-500/5 border border-yellow-500/10">
            <div className="text-[10px] font-bold text-yellow-500 uppercase mb-1">Testar Manual</div>
            <p className="text-[9px] text-[#6A7180]">Baixa evidência + Baixo esforço</p>
          </div>
          <div className="p-4 rounded-2xl bg-red-500/5 border border-red-500/10">
            <div className="text-[10px] font-bold text-red-500 uppercase mb-1">Cortar</div>
            <p className="text-[9px] text-[#6A7180]">Baixa evidência + Alto esforço</p>
          </div>
        </CardContent>
      </Card>
    </div>
  );
}
