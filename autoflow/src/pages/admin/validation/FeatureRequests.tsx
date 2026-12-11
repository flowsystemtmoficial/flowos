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
  Lightbulb, 
  Plus, 
  MessageSquare, 
  AlertTriangle, 
  Info, 
  Target, 
  Zap, 
  Clock, 
  DollarSign, 
  Search,
  ChevronRight,
  Gavel,
  Quote,
  Loader2
} from "lucide-react";
import { toast } from "@/lib/notify";
import { cn } from "@/lib/utils";

const CATEGORY_OPTIONS = ["financeiro", "cobrança", "aluno", "plano/turma", "presença", "graduação", "evento", "relatório", "WhatsApp", "desconto", "onboarding", "outro"];
const URGENCY_OPTIONS = ["baixa", "média", "alta"];
const FREQUENCY_OPTIONS = ["pedido único", "pedido repetido", "recorrente"];
const DECISION_OPTIONS = ["essencial agora", "validar manualmente antes", "versão 2", "cortar por enquanto"];
const STATUS_OPTIONS = ["novo", "analisando", "validando manualmente", "aprovado", "recusado", "futuro"];

export default function ValidationFeatureRequests() {
  const { adminPassword } = useAdminAuth();
  const requests = useQuery(api.validation.listFeatureRequests, { adminPassword: adminPassword || "" });
  const leads = useQuery(api.validation.listValidationLeads, { adminPassword: adminPassword || "" });
  const conversations = useQuery(api.validation.listConversations, { adminPassword: adminPassword || "" });
  const createRequest = useMutation(api.validation.createFeatureRequest);
  const updateRequest = useMutation(api.validation.updateFeatureRequest);

  const [isModalOpen, setIsModalOpen] = useState(false);
  const [selectedRequest, setSelectedRequest] = useState<any>(null);
  const [formData, setFormData] = useState({
    leadId: "" as any,
    conversationId: "" as any,
    featureName: "",
    exactQuotes: "",
    category: "financeiro" as any,
    motivation: "",
    realProblem: "",
    howDoesToday: "",
    preventsPurchase: false,
    preventsUse: false,
    savesTime: false,
    recoversMoney: false,
    urgency: "baixa" as any,
    frequency: "pedido único" as any,
    decision: "validar manualmente antes" as any,
    decisionJustification: "",
    status: "novo" as any,
  });

  if (!requests || !leads || !conversations) {
    return (
      <div className="flex items-center justify-center h-[400px]">
        <Loader2 className="w-8 h-8 animate-spin text-primary" />
      </div>
    );
  }

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!formData.leadId) {
      toast.error("Selecione um lead.");
      return;
    }
    try {
      await createRequest({
        adminPassword: adminPassword || "",
        ...formData
      });
      toast.success("Pedido registrado!");
      setIsModalOpen(false);
      resetForm();
    } catch (error) {
      toast.error("Erro ao registrar pedido.");
    }
  };

  const resetForm = () => {
    setFormData({
      leadId: "" as any,
      conversationId: "" as any,
      featureName: "",
      exactQuotes: "",
      category: "financeiro",
      motivation: "",
      realProblem: "",
      howDoesToday: "",
      preventsPurchase: false,
      preventsUse: false,
      savesTime: false,
      recoversMoney: false,
      urgency: "baixa",
      frequency: "pedido único",
      decision: "validar manualmente antes",
      decisionJustification: "",
      status: "novo",
    });
  };

  return (
    <div className="space-y-8 p-14">
      <div className="flex justify-between items-end">
        <div className="flex flex-col gap-2">
          <h1 className="text-3xl font-bold text-white tracking-tight flex items-center gap-3">
            <Lightbulb className="w-8 h-8 text-yellow-500" />
            Pedidos de Funcionalidade
          </h1>
          <p className="text-[#B8BDC7]">Entenda o problema real antes de escrever código.</p>
        </div>
        <Dialog open={isModalOpen} onOpenChange={setIsModalOpen}>
          <DialogTrigger asChild>
            <Button className="bg-yellow-600 hover:bg-yellow-700 text-white font-bold gap-2 shadow-lg shadow-yellow-600/20">
              <Plus className="w-4 h-4" />
              Novo Pedido
            </Button>
          </DialogTrigger>
          <DialogContent fullscreenMobile className="bg-card border-card-border text-white max-w-4xl rounded-2xl shadow-card">
            <DialogHeader>
              <DialogTitle className="text-xl font-bold">Registrar Pedido de Funcionalidade</DialogTitle>
            </DialogHeader>
            <form onSubmit={handleSubmit} className="space-y-6 py-4">
              <div className="bg-yellow-500/5 border border-yellow-500/20 p-4 rounded-xl flex items-start gap-3">
                <AlertTriangle className="w-5 h-5 text-yellow-500 shrink-0 mt-0.5" />
                <p className="text-xs text-[#B8BDC7]">
                  <span className="font-bold">Atenção:</span> Pedido de funcionalidade não é ordem. Primeiro descubra a motivação por trás do pedido e o problema real que ele resolveria.
                </p>
              </div>

              <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                <div className="space-y-4">
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">CT / Lead</Label>
                    <Select value={formData.leadId} onValueChange={(val) => setFormData({...formData, leadId: val as any})}>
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
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Funcionalidade Pedida</Label>
                    <Input 
                      className="bg-background border-card-border h-11 focus:ring-primary/20" 
                      placeholder="Ex: Relatório de inadimplência em PDF"
                      value={formData.featureName}
                      onChange={(e) => setFormData({...formData, featureName: e.target.value})}
                    />
                  </div>
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Frase Exata do Professor</Label>
                    <Textarea 
                      className="bg-background border-card-border text-xs italic focus:ring-primary/20" 
                      placeholder="Ex: 'Eu precisava de um jeito de imprimir quem não pagou...'"
                      value={formData.exactQuotes}
                      onChange={(e) => setFormData({...formData, exactQuotes: e.target.value})}
                    />
                  </div>
                  <div className="grid grid-cols-2 gap-4">
                    <div className="space-y-2">
                      <Label className="text-xs font-bold uppercase text-[#6A7180]">Categoria</Label>
                      <Select value={formData.category} onValueChange={(val) => setFormData({...formData, category: val as any})}>
                        <SelectTrigger className="bg-background border-card-border h-11">
                          <SelectValue />
                        </SelectTrigger>
                        <SelectContent className="bg-card border-card-border text-white">
                          {CATEGORY_OPTIONS.map(o => <SelectItem key={o} value={o} className="capitalize">{o}</SelectItem>)}
                        </SelectContent>
                      </Select>
                    </div>
                    <div className="space-y-2">
                      <Label className="text-xs font-bold uppercase text-[#6A7180]">Urgência</Label>
                      <Select value={formData.urgency} onValueChange={(val) => setFormData({...formData, urgency: val as any})}>
                        <SelectTrigger className="bg-background border-card-border h-11">
                          <SelectValue />
                        </SelectTrigger>
                        <SelectContent className="bg-card border-card-border text-white">
                          {URGENCY_OPTIONS.map(o => <SelectItem key={o} value={o} className="capitalize">{o}</SelectItem>)}
                        </SelectContent>
                      </Select>
                    </div>
                  </div>
                </div>

                <div className="space-y-4">
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Motivação Real (Por que ele quer isso?)</Label>
                    <Textarea 
                      className="bg-background border-card-border h-[80px] focus:ring-primary/20" 
                      placeholder="Ex: Ele quer mostrar para o sócio quem está devendo sem dar acesso ao sistema."
                      value={formData.motivation}
                      onChange={(e) => setFormData({...formData, motivation: e.target.value})}
                    />
                  </div>
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Como faz hoje sem isso?</Label>
                    <Textarea 
                      className="bg-background border-card-border h-[80px] focus:ring-primary/20" 
                      placeholder="Ex: Ele tira print da tela e manda no WhatsApp."
                      value={formData.howDoesToday}
                      onChange={(e) => setFormData({...formData, howDoesToday: e.target.value})}
                    />
                  </div>
                  <div className="grid grid-cols-2 gap-4 pt-2">
                    <CheckItem label="Impede compra?" checked={formData.preventsPurchase} onToggle={() => setFormData({...formData, preventsPurchase: !formData.preventsPurchase})} />
                    <CheckItem label="Impede uso?" checked={formData.preventsUse} onToggle={() => setFormData({...formData, preventsUse: !formData.preventsUse})} />
                    <CheckItem label="Economiza tempo?" checked={formData.savesTime} onToggle={() => setFormData({...formData, savesTime: !formData.savesTime})} />
                    <CheckItem label="Recupera dinheiro?" checked={formData.recoversMoney} onToggle={() => setFormData({...formData, recoversMoney: !formData.recoversMoney})} />
                  </div>
                </div>
              </div>

              <div className="bg-white/5 p-6 rounded-2xl border border-card-border grid grid-cols-1 md:grid-cols-2 gap-6">
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Decisão Inicial</Label>
                  <Select value={formData.decision} onValueChange={(val) => setFormData({...formData, decision: val as any})}>
                    <SelectTrigger className="bg-background border-card-border h-11">
                      <SelectValue />
                    </SelectTrigger>
                    <SelectContent className="bg-card border-card-border text-white">
                      {DECISION_OPTIONS.map(o => <SelectItem key={o} value={o}>{o}</SelectItem>)}
                    </SelectContent>
                  </Select>
                </div>
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Justificativa da Decisão</Label>
                  <Input 
                    className="bg-background border-card-border h-11 focus:ring-primary/20" 
                    placeholder="Por que essa decisão?"
                    value={formData.decisionJustification}
                    onChange={(e) => setFormData({...formData, decisionJustification: e.target.value})}
                  />
                </div>
              </div>

              <Button type="submit" className="w-full bg-yellow-600 hover:bg-yellow-700 text-white font-bold py-6 text-lg shadow-lg shadow-yellow-600/20">
                Registrar Pedido de Funcionalidade
              </Button>
            </form>
          </DialogContent>
        </Dialog>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        {requests.map((req) => (
          <Card key={req._id} className="bg-card border-card-border rounded-2xl shadow-card transition-all hover:bg-white/5 group overflow-hidden">
            <CardHeader className="pb-2">
              <div className="flex justify-between items-start">
                <div className="flex items-center gap-2">
                  <div className="w-10 h-10 rounded-xl bg-white/5 flex items-center justify-center text-yellow-500 group-hover:scale-110 transition-transform">
                    <Lightbulb className="w-5 h-5" />
                  </div>
                  <div>
                    <CardTitle className="text-sm font-bold text-white line-clamp-1">{req.featureName}</CardTitle>
                    <div className="text-[10px] text-[#6A7180] flex items-center gap-1">
                      <User className="w-3 h-3" />
                      {req.leadName}
                    </div>
                  </div>
                </div>
                <Badge variant="outline" className="text-[9px] border-card-border text-[#6A7180] uppercase">
                  {req.category}
                </Badge>
              </div>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="bg-white/5 p-3 rounded-xl border border-card-border relative">
                <Quote className="absolute top-1 right-1 w-4 h-4 text-white/5" />
                <p className="text-xs text-[#B8BDC7] italic line-clamp-2 leading-relaxed">
                  "{req.exactQuotes}"
                </p>
              </div>

              <div className="grid grid-cols-2 gap-2">
                <div className="p-2 rounded-xl bg-white/5 border border-card-border">
                  <div className="text-[8px] text-[#6A7180] uppercase font-bold mb-1">Urgência</div>
                  <Badge className={cn(
                    "text-[10px] w-full justify-center",
                    req.urgency === 'alta' ? 'bg-red-500/10 text-red-400' : req.urgency === 'média' ? 'bg-yellow-500/10 text-yellow-400' : 'bg-blue-500/10 text-blue-400'
                  )}>
                    {req.urgency}
                  </Badge>
                </div>
                <div className="p-2 rounded-xl bg-white/5 border border-card-border">
                  <div className="text-[8px] text-[#6A7180] uppercase font-bold mb-1">Decisão</div>
                  <div className="text-[10px] text-[#B8BDC7] font-medium truncate">{req.decision}</div>
                </div>
              </div>

              <div className="flex items-center justify-between pt-2 border-t border-card-border">
                <div className="flex gap-1">
                  {req.preventsPurchase && <DollarSign className="w-3.5 h-3.5 text-red-500" title="Impede Compra" />}
                  {req.savesTime && <Clock className="w-3.5 h-3.5 text-blue-500" title="Economiza Tempo" />}
                  {req.recoversMoney && <Zap className="w-3.5 h-3.5 text-yellow-500" title="Recupera Dinheiro" />}
                </div>
                <Select 
                  value={req.status} 
                  onValueChange={(val) => updateRequest({ adminPassword: adminPassword || "", id: req._id, status: val as any })}
                >
                  <SelectTrigger className="h-7 text-[10px] bg-white/5 border-card-border w-fit">
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent className="bg-card border-card-border text-white">
                    {STATUS_OPTIONS.map(o => <SelectItem key={o} value={o} className="capitalize">{o}</SelectItem>)}
                  </SelectContent>
                </Select>
              </div>
            </CardContent>
          </Card>
        ))}
        {requests.length === 0 && (
          <div className="col-span-full text-center py-20 bg-card rounded-3xl border-2 border-dashed border-card-border shadow-card">
            <Lightbulb className="w-12 h-12 text-[#6A7180] mx-auto mb-4" />
            <h3 className="text-[#B8BDC7] font-bold">Nenhum pedido registrado.</h3>
            <p className="text-[#6A7180] text-sm">Os leads ainda não pediram funcionalidades? Continue validando.</p>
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
