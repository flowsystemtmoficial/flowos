import React from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { 
  Users, 
  MessageSquare, 
  Flame, 
  Plane, 
  Key, 
  Link, 
  UserPlus, 
  CreditCard,
  Target,
  ChevronRight,
  AlertCircle,
  Lightbulb,
  TrendingUp,
  Loader2
} from "lucide-react";
import { cn } from "@/lib/utils";
import { 
  BarChart, 
  Bar, 
  XAxis, 
  YAxis, 
  CartesianGrid, 
  Tooltip, 
  ResponsiveContainer,
  Cell
} from "recharts";

export default function ValidationDashboard() {
  const { adminPassword } = useAdminAuth();
  const validationData = useQuery(api.validation.getValidationMetrics, { adminPassword: adminPassword || "" });
  const leads = useQuery(api.validation.listValidationLeads, { adminPassword: adminPassword || "" });

  if (!validationData || !leads) {
    return (
      <div className="flex items-center justify-center h-[400px]">
        <Loader2 className="w-8 h-8 animate-spin text-primary" />
      </div>
    );
  }

  const { metrics, funnel } = validationData;

  const cards = [
    { title: "CTs Mapeados", value: metrics.totalMapeados, icon: Users, color: "text-blue-400" },
    { title: "Conversas", value: metrics.conversasRealizadas, icon: MessageSquare, color: "text-purple-400" },
    { title: "Dor Forte", value: metrics.dorForte, icon: Flame, color: "text-red-400" },
    { title: "Em Piloto", value: metrics.emPiloto, icon: Plane, color: "text-primary" },
    { title: "Pix Real", value: metrics.pixReal, icon: Target, color: "text-yellow-400" },
  ];

  const pendingSteps = leads.filter(l => (l.validationLevel || 0) < 10).slice(0, 5);

  return (
    <div className="space-y-8 p-14">
      <div className="flex flex-col gap-2">
        <h1 className="text-3xl font-bold text-white tracking-tight">Dashboard de Validação</h1>
        <p className="text-[#B8BDC7]">Acompanhe a evolução do produto com base em fatos e compromissos reais.</p>
      </div>

      {/* Main Cards */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-5 gap-4">
        {cards.map((card, i) => (
          <Card key={i} className="bg-card border-card-border rounded-2xl shadow-card transition-all hover:bg-white/5">
            <CardHeader className="pb-2">
              <CardTitle className="text-[#B8BDC7] text-xs font-bold uppercase tracking-wider flex items-center justify-between">
                {card.title}
                <card.icon className={`h-4 w-4 ${card.color}`} />
              </CardTitle>
            </CardHeader>
            <CardContent>
              <div className="text-3xl font-bold text-white tracking-tight">{card.value}</div>
            </CardContent>
          </Card>
        ))}
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        {/* Funnel Chart */}
        <Card className="lg:col-span-2 bg-card border-card-border rounded-2xl shadow-card">
          <CardHeader>
            <CardTitle className="text-white text-sm font-bold flex items-center gap-2">
              <TrendingUp className="w-4 h-4 text-primary" />
              Funil de Validação (The Mom Test)
            </CardTitle>
          </CardHeader>
          <CardContent>
            <div className="h-[400px] w-full pt-4">
              <ResponsiveContainer width="100%" height="100%">
                <BarChart
                  data={funnel}
                  layout="vertical"
                  margin={{ top: 5, right: 30, left: 100, bottom: 5 }}
                >
                  <CartesianGrid strokeDasharray="3 3" stroke="#1e293b" horizontal={false} />
                  <XAxis type="number" hide />
                  <YAxis 
                    dataKey="label" 
                    type="category" 
                    tick={{ fill: '#B8BDC7', fontSize: 11 }}
                    width={150}
                  />
                  <Tooltip 
                    cursor={{ fill: '#ffffff05' }}
                    contentStyle={{ backgroundColor: '#0F0F0F', border: '1px solid #1e293b', borderRadius: '12px', fontSize: '12px' }}
                  />
                  <Bar dataKey="count" radius={[0, 6, 6, 0]}>
                    {funnel.map((entry, index) => (
                      <Cell key={`cell-${index}`} fill={`rgba(201, 168, 76, ${1 - index * 0.08})`} />
                    ))}
                  </Bar>
                </BarChart>
              </ResponsiveContainer>
            </div>
          </CardContent>
        </Card>

        {/* Next Steps / Pending */}
        <div className="space-y-6">
          <Card className="bg-card border-card-border rounded-2xl shadow-card">
            <CardHeader>
              <CardTitle className="text-white text-sm font-bold flex items-center gap-2">
                <ChevronRight className="w-4 h-4 text-primary" />
                Próximos Passos
              </CardTitle>
            </CardHeader>
            <CardContent className="space-y-3">
              {pendingSteps.length > 0 ? (
                pendingSteps.map((lead) => (
                  <div key={lead._id} className="p-4 rounded-xl bg-background border border-card-border hover:bg-white/5 transition-all cursor-pointer">
                    <div className="font-bold text-white text-sm">{lead.name}</div>
                    <div className="text-[11px] text-[#B8BDC7] mt-1">
                      Lv {lead.validationLevel || 1} → <span className="text-primary font-medium">{getLevelLabel((lead.validationLevel || 1) + 1)}</span>
                    </div>
                  </div>
                ))
              ) : (
                <div className="text-sm text-slate-500 italic p-4">Nenhum passo pendente.</div>
              )}
            </CardContent>
          </Card>

          <Card className="bg-card border-card-border rounded-2xl shadow-card">
            <CardHeader>
              <CardTitle className="text-white text-sm font-bold flex items-center gap-2">
                <AlertCircle className="w-4 h-4 text-red-500" />
                Ações Críticas
              </CardTitle>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="p-4 rounded-xl bg-red-500/5 border border-red-500/10">
                <p className="text-xs text-red-400/80 leading-relaxed">
                  3 pilotos estão sem avanço há mais de 48 horas. Verifique a página de Pilotos.
                </p>
              </div>
            </CardContent>
          </Card>
        </div>
      </div>
    </div>
  );
}

function getLevelLabel(level: number) {
  const labels: Record<number, string> = {
    1: "Respondeu mensagem",
    2: "Explicou a dor",
    3: "Pediu para ver o sistema",
    4: "Aceitou piloto",
    5: "Criou acesso",
    6: "Configurou CT",
    7: "Mandou link para alunos",
    8: "Alunos se cadastraram",
    9: "Pix real aconteceu",
    10: "Aceitou pagar mensalidade",
  };
  return labels[level] || `Nível ${level}`;
}
