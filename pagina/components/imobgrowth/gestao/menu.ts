import { BookOpen, Boxes, Brain, Briefcase, Building2, Cable, CalendarCheck, Compass, Database, Eye, FileText, Filter, Flag, Flame, Gem, Globe, Layers, LifeBuoy, ListChecks, Map as MapIcon, MapPin, Megaphone, MessagesSquare, Network, Package, Palette, PiggyBank, Receipt, ShieldCheck, Smartphone, Swords, Table2, Tag, Target, TrendingUp, TriangleAlert, UserRound, Users, Wallet, Workflow, type LucideIcon } from "lucide-react";
import { DB_TABLES } from "@/lib/imob-gestao/database";

/** `exact`: não fica marcado nas rotas filhas (quando elas têm item próprio). */
export type MenuItem = { label: string; icon: LucideIcon; href?: string; exact?: boolean; children?: MenuItem[] };

/** Só o que já foi portado do app Flutter. Cada fase acrescenta os seus itens (e grupos com `children`). */
export const MENU: MenuItem[] = [
  { label: "Visão geral", href: "/gestao/visao-geral", icon: TrendingUp },
  {
    label: "Operação",
    icon: Briefcase,
    children: [
      { label: "Clientes", href: "/gestao/clientes", icon: Building2 },
      { label: "Usuários", href: "/gestao/usuarios", icon: Users },
      { label: "Suporte", href: "/gestao/suporte", icon: LifeBuoy },
    ],
  },
  {
    label: "Produtos",
    icon: Package,
    children: [
      { label: "ImobGrowth App", href: "/gestao/app", icon: Smartphone },
      { label: "ImobGrowth Sites", href: "/gestao/sites", icon: Globe },
      { label: "Logs de erros", href: "/gestao/logs-erros", icon: TriangleAlert },
    ],
  },
  {
    label: "Estratégia",
    icon: Flag,
    children: [
      { label: "Odisseia", href: "/gestao/odisseia", icon: MapIcon },
      { label: "Objetivos, metas e projetos", href: "/gestao/estrategia", icon: Flag },
      { label: "Mapa mental", href: "/gestao/mapa-mental", icon: Network },
    ],
  },
  {
    label: "Mapeamento",
    icon: Compass,
    children: [
      { label: "Visão", href: "/gestao/mapeamento", icon: Eye },
      { label: "Mercado", href: "/gestao/mercado", icon: Globe },
      { label: "Concorrentes", href: "/gestao/concorrentes", icon: Swords },
      { label: "Nichos", href: "/gestao/nichos", icon: Target },
      { label: "Dores", href: "/gestao/dores", icon: Flame },
      { label: "Personas", href: "/gestao/personas", icon: UserRound },
    ],
  },
  {
    label: "Posicionamento",
    icon: Megaphone,
    children: [
      { label: "Visão", href: "/gestao/posicionamento", icon: Eye },
      { label: "Marca", href: "/gestao/marca", icon: Palette },
      { label: "Manuais", href: "/gestao/manuais", icon: BookOpen },
      { label: "Oferta", href: "/gestao/oferta", icon: Gem },
    ],
  },
  {
    label: "Infraestrutura",
    icon: Layers,
    children: [
      { label: "Visão", href: "/gestao/infraestrutura", icon: Eye, exact: true },
      { label: "Dados", href: "/gestao/infraestrutura/dados", icon: Database },
      { label: "Inteligência", href: "/gestao/infraestrutura/inteligencia", icon: Brain },
      { label: "Orquestração", href: "/gestao/infraestrutura/orquestracao", icon: Workflow },
      { label: "Interface", href: "/gestao/infraestrutura/interface", icon: MessagesSquare },
      { label: "Governança", href: "/gestao/infraestrutura/governanca", icon: ShieldCheck },
      { label: "Conexões", href: "/gestao/infraestrutura/conexoes", icon: Cable },
      { label: "Módulos", href: "/gestao/modulos", icon: Boxes },
    ],
  },
  {
    label: "Planejamento",
    icon: CalendarCheck,
    children: [
      { label: "Funil de vendas", href: "/gestao/funil-de-vendas", icon: Filter },
      { label: "Relatórios", href: "/gestao/relatorios", icon: FileText },
      { label: "Tarefas", href: "/gestao/tarefas", icon: ListChecks },
      { label: "Extração Maps", href: "/gestao/extracao-maps", icon: MapPin },
      { label: "Funil de prospecção", href: "/gestao/prospeccao", icon: Users },
    ],
  },
  {
    label: "Banco de dados",
    icon: Database,
    children: DB_TABLES.map(([key, label]) => ({ label, href: `/gestao/banco-de-dados/${key}`, icon: Table2 })),
  },
  {
    label: "Financeiro",
    icon: Wallet,
    children: [
      { label: "Visão geral", href: "/gestao/financeiro/visao-geral", icon: TrendingUp },
      { label: "Custos", href: "/gestao/financeiro", exact: true, icon: Receipt },
      { label: "Investimentos", href: "/gestao/financeiro/investimentos", icon: PiggyBank },
      { label: "Estoque", href: "/gestao/financeiro/estoque", icon: Boxes },
      { label: "Precificação", href: "/gestao/precificacao", icon: Tag },
    ],
  },
];
