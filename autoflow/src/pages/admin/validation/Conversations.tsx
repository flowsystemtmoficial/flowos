// @ts-nocheck
import React, { useState } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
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
  MessageSquare, 
  Plus, 
  Calendar, 
  User, 
  ShieldCheck, 
  HelpCircle, 
  AlertTriangle, 
  Info,
  DollarSign,
  Clock,
  Briefcase,
  Zap,
  CheckCircle2,
  XCircle,
  BarChart3,
  Search,
  ChevronRight,
  Eye,
  Quote,
  Loader2,
  Check,
  ChevronsUpDown
} from "lucide-react";
import { toast } from "@/lib/notify";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { cn } from "@/lib/utils";
import { Badge } from "@/components/ui/badge";

const CHANNEL_OPTIONS = ["WhatsApp", "áudio", "ligação", "presencial", "Instagram", "outro"];
const TYPE_OPTIONS = ["descoberta", "venda", "onboarding", "suporte", "reativação", "indicação"];
const STRENGTH_OPTIONS = [
  { value: "fraca", label: "Fraca", color: "text-red-400 bg-red-400/10 border-red-400/20" },
  { value: "média", label: "Média", color: "text-yellow-400 bg-yellow-400/10 border-yellow-400/20" },
  { value: "forte", label: "Forte", color: "text-green-400 bg-green-400/10 border-green-400/20" },
];

