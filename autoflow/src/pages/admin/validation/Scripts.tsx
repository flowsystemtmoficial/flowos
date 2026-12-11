import React, { useState } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { 
  FileText, 
  MessageSquare, 
  Copy, 
  CheckCircle2, 
  Search, 
  HelpCircle, 
  DollarSign, 
  Users, 
  Clock, 
  Zap, 
  Settings, 
  Target,
  ArrowRight
} from "lucide-react";
import { toast } from "@/lib/notify";
import { cn } from "@/lib/utils";

const QUESTION_BLOCKS = [
  {
    id: "A",
    title: "Controle Financeiro",
    icon: DollarSign,
    color: "text-green-500",
    questions: [
      "Hoje você controla mensalidade por onde?",
      "Quem anota quando o aluno paga?",
      "Como você sabe quem está em dia e quem está atrasado?",
      "Quando foi a última vez que você teve dúvida se alguém pagou?",
      "Você já recebeu Pix e esqueceu de dar baixa?",
    ]
  },
  {
    id: "B",
    title: "Inadimplência",
    icon: AlertCircle,
    color: "text-red-500",
    questions: [
      "Como você percebe que um aluno atrasou?",
      "Quantos dias normalmente demora para você cobrar?",
      "Na última vez que teve aluno devendo, como você cobrou?",
      "Mais ou menos quantos alunos atrasam em um mês normal?",
      "Quanto costuma ficar parado em mensalidade atrasada?",
    ]
  },
  {
    id: "C",
    title: "Rotina do Professor",
    icon: Clock,
    color: "text-blue-500",
    questions: [
      "Em que momento do dia você cuida da parte financeira?",
      "Quanto tempo por semana você gasta vendo pagamento?",
      "O que mais te atrapalha: cobrar, conferir Pix ou organizar aluno?",
    ]
  },
  {
    id: "D",
    title: "Ferramentas Atuais",
    icon: Settings,
    color: "text-primary",
    questions: [
      "Você usa caderno, planilha, WhatsApp, aplicativo ou só memória?",
      "O que funciona bem nesse jeito atual?",
      "O que dá raiva ou toma tempo?",
      "Você já perdeu informação porque estava em conversa de WhatsApp?",
    ]
  },
  {
    id: "E",
    title: "Tentativa Anterior",
    icon: Zap,
    color: "text-yellow-500",
    questions: [
      "Você já tentou usar algum sistema?",
      "Qual era? Por que começou e por que parou?",
      "O que era complicado?",
      "Você chegou a pagar por ele?",
    ]
  },
  {
    id: "F",
    title: "Disposição de Pagamento",
    icon: Target,
    color: "text-purple-500",
    questions: [
      "Hoje você já paga algo para facilitar gestão do CT?",
      "O dinheiro sairia de onde: mensalidade, caixa ou seu bolso?",
      "Para valer pagar, o sistema teria que resolver qual problema primeiro?",
      "Quem precisa aprovar antes de contratar?",
    ]
  },
  {
    id: "G",
    title: "Onboarding & Configuração",
    icon: ArrowRight,
    color: "text-emerald-500",
    questions: [
      "Em qual parte você acha que travaria: cadastro, MP, planos ou mandar link?",
      "Você prefere configurar sozinho ou fazer comigo em 15 minutos?",
      "Você consegue configurar o painel sem dificuldade?",
    ]
  },
  {
    id: "H",
    title: "Indicação",
    icon: Users,
    color: "text-pink-500",
    questions: [
      "Que outro professor passa por esse mesmo problema?",
      "Você conhece algum CT que sofre mais com inadimplência?",
      "Posso mandar uma mensagem falando que você indicou?",
    ]
  }
];

const WHATSAPP_SCRIPTS = [
  {
    id: 1,
    title: "Primeira mensagem fria",
    content: "Fala professor, beleza? Vi o perfil do seu CT aqui e achei muito massa. Sou o [Seu Nome] aqui do FightFlow. A gente ajuda donos de CT a automatizar a cobrança e diminuir a inadimplência. Vocês hoje controlam as mensalidades por onde? Planilha ou caderno?",
  },
  {
    id: 2,
    title: "Continuação se responder",
    content: "Legal! E hoje, o que mais toma seu tempo na gestão? É cobrar o pessoal que atrasa ou conferir os Pix que caem?",
  },
  {
    id: 3,
    title: "Pergunta sobre Inadimplência",
    content: "Entendo. E me diz uma coisa, hoje quando um aluno atrasa, você demora quanto tempo pra perceber? Fica muita grana parada em mensalidade atrasada no final do mês?",
  },
  {
    id: 4,
    title: "Oferta de Piloto",
    content: "Professor, eu to selecionando 5 CTs pra testar o FightFlow de graça por 15 dias, com acompanhamento meu pra configurar tudo. O objetivo é você não ter que cobrar mais ninguém manualmente. Topa testar com uns 10 alunos pra ver se facilita sua vida?",
  },
  {
    id: 5,
    title: "Reativação de Lead Parado",
    content: "Fala professor! Passando pra saber se conseguiu dar uma olhada no que conversamos. Muita correria aí no CT ou o financeiro ainda tá dando dor de cabeça? Abraço!",
  },
  {
    id: 6,
    title: "Pedido de Indicação",
    content: "Massa que o sistema tá ajudando! Conhece algum outro professor que também sofre com inadimplência e que gostaria de automatizar isso? Se puder me passar o contato, dou um salve nele aqui.",
  }
];

