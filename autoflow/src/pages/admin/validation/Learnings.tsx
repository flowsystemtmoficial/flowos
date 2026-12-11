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
  Target, 
  Plus, 
  Search, 
  Filter, 
  Quote, 
  CheckCircle2, 
  ArrowRight, 
  Calendar,
  AlertCircle,
  TrendingUp,
  BrainCircuit,
  Loader2
} from "lucide-react";
import { toast } from "@/lib/notify";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { cn } from "@/lib/utils";

const TYPE_OPTIONS = [
  { value: "dor do cliente", label: "Dor do Cliente" },
  { value: "venda", label: "Venda" },
  { value: "onboarding", label: "Onboarding" },
  { value: "produto", label: "Produto" },
  { value: "preço", label: "Preço" },
  { value: "objeção", label: "Objeção" },
  { value: "mensagem", label: "Mensagem" },
  { value: "público-alvo", label: "Público-alvo" },
  { value: "canal", label: "Canal" },
];

const STRENGTH_OPTIONS = [
  { value: "fraca", label: "Fraca", color: "text-red-400" },
  { value: "média", label: "Média", color: "text-yellow-400" },
  { value: "forte", label: "Forte", color: "text-green-400" },
];

const STATUS_OPTIONS = [
  { value: "novo", label: "Novo" },
  { value: "aplicado", label: "Aplicado" },
  { value: "descartado", label: "Descartado" },
  { value: "acompanhando", label: "Acompanhando" },
];