export default function ValidationConversations() {
  const { adminPassword } = useAdminAuth();
  const conversations = useQuery(api.validation.listConversations, { adminPassword: adminPassword || "" });
  const leads = useQuery(api.validation.listValidationLeads, { adminPassword: adminPassword || "" });
  const createConversation = useMutation(api.validation.createConversation);

  const [isModalOpen, setIsModalOpen] = useState(false);
  const [openLeadSelect, setOpenLeadSelect] = useState(false);
  const [selectedConversation, setSelectedConversation] = useState<any>(null);
  const [searchTerm, setSearchTerm] = useState("");
  const [formData, setFormData] = useState({
    leadId: "",
    notes: "",
    painsIdentified: "",
    commitmentGiven: "",
    avoidedCompliments: false,
    askedGoodQuestions: false,
    nextSteps: "",
    channel: "WhatsApp",
    type: "descoberta",
    exactQuotes: "",
    howControlsPayments: "",
    howChargesLates: "",
    lastProblemDate: "",
    timeLost: "",
    moneyStalled: "",
    triedTools: "",
    whatWorked: "",
    whatDidntWork: "",
    whoDecidesPayment: "",
    whereMoneyComesFrom: "",
    objections: "",
    fakeComplimentSignals: "",
    concreteFacts: "",
    validationStrength: "média" as any,
    strategicInterpretation: "",
    salesImpact: "",
    productImpact: "",
    talkedRealFacts: false,
    toldLastProblem: false,
    triedToResolve: false,
    lostMoney: false,
    lostTime: false,
    askedAboutPrice: false,
    askedToSeeSystem: false,
    acceptedPilot: false,
    scheduledSetup: false,
    createdAccess: false,
    sentLinkToStudents: false,
    hadRealPix: false,
    acceptedToPay: false,
    onlyComplimented: false,
  });

  if (!conversations || !leads) {
    return (
      <div className="flex items-center justify-center h-[400px]">
        <Loader2 className="w-8 h-8 animate-spin text-primary" />
      </div>
    );
  }

  const filteredConversations = conversations.filter(c => 
    c.leadName.toLowerCase().includes(searchTerm.toLowerCase()) || 
    c.notes.toLowerCase().includes(searchTerm.toLowerCase())
  );

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!formData.leadId) {
      toast.error("Selecione um lead.");
      return;
    }

    try {
      await createConversation({
        adminPassword: adminPassword || "",
        leadId: formData.leadId as any,
        ...formData,
        painsIdentified: formData.painsIdentified.split(",").map(p => p.trim()).filter(p => p),
      });
      toast.success("Conversa registrada!");
      setIsModalOpen(false);
      resetForm();
    } catch (error) {
      toast.error("Erro ao registrar conversa.");
    }
  };

  const resetForm = () => {
    setFormData({
      leadId: "",
      notes: "",
      painsIdentified: "",
      commitmentGiven: "",
      avoidedCompliments: false,
      askedGoodQuestions: false,
      nextSteps: "",
      channel: "WhatsApp",
      type: "descoberta",
      exactQuotes: "",
      howControlsPayments: "",
      howChargesLates: "",
      lastProblemDate: "",
      timeLost: "",
      moneyStalled: "",
      triedTools: "",
      whatWorked: "",
      whatDidntWork: "",
      whoDecidesPayment: "",
      whereMoneyComesFrom: "",
      objections: "",
      fakeComplimentSignals: "",
      concreteFacts: "",
      validationStrength: "média",
      strategicInterpretation: "",
      salesImpact: "",
      productImpact: "",
      talkedRealFacts: false,
      toldLastProblem: false,
      triedToResolve: false,
      lostMoney: false,
      lostTime: false,
      askedAboutPrice: false,
      askedToSeeSystem: false,
      acceptedPilot: false,
      scheduledSetup: false,
      createdAccess: false,
      sentLinkToStudents: false,
      hadRealPix: false,
      acceptedToPay: false,
      onlyComplimented: false,
    });
  };

  return (
    <div className="space-y-8 p-14">
      <div className="flex justify-between items-end">
        <div className="flex flex-col gap-2">
          <h1 className="text-3xl font-bold text-white tracking-tight">Conversas de Validação</h1>
          <p className="text-[#B8BDC7]">Aplique o Teste da Mãe e construa com base em fatos.</p>
        </div>
        <div className="flex gap-4">
          <div className="relative">
            <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#6A7180]" />
            <Input 
              placeholder="Buscar conversas..." 
              className="pl-10 bg-background border-card-border h-11 focus:ring-primary/20 w-[300px]" 
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
            />
          </div>
          <Dialog open={isModalOpen} onOpenChange={setIsModalOpen}>
            <DialogTrigger asChild>
              <Button className="bg-primary hover:brightness-110 text-white font-bold gap-2 shadow-lg shadow-primary/20">
                <Plus className="w-4 h-4" />
                Nova Conversa
              </Button>
            </DialogTrigger>
            <DialogContent fullscreenMobile className="bg-card border-card-border text-white max-w-4xl rounded-2xl shadow-card">
              <DialogHeader>
                <DialogTitle className="text-xl font-bold">Registrar Conversa Estratégica</DialogTitle>
              </DialogHeader>
              <form onSubmit={handleSubmit} className="space-y-6 py-4">
                {/* Bloco Teste da Mãe */}
                <div className="bg-primary/5 border border-primary/20 p-4 rounded-xl space-y-3">
                  <div className="flex items-center gap-2 text-primary font-bold text-sm">
                    <AlertTriangle className="w-5 h-5" />
                    Teste da Mãe (The Mom Test)
                  </div>
                  <ul className="text-xs text-[#B8BDC7] space-y-1 list-disc pl-4">
                    <li>Evite registrar opiniões genéricas ou elogios como validação.</li>
                    <li>Priorize fatos, comportamento passado e compromissos reais (tempo/dinheiro).</li>
                    <li>O cliente não sabe o que quer, ele sabe o que dói.</li>
                  </ul>
                  <div className="grid grid-cols-2 gap-4 mt-4">
                    <div className="flex items-center space-x-2">
                      <Checkbox 
                        id="avoided" 
                        checked={formData.avoidedCompliments}
                        onCheckedChange={(val) => setFormData({...formData, avoidedCompliments: !!val})}
                        className="border-primary data-[state=checked]:bg-primary"
                      />
                      <Label htmlFor="avoided" className="text-xs cursor-pointer text-[#B8BDC7]">Evitei elogios falsos</Label>
                    </div>
                    <div className="flex items-center space-x-2">
                      <Checkbox 
                        id="questions" 
                        checked={formData.askedGoodQuestions}
                        onCheckedChange={(val) => setFormData({...formData, askedGoodQuestions: !!val})}
                        className="border-primary data-[state=checked]:bg-primary"
                      />
                      <Label htmlFor="questions" className="text-xs cursor-pointer text-[#B8BDC7]">Foquei em fatos passados</Label>
                    </div>
                  </div>
                </div>

                <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
                  {/* Dados Gerais */}
                  <div className="space-y-4">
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
                              {formData.leadId
                                ? leads.find((lead) => lead._id === formData.leadId)?.name
                                : "Selecione o lead..."}
                            </span>
                            <ChevronsUpDown className="ml-2 h-4 w-4 shrink-0 opacity-50" />
                          </Button>
                        </PopoverTrigger>
                        <PopoverContent className="w-[400px] p-0 bg-card border-card-border" align="start">
                          <Command className="bg-card">
                            <CommandInput placeholder="Pesquisar lead..." className="h-11" />
                            <CommandList className="max-h-[300px] overflow-y-auto">
                              <CommandEmpty>Nenhum lead encontrado.</CommandEmpty>
                              <CommandGroup>
                                {leads.map((lead) => (
                                  <CommandItem
                                    key={lead._id}
                                    value={lead.name}
                                    onSelect={() => {
                                      setFormData({ ...formData, leadId: lead._id });
                                      setOpenLeadSelect(false);
                                    }}
                                    className="text-white hover:bg-white/5 cursor-pointer"
                                  >
                                    <Check
                                      className={cn(
                                        "mr-2 h-4 w-4",
                                        formData.leadId === lead._id ? "opacity-100" : "opacity-0"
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
                    <div className="grid grid-cols-2 gap-4">
                      <div className="space-y-2">
                        <Label className="text-xs font-bold uppercase text-[#6A7180]">Canal</Label>
                        <Select value={formData.channel} onValueChange={(val) => setFormData({...formData, channel: val})}>
                          <SelectTrigger className="bg-background border-card-border h-11">
                            <SelectValue />
                          </SelectTrigger>
                          <SelectContent className="bg-card border-card-border text-white">
                            {CHANNEL_OPTIONS.map(o => <SelectItem key={o} value={o}>{o}</SelectItem>)}
                          </SelectContent>
                        </Select>
                      </div>
                      <div className="space-y-2">
                        <Label className="text-xs font-bold uppercase text-[#6A7180]">Tipo de Conversa</Label>
                        <Select value={formData.type} onValueChange={(val) => setFormData({...formData, type: val})}>
                          <SelectTrigger className="bg-background border-card-border h-11">
                            <SelectValue />
                          </SelectTrigger>
                          <SelectContent className="bg-card border-card-border text-white">
                            {TYPE_OPTIONS.map(o => <SelectItem key={o} value={o}>{o}</SelectItem>)}
                          </SelectContent>
                        </Select>
                      </div>
                    </div>
                    <div className="space-y-2">
                      <Label className="text-xs font-bold uppercase text-[#6A7180]">Resumo da Conversa</Label>
                      <Textarea 
                        placeholder="O que aconteceu de mais importante?"
                        className="bg-background border-card-border min-h-[100px] focus:ring-primary/20"
                        value={formData.notes}
                        onChange={(e) => setFormData({...formData, notes: e.target.value})}
                      />
                    </div>
                    <div className="space-y-2">
                      <Label className="text-xs font-bold uppercase text-[#6A7180]">Frases Exatas (Quotes)</Label>
                      <Textarea 
                        placeholder="Copie aqui o que o professor falou literalmente..."
                        className="bg-background border-card-border text-xs focus:ring-primary/20"
                        value={formData.exactQuotes}
                        onChange={(e) => setFormData({...formData, exactQuotes: e.target.value})}
                      />
                    </div>
                  </div>

                  {/* Diagnóstico de Dor & Operação */}
                  <div className="space-y-4">
                    <div className="grid grid-cols-2 gap-4">
                      <div className="space-y-2">
                        <Label className="text-xs font-bold uppercase text-[#6A7180]">Como controla hoje?</Label>
                        <Input 
                          className="bg-background border-card-border h-11 focus:ring-primary/20 text-xs" 
                          value={formData.howControlsPayments}
                          onChange={(e) => setFormData({...formData, howControlsPayments: e.target.value})}
                        />
                      </div>
                      <div className="space-y-2">
                        <Label className="text-xs font-bold uppercase text-[#6A7180]">Como cobra hoje?</Label>
                        <Input 
                          className="bg-background border-card-border h-11 focus:ring-primary/20 text-xs" 
                          value={formData.howChargesLates}
                          onChange={(e) => setFormData({...formData, howChargesLates: e.target.value})}
                        />
                      </div>
                    </div>
                    <div className="grid grid-cols-2 gap-4">
                      <div className="space-y-2">
                        <Label className="text-xs font-bold uppercase text-[#6A7180]">Tempo perdido (estimado)</Label>
                        <Input 
                          placeholder="Ex: 2h/dia"
                          className="bg-background border-card-border h-11 focus:ring-primary/20 text-xs" 
                          value={formData.timeLost}
                          onChange={(e) => setFormData({...formData, timeLost: e.target.value})}
                        />
                      </div>
                      <div className="space-y-2">
                        <Label className="text-xs font-bold uppercase text-[#6A7180]">Dinheiro parado/perdido</Label>
                        <Input 
                          placeholder="Ex: R$ 2.000,00"
                          className="bg-background border-card-border h-11 focus:ring-primary/20 text-xs" 
                          value={formData.moneyStalled}
                          onChange={(e) => setFormData({...formData, moneyStalled: e.target.value})}
                        />
                      </div>
                    </div>
                    <div className="space-y-2">
                      <Label className="text-xs font-bold uppercase text-[#6A7180]">Dores identificadas (vírgulas)</Label>
                      <Input 
                        placeholder="Inadimplência, Falta de tempo..."
                        className="bg-background border-card-border h-11 focus:ring-primary/20 text-xs"
                        value={formData.painsIdentified}
                        onChange={(e) => setFormData({...formData, painsIdentified: e.target.value})}
                      />
                    </div>
                    <div className="space-y-2">
                      <Label className="text-xs font-bold uppercase text-[#6A7180]">Compromisso Assumido</Label>
                      <Input 
                        placeholder="O que o lead aceitou fazer?"
                        className="bg-background border-card-border h-11 focus:ring-primary/20 text-xs"
                        value={formData.commitmentGiven}
                        onChange={(e) => setFormData({...formData, commitmentGiven: e.target.value})}
                      />
                    </div>
                  </div>
                </div>

                {/* Checklist de Validação */}
                <div className="bg-white/5 p-6 rounded-2xl border border-card-border">
                  <div className="text-sm font-bold text-white mb-4 flex items-center gap-2">
                    <CheckCircle2 className="w-4 h-4 text-green-500" />
                    Checklist de Fatos & Compromisso
                  </div>
                  <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 gap-y-3 gap-x-6">
                    <CheckItem label="Falou de fatos reais?" value={formData.talkedRealFacts} onChange={(v) => setFormData({...formData, talkedRealFacts: v})} />
                    <CheckItem label="Contou última dor?" value={formData.toldLastProblem} onChange={(v) => setFormData({...formData, toldLastProblem: v})} />
                    <CheckItem label="Já tentou resolver?" value={formData.triedToResolve} onChange={(v) => setFormData({...formData, triedToResolve: v})} />
                    <CheckItem label="Perdeu dinheiro?" value={formData.lostMoney} onChange={(v) => setFormData({...formData, lostMoney: v})} />
                    <CheckItem label="Perdeu tempo?" value={formData.lostTime} onChange={(v) => setFormData({...formData, lostTime: v})} />
                    <CheckItem label="Perguntou preço?" value={formData.askedAboutPrice} onChange={(v) => setFormData({...formData, askedAboutPrice: v})} />
                    <CheckItem label="Pediu para ver sistema?" value={formData.askedToSeeSystem} onChange={(v) => setFormData({...formData, askedToSeeSystem: v})} />
                    <CheckItem label="Aceitou piloto?" value={formData.acceptedPilot} onChange={(v) => setFormData({...formData, acceptedPilot: v})} />
                    <CheckItem label="Criou acesso?" value={formData.createdAccess} onChange={(v) => setFormData({...formData, createdAccess: v})} />
                    <CheckItem label="Apenas elogiou?" value={formData.onlyComplimented} onChange={(v) => setFormData({...formData, onlyComplimented: v})} />
                    <CheckItem label="Aceitou pagar?" value={formData.acceptedToPay} onChange={(v) => setFormData({...formData, acceptedToPay: v})} />
                  </div>
                </div>

                <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
                  <div className="space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Força da Validação</Label>
                    <Select value={formData.validationStrength} onValueChange={(val) => setFormData({...formData, validationStrength: val as any})}>
                      <SelectTrigger className="bg-background border-card-border h-11">
                        <SelectValue />
                      </SelectTrigger>
                      <SelectContent className="bg-card border-card-border text-white">
                        {STRENGTH_OPTIONS.map(o => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}
                      </SelectContent>
                    </Select>
                  </div>
                  <div className="md:col-span-2 space-y-2">
                    <Label className="text-xs font-bold uppercase text-[#6A7180]">Interpretação Estratégica</Label>
                    <Input 
                      placeholder="O que isso significa para o negócio?"
                      className="bg-background border-card-border h-11 focus:ring-primary/20"
                      value={formData.strategicInterpretation}
                      onChange={(e) => setFormData({...formData, strategicInterpretation: e.target.value})}
                    />
                  </div>
                </div>

                <Button type="submit" className="w-full bg-primary hover:brightness-110 text-white font-bold py-6 text-lg shadow-lg shadow-primary/20">
                  Finalizar Registro de Conversa
                </Button>
              </form>
            </DialogContent>
          </Dialog>
        </div>
      </div>

      {/* Detail Modal */}
      <Dialog open={!!selectedConversation} onOpenChange={(open) => !open && setSelectedConversation(null)}>
        <DialogContent fullscreenMobile className="bg-card border-card-border text-white max-w-3xl rounded-2xl shadow-card">
          {selectedConversation && (
            <div className="space-y-6 py-4">
              <DialogHeader>
                <div className="flex justify-between items-start">
                  <div>
                    <DialogTitle className="font-display text-2xl font-medium text-foreground">{selectedConversation.leadName}</DialogTitle>
                    <div className="text-sm text-[#B8BDC7] flex items-center gap-2 mt-1">
                      <Calendar className="w-4 h-4" />
                      {format(selectedConversation.date, "dd 'de' MMMM, yyyy", { locale: ptBR })}
                      <Badge variant="outline" className="ml-2 capitalize border-card-border text-[#B8BDC7]">{selectedConversation.type}</Badge>
                    </div>
                  </div>
                  <Badge className={cn(
                    "text-xs px-3 py-1",
                    STRENGTH_OPTIONS.find(o => o.value === selectedConversation.validationStrength)?.color
                  )}>
                    Validação {selectedConversation.validationStrength}
                  </Badge>
                </div>
              </DialogHeader>

              <div className="grid grid-cols-1 md:grid-cols-2 gap-8">
                <div className="space-y-6">
                  <div>
                    <h4 className="text-xs font-bold text-[#6A7180] uppercase mb-3 flex items-center gap-2">
                      <Info className="w-4 h-4" /> Resumo
                    </h4>
                    <p className="text-[#B8BDC7] leading-relaxed italic text-sm">"{selectedConversation.notes}"</p>
                  </div>
                  {selectedConversation.exactQuotes && (
                    <div className="bg-white/5 p-4 rounded-xl border border-card-border relative">
                      <Quote className="absolute top-2 right-2 w-8 h-8 text-white/5" />
                      <h4 className="text-[10px] font-bold text-[#6A7180] uppercase mb-2">Frases Exatas</h4>
                      <p className="text-xs text-[#B8BDC7] italic">"{selectedConversation.exactQuotes}"</p>
                    </div>
                  )}
                  <div>
                    <h4 className="text-xs font-bold text-[#6A7180] uppercase mb-3">Checklist do Fato</h4>
                    <div className="grid grid-cols-2 gap-2">
                      <CheckDisplay label="Fatos Reais" active={selectedConversation.talkedRealFacts} />
                      <CheckDisplay label="Contou Dor" active={selectedConversation.toldLastProblem} />
                      <CheckDisplay label="Tentou Resolver" active={selectedConversation.triedToResolve} />
                      <CheckDisplay label="Perdeu Dinheiro" active={selectedConversation.lostMoney} />
                      <CheckDisplay label="Perdeu Tempo" active={selectedConversation.lostTime} />
                      <CheckDisplay label="Aceitou Piloto" active={selectedConversation.acceptedPilot} />
                    </div>
                  </div>
                </div>

                <div className="space-y-6">
                  <div className="bg-white/5 p-4 rounded-xl border border-card-border space-y-4">
                    <h4 className="text-xs font-bold text-[#6A7180] uppercase">Diagnóstico Operacional</h4>
                    <div className="space-y-3">
                      <DataRow label="Controle" value={selectedConversation.howControlsPayments} />
                      <DataRow label="Cobrança" value={selectedConversation.howChargesLates} />
                      <DataRow label="Tempo Perdido" value={selectedConversation.timeLost} />
                      <DataRow label="Dinheiro Parado" value={selectedConversation.moneyStalled} />
                    </div>
                  </div>
                  <div>
                    <h4 className="text-xs font-bold text-[#6A7180] uppercase mb-3">Estratégia & Impacto</h4>
                    <div className="space-y-3">
                      <div className="p-3 rounded-lg bg-blue-500/5 border border-blue-500/10">
                        <div className="text-[10px] font-bold text-blue-500 uppercase">Interpretação</div>
                        <p className="text-xs text-[#B8BDC7] mt-1">{selectedConversation.strategicInterpretation || "Nenhuma interpretação registrada."}</p>
                      </div>
                      <div className="p-3 rounded-lg bg-primary/5 border border-primary/10">
                        <div className="text-[10px] font-bold text-primary uppercase">Compromisso</div>
                        <p className="text-xs text-[#B8BDC7] mt-1">{selectedConversation.commitmentGiven || "Nenhum compromisso."}</p>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          )}
        </DialogContent>
      </Dialog>

      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        {filteredConversations.map((conv) => (
          <Card key={conv._id} className="bg-card border-card-border rounded-2xl shadow-card hover:bg-white/5 transition-all group relative overflow-hidden">
            <div className={cn(
              "absolute top-0 right-0 w-24 h-24 -mr-8 -mt-8 rotate-45 flex items-end justify-center pb-2 opacity-20",
              conv.validationStrength === 'forte' ? 'bg-green-500' : conv.validationStrength === 'média' ? 'bg-yellow-500' : 'bg-red-500'
            )}>
              <span className="text-[8px] font-bold uppercase text-white tracking-tighter">Validação</span>
            </div>

            <CardHeader className="pb-2">
              <div className="flex justify-between items-start">
                <div className="flex items-center gap-2">
                  <div className="w-10 h-10 rounded-xl bg-white/5 flex items-center justify-center text-primary group-hover:scale-110 transition-transform">
                    {conv.channel === 'WhatsApp' ? <MessageSquare className="w-5 h-5" /> : <User className="w-5 h-5" />}
                  </div>
                  <div>
                    <CardTitle className="text-sm font-bold text-white">{conv.leadName}</CardTitle>
                    <div className="text-[10px] text-[#6A7180] flex items-center gap-1">
                      <Calendar className="w-3 h-3" />
                      {format(conv.date, "dd 'de' MMM, yyyy", { locale: ptBR })}
                      <span className="mx-1">•</span>
                      <span className="capitalize">{conv.type}</span>
                    </div>
                  </div>
                </div>
              </div>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="relative">
                <p className="text-sm text-[#B8BDC7] line-clamp-3 leading-relaxed italic">
                  "{conv.notes}"
                </p>
              </div>
              
              <div className="flex flex-wrap gap-1">
                {conv.painsIdentified.slice(0, 3).map((pain, i) => (
                  <Badge key={i} variant="outline" className="text-[9px] border-card-border text-[#6A7180] uppercase bg-white/5">
                    {pain}
                  </Badge>
                ))}
                {conv.painsIdentified.length > 3 && (
                  <Badge variant="outline" className="text-[9px] border-card-border text-[#6A7180] bg-white/5">
                    +{conv.painsIdentified.length - 3}
                  </Badge>
                )}
              </div>

              <div className="grid grid-cols-2 gap-2">
                <div className="p-2 rounded-xl bg-white/5 border border-card-border flex items-center gap-2">
                  <DollarSign className="w-3 h-3 text-green-500" />
                  <span className="text-[10px] text-[#B8BDC7] truncate">{conv.moneyStalled || "R$ 0"}</span>
                </div>
                <div className="p-2 rounded-xl bg-white/5 border border-card-border flex items-center gap-2">
                  <Clock className="w-3 h-3 text-blue-500" />
                  <span className="text-[10px] text-[#B8BDC7] truncate">{conv.timeLost || "0h"}</span>
                </div>
              </div>

              <div className="flex items-center justify-between pt-2 border-t border-card-border">
                <div className="flex gap-1">
                  {conv.avoidedCompliments && <ShieldCheck className="w-3.5 h-3.5 text-primary" title="The Mom Test: OK" />}
                  {conv.hadRealPix && <Target className="w-3.5 h-3.5 text-green-500" title="Pix Real!" />}
                  {conv.lostMoney && <DollarSign className="w-3.5 h-3.5 text-red-500" title="Perdeu Dinheiro" />}
                </div>
                <Button 
                  onClick={() => setSelectedConversation(conv)}
                  variant="ghost" 
                  size="sm" 
                  className="h-7 text-[10px] text-[#6A7180] hover:text-white hover:bg-white/10"
                >
                  <Eye className="w-3 h-3 mr-1" /> Ver Tudo
                </Button>
              </div>
            </CardContent>
          </Card>
        ))}
        {filteredConversations.length === 0 && (
          <div className="col-span-full text-center py-20 bg-card rounded-3xl border-2 border-dashed border-card-border shadow-card">
            <MessageSquare className="w-12 h-12 text-[#6A7180] mx-auto mb-4" />
            <h3 className="text-[#B8BDC7] font-bold">Nenhuma conversa encontrada.</h3>
            <p className="text-[#6A7180] text-sm">Comece a validar seu produto conversando com o mercado.</p>
          </div>
        )}
      </div>
    </div>
  );
}

function CheckItem({ label, value, onChange }: { label: string, value: boolean, onChange: (v: boolean) => void }) {
  return (
    <div className="flex items-center space-x-2">
      <Checkbox 
        id={label} 
        checked={value}
        onCheckedChange={(val) => onChange(!!val)}
        className="border-card-border data-[state=checked]:bg-green-600 data-[state=checked]:border-green-600"
      />
      <Label htmlFor={label} className="text-[11px] cursor-pointer text-[#B8BDC7] leading-none">{label}</Label>
    </div>
  );
}

function CheckDisplay({ label, active }: { label: string, active?: boolean }) {
  return (
    <div className={cn(
      "flex items-center gap-2 px-2 py-1.5 rounded-lg text-[10px] border",
      active ? "bg-green-500/10 border-green-500/20 text-green-400" : "bg-white/5 border-card-border text-[#6A7180]"
    )}>
      {active ? <CheckCircle2 className="w-3 h-3" /> : <XCircle className="w-3 h-3" />}
      {label}
    </div>
  );
}

function DataRow({ label, value }: { label: string, value?: string }) {
  return (
    <div className="flex justify-between items-center text-[11px]">
      <span className="text-[#6A7180]">{label}:</span>
      <span className="text-[#B8BDC7] font-medium">{value || "-"}</span>
    </div>
  );
}