import { AlertCircle } from "lucide-react";

export default function ValidationScripts() {
  const handleCopy = (text: string) => {
    navigator.clipboard.writeText(text);
    toast.success("Copiado para a área de transferência!");
  };

  return (
    <div className="space-y-8 p-14">
      <div className="flex flex-col gap-2">
        <h1 className="text-3xl font-bold text-white tracking-tight flex items-center gap-3">
          <FileText className="w-8 h-8 text-blue-500" />
          Perguntas e Scripts
        </h1>
        <p className="text-[#B8BDC7]">Roteiros validados para extrair fatos e não opiniões.</p>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-8">
        {/* Perguntas - 2 colunas no grid principal */}
        <div className="lg:col-span-2 space-y-6">
          <div className="flex items-center gap-2 px-1">
            <HelpCircle className="w-5 h-5 text-primary" />
            <h2 className="text-lg font-bold text-white">Biblioteca de Perguntas (The Mom Test)</h2>
          </div>
          
          <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
            {QUESTION_BLOCKS.map((block) => (
              <Card key={block.id} className="bg-card border-card-border rounded-2xl shadow-card hover:bg-white/5 transition-all group overflow-hidden">
                <CardHeader className="pb-3 border-b border-card-border">
                  <div className="flex items-center gap-3">
                    <div className={cn("p-2 rounded-xl bg-white/5", block.color)}>
                      <block.icon className="w-4 h-4" />
                    </div>
                    <CardTitle className="text-sm font-bold text-white">{block.id}. {block.title}</CardTitle>
                  </div>
                </CardHeader>
                <CardContent className="pt-4">
                  <ul className="space-y-3">
                    {block.questions.map((q, i) => (
                      <li key={i} className="group flex gap-3 cursor-pointer" onClick={() => handleCopy(q)}>
                        <div className="w-6 h-6 rounded-full bg-white/5 border border-card-border flex items-center justify-center text-[10px] text-[#6A7180] shrink-0 group-hover:bg-primary group-hover:text-white group-hover:border-primary transition-colors">
                          {i + 1}
                        </div>
                        <p className="text-xs text-[#B8BDC7] group-hover:text-white transition-colors leading-relaxed">
                          {q}
                        </p>
                      </li>
                    ))}
                  </ul>
                </CardContent>
              </Card>
            ))}
          </div>
        </div>

        {/* Scripts de WhatsApp - 1 coluna */}
        <div className="space-y-6">
          <div className="flex items-center gap-2 px-1">
            <MessageSquare className="w-5 h-5 text-green-500" />
            <h2 className="text-lg font-bold text-white">Scripts de WhatsApp</h2>
          </div>

          <div className="space-y-4">
            {WHATSAPP_SCRIPTS.map((script) => (
              <Card key={script.id} className="bg-card border-card-border rounded-2xl shadow-card relative group overflow-hidden">
                <div className="absolute top-0 left-0 w-1 h-full bg-green-600" />
                <CardHeader className="pb-2 flex flex-row items-center justify-between space-y-0">
                  <CardTitle className="text-xs font-bold text-white uppercase tracking-wider">
                    {script.title}
                  </CardTitle>
                  <Button 
                    variant="ghost" 
                    size="sm" 
                    className="h-8 w-8 p-0 text-[#6A7180] hover:text-green-500 hover:bg-green-500/10"
                    onClick={() => handleCopy(script.content)}
                  >
                    <Copy className="w-4 h-4" />
                  </Button>
                </CardHeader>
                <CardContent>
                  <div className="bg-background p-3 rounded-xl border border-card-border text-[11px] text-[#B8BDC7] leading-relaxed italic">
                    "{script.content}"
                  </div>
                </CardContent>
              </Card>
            ))}
          </div>

          <Card className="bg-primary/5 border border-primary/20 rounded-2xl shadow-card p-4">
            <div className="flex items-start gap-3">
              <Zap className="w-5 h-5 text-primary shrink-0 mt-0.5" />
              <div>
                <div className="text-xs font-bold text-gold-light uppercase mb-1">Dica de Ouro</div>
                <p className="text-[11px] text-primary/70 leading-relaxed">
                  Não tente vender na primeira mensagem. Tente descobrir como o professor resolve o problema hoje. Quem fala de fatos não está vendendo, está validando.
                </p>
              </div>
            </div>
          </Card>
        </div>
      </div>
    </div>
  );
}
