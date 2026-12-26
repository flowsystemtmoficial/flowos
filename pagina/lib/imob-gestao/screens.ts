// Telas do app do corretor. Espelho de kScreenCatalog['imobgrowth'] (frontend/lib/core/screens/screen_catalog.dart).
import {
  ArrowLeftRight, BellRing, Bell, Building2, CalendarDays, ChartColumn, ChartPie, CreditCard, FileCheck2, FileSignature, FileText, Gauge, Globe,
  Globe2, HandCoins, Landmark, LayoutDashboard, LifeBuoy, ListChecks, MessageCircle, MessagesSquare, Newspaper, ReceiptText,
  Settings, TrendingUp, Users, UsersRound, Wallet, type LucideIcon,
} from "lucide-react";

export type Screen = { key: string; label: string; hint: string; icon: LucideIcon };
export type ScreenGroup = { name: string; screens: Screen[] };

const s = (key: string, label: string, hint: string, icon: LucideIcon): Screen => ({ key, label, hint, icon });

export const SCREEN_GROUPS: ScreenGroup[] = [
  {
    name: "Geral",
    screens: [
      s("indicadores", "Indicadores", "Números de desempenho", Gauge),
      s("estatisticas", "Estatísticas", "Análise dos resultados", ChartPie),
      s("notificacoes", "Notificações", "Avisos de leads e tarefas", Bell),
    ],
  },
  {
    name: "Atendimentos",
    screens: [
      s("atendimentos", "Atendimentos", "Funil de leads", MessagesSquare),
      s("agenda", "Agenda", "Visitas e compromissos", CalendarDays),
      s("clientes", "Clientes", "Carteira de clientes", Users),
      s("transferir", "Transferir leads", "Passar leads entre corretores", ArrowLeftRight),
      s("whatsapp", "WhatsApp", "Conversas no app", MessageCircle),
      s("importar", "Importar planilha", "Trazer leads de um arquivo", FileText),
    ],
  },
  {
    name: "Imóveis",
    screens: [
      s("imoveis", "Imóveis", "Cadastro e catálogo", Building2),
      s("comunidade", "Comunidade", "Parcerias entre corretores", Globe2),
    ],
  },
  {
    name: "Gestão",
    screens: [
      s("gestao.painel", "Painel", "Visão da administração", LayoutDashboard),
      s("gestao.contratos", "Contratos", "Locação e venda", FileSignature),
      s("gestao.cobrancas", "Cobranças", "Boletos e recebimentos", ReceiptText),
      s("gestao.repasses", "Repasses", "Valores dos proprietários", HandCoins),
      s("gestao.financeiro", "Financeiro", "Caixa da imobiliária", Wallet),
      s("gestao.regua", "Régua de cobrança", "Lembretes automáticos", BellRing),
      s("gestao.reajustes", "Reajustes", "Correção dos aluguéis", TrendingUp),
      s("gestao.dre", "DRE", "Resultado do período", ChartColumn),
      s("gestao.conciliacao", "Conciliação", "Extrato contra lançamentos", Landmark),
      s("gestao.fiscal", "Fiscal", "Notas e impostos", FileCheck2),
      s("gestao.checklists", "Checklists", "Vistorias e etapas", ListChecks),
    ],
  },
  {
    name: "Mais",
    screens: [
      s("site", "Meu site", "Site da imobiliária", Globe),
      s("blog", "Blog e medição", "Conteúdo e acessos", Newspaper),
      s("suporte", "Suporte", "Chamados de ajuda", LifeBuoy),
      s("equipe", "Equipe", "Corretores do time", UsersRound),
      s("plano", "Meu plano", "Assinatura e faturas", CreditCard),
      s("configuracoes", "Configurações", "Preferências da conta", Settings),
    ],
  },
];

export const SCREENS = SCREEN_GROUPS.flatMap((g) => g.screens);
