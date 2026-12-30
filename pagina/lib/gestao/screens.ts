// Telas do app de cada produto. Espelho de kScreenCatalog (frontend/lib/core/screens/screen_catalog.dart).
import {
  ArrowLeftRight, BellRing, Bell, Building2, CalendarDays, ChartColumn, ChartPie, CreditCard, FileCheck2, FileSignature, FileText, Gauge, Globe,
  Globe2, HandCoins, Landmark, LayoutDashboard, LifeBuoy, ListChecks, MessageCircle, MessagesSquare, Newspaper, ReceiptText,
  Settings, TrendingUp, Users, UsersRound, Wallet, type LucideIcon,
} from "lucide-react";
import { P, type ProductId } from "./product";

export type Screen = { key: string; label: string; hint: string; icon: LucideIcon };
export type ScreenGroup = { name: string; screens: Screen[] };

const s = (key: string, label: string, hint: string, icon: LucideIcon): Screen => ({ key, label, hint, icon });

const IMOB_GROUPS: ScreenGroup[] = [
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

const GRILL_GROUPS: ScreenGroup[] = [
  {
    name: "Vendas",
    screens: [
      s("caixa", "Caixa", "Turno e fechamento", Wallet),
      s("balcao", "Comanda rápida", "Venda no balcão", ReceiptText),
      s("mesas", "Mesas e comandas", "Salão", LayoutDashboard),
      s("delivery", "Delivery", "Pedidos para entrega", ArrowLeftRight),
    ],
  },
  {
    name: "Loja",
    screens: [
      s("cardapio", "Cardápio", "Itens e categorias", Newspaper),
      s("equipe", "Equipe", "Funcionários e acessos", UsersRound),
      s("estoque", "Estoque", "Insumos", ListChecks),
      s("fiado", "Fiado", "Valores a receber", HandCoins),
      s("retaguarda", "Retaguarda PDV", "Cadastros do caixa", FileText),
    ],
  },
  {
    name: "Gestão",
    screens: [s("financeiro", "Financeiro e relatórios", "Resultado do período", ChartColumn)],
  },
  {
    name: "Conta",
    screens: [
      s("planos", "Planos", "Assinatura e faturas", CreditCard),
      s("preferencias", "Preferências", "Ajustes da conta", Settings),
      s("suporte", "Suporte", "Chamados de ajuda", LifeBuoy),
    ],
  },
];

// O FitFlow ainda não tem catálogo de telas (screen_catalog.dart).
const GROUPS: Record<ProductId, ScreenGroup[]> = { imobgrowth: IMOB_GROUPS, chefgrowth: GRILL_GROUPS, fightgrowth: [] };
export const SCREEN_GROUPS = GROUPS[P.id];
export const SCREENS = SCREEN_GROUPS.flatMap((g) => g.screens);
/** Nome do produto em `/api/screens`. */
export const SCREEN_APP = P.app.platform;