export default function ValidationLearnings() {
  const { adminPassword } = useAdminAuth();
  const learnings = useQuery(api.validation.listLearnings, { adminPassword: adminPassword || "" });
  const leads = useQuery(api.validation.listValidationLeads, { adminPassword: adminPassword || "" });
  const createLearning = useMutation(api.validation.createLearning);

  const [isModalOpen, setIsModalOpen] = useState(false);
  const [formData, setFormData] = useState({
    title: "",
    type: "dor do cliente" as any,
    description: "",
    evidences: "",
    evidenceStrength: "média" as any,
    generatedDecision: "",
    recommendedAction: "",
    status: "novo" as any,
  });

  if (!learnings || !leads) {
    return (
      <div className="flex items-center justify-center h-[400px]">
        <Loader2 className="w-8 h-8 animate-spin text-primary" />
      </div>
    );
  }

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      await createLearning({
        adminPassword: adminPassword || "",
        ...formData
      });
      toast.success("Aprendizado registrado!");
      setIsModalOpen(false);
      resetForm();
    } catch (error) {
      toast.error("Erro ao registrar aprendizado.");
    }
  };

  const resetForm = () => {
    setFormData({
      title: "",
      type: "dor do cliente",
      description: "",
      evidences: "",
      evidenceStrength: "média",
      generatedDecision: "",
      recommendedAction: "",
      status: "novo",
    });
  };

  return (
    <div className="space-y-8 p-14">
      <div className="flex justify-between items-end">
        <div className="flex flex-col gap-2">
          <h1 className="text-3xl font-bold text-white tracking-tight flex items-center gap-3">
            <BrainCircuit className="w-8 h-8 text-primary" />
            Aprendizados Estratégicos
          </h1>
          <p className="text-[#B8BDC7]">Transforme conversas em decisões de negócio baseadas em fatos.</p>
        </div>
        <Dialog open={isModalOpen} onOpenChange={setIsModalOpen}>
          <DialogTrigger asChild>
            <Button className="bg-primary hover:brightness-110 text-white font-bold gap-2 shadow-lg shadow-primary/20">
              <Plus className="w-4 h-4" />
              Novo Aprendizado
            </Button>
          </DialogTrigger>
          <DialogContent fullscreenMobile className="bg-card border-card-border text-white max-w-2xl rounded-2xl shadow-card">
            <DialogHeader>
              <DialogTitle className="text-xl font-bold">Registrar Aprendizado Estratégico</DialogTitle>
            </DialogHeader>
            <form onSubmit={handleSubmit} className="space-y-4 py-4">
              <div className="space-y-2">
                <Label className="text-xs font-bold uppercase text-[#6A7180]">Título do Aprendizado</Label>
                <Input 
                  required
                  className="bg-background border-card-border h-11 focus:ring-primary/20" 
                  placeholder="Ex: CTs menores preferem WhatsApp à planilha"
                  value={formData.title}
                  onChange={(e) => setFormData({...formData, title: e.target.value})}
                />
              </div>

              <div className="grid grid-cols-2 gap-4">
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Tipo</Label>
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
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Força da Evidência</Label>
                  <Select value={formData.evidenceStrength} onValueChange={(val) => setFormData({...formData, evidenceStrength: val as any})}>
                    <SelectTrigger className="bg-background border-card-border h-11">
                      <SelectValue />
                    </SelectTrigger>
                    <SelectContent className="bg-card border-card-border text-white">
                      {STRENGTH_OPTIONS.map(o => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}
                    </SelectContent>
                  </Select>
                </div>
              </div>

              <div className="space-y-2">
                <Label className="text-xs font-bold uppercase text-[#6A7180]">Descrição Detalhada</Label>
                <Textarea 
                  className="bg-background border-card-border focus:ring-primary/20" 
                  placeholder="O que descobrimos?"
                  value={formData.description}
                  onChange={(e) => setFormData({...formData, description: e.target.value})}
                />
              </div>

              <div className="space-y-2">
                <Label className="text-xs font-bold uppercase text-[#6A7180]">Evidências Concretas (Fatos)</Label>
                <Textarea 
                  className="bg-background border-card-border focus:ring-primary/20" 
                  placeholder="Ex: 4 de 5 CTs mapeados hoje usam apenas WhatsApp..."
                  value={formData.evidences}
                  onChange={(e) => setFormData({...formData, evidences: e.target.value})}
                />
              </div>

              <div className="grid grid-cols-1 md:grid-cols-2 gap-4 bg-white/5 p-4 rounded-2xl border border-card-border">
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Decisão Gerada</Label>
                  <Input 
                    className="bg-background border-card-border h-11 focus:ring-primary/20" 
                    placeholder="Ex: Simplificar o cadastro inicial"
                    value={formData.generatedDecision}
                    onChange={(e) => setFormData({...formData, generatedDecision: e.target.value})}
                  />
                </div>
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Ação Recomendada</Label>
                  <Input 
                    className="bg-background border-card-border h-11 focus:ring-primary/20" 
                    placeholder="Ex: Criar fluxo via WhatsApp Bot"
                    value={formData.recommendedAction}
                    onChange={(e) => setFormData({...formData, recommendedAction: e.target.value})}
                  />
                </div>
              </div>

              <Button type="submit" className="w-full bg-primary hover:brightness-110 text-white font-bold py-6 text-lg shadow-lg shadow-primary/20">
                Salvar Aprendizado
              </Button>
            </form>
          </DialogContent>
        </Dialog>
      </div>

      <div className="columns-1 md:columns-2 lg:columns-3 gap-6 space-y-6">
        {learnings.map((learning) => (
          <Card key={learning._id} className="bg-card border-card-border rounded-2xl shadow-card break-inside-avoid hover:bg-white/5 transition-all group overflow-hidden">
            <CardHeader className="pb-2">
              <div className="flex justify-between items-start">
                <Badge variant="outline" className="text-[10px] border-card-border text-[#6A7180] uppercase bg-white/5">
                  {learning.type}
                </Badge>
                <span className={cn(
                  "text-[10px] font-bold uppercase",
                  STRENGTH_OPTIONS.find(o => o.value === learning.evidenceStrength)?.color
                )}>
                  Evidência {learning.evidenceStrength}
                </span>
              </div>
              <CardTitle className="text-base font-bold text-white mt-2 leading-tight">
                {learning.title}
              </CardTitle>
            </CardHeader>
            <CardContent className="space-y-4">
              <p className="text-xs text-[#B8BDC7] leading-relaxed">
                {learning.description}
              </p>

              {learning.evidences && (
                <div className="bg-white/5 p-3 rounded-xl border border-card-border relative">
                  <Quote className="absolute top-1 right-1 w-4 h-4 text-white/5" />
                  <div className="text-[8px] text-[#6A7180] uppercase font-bold mb-1">Evidências</div>
                  <p className="text-[10px] text-[#B8BDC7] italic leading-relaxed">
                    {learning.evidences}
                  </p>
                </div>
              )}

              <div className="space-y-2 pt-2 border-t border-card-border">
                {learning.generatedDecision && (
                  <div className="flex items-start gap-2">
                    <div className="mt-1 w-1.5 h-1.5 rounded-full bg-primary shrink-0" />
                    <div>
                      <div className="text-[8px] text-[#6A7180] uppercase font-bold">Decisão</div>
                      <p className="text-[10px] text-white font-medium">{learning.generatedDecision}</p>
                    </div>
                  </div>
                )}
                {learning.recommendedAction && (
                  <div className="flex items-start gap-2">
                    <div className="mt-1 w-1.5 h-1.5 rounded-full bg-green-500 shrink-0" />
                    <div>
                      <div className="text-[8px] text-[#6A7180] uppercase font-bold">Ação</div>
                      <p className="text-[10px] text-white font-medium">{learning.recommendedAction}</p>
                    </div>
                  </div>
                )}
              </div>

              <div className="flex items-center justify-between pt-2 border-t border-card-border">
                <div className="text-[10px] text-[#6A7180] flex items-center gap-1">
                  <Calendar className="w-3 h-3" />
                  {format(learning.createdAt, "dd/MM/yy")}
                </div>
                <Select 
                  value={learning.status} 
                  onValueChange={(val) => {}}
                >
                  <SelectTrigger className="h-7 text-[10px] bg-white/5 border-card-border w-fit">
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent className="bg-card border-card-border text-white">
                    {STATUS_OPTIONS.map(o => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}
                  </SelectContent>
                </Select>
              </div>
            </CardContent>
          </Card>
        ))}
        {learnings.length === 0 && (
          <div className="col-span-full text-center py-20 bg-card rounded-3xl border-2 border-dashed border-card-border shadow-card">
            <BrainCircuit className="w-12 h-12 text-[#6A7180] mx-auto mb-4" />
            <h3 className="text-[#B8BDC7] font-bold">Nenhum aprendizado.</h3>
            <p className="text-[#6A7180] text-sm">As conversas de hoje não geraram nenhum "estalo"? Continue validando.</p>
          </div>
        )}
      </div>
    </div>
  );
}
