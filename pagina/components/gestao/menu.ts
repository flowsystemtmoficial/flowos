import { AppWindow, BookOpen, Boxes, Brain, Briefcase, Building2, Cable, Calendar, CalendarCheck, CalendarRange, Contact, Crosshair, LayoutGrid, RefreshCw, Rocket, Compass, Database, Eye, FileText, Filter, Flag, Flame, Gem, Globe, Layers, LifeBuoy, ListChecks, Map as MapIcon, Megaphone, MessagesSquare, Monitor, Network, Package, Palette, PiggyBank, Receipt, Route, ShieldCheck, Smartphone, Sparkles, Swords, Table2, Tag, Target, TrendingUp, TriangleAlert, UserRound, Users, UsersRound, Wallet, Workflow, Zap, type LucideIcon } from "lucide-react";
import { DB_TABLES } from "@/lib/gestao/database";
import { P } from "@/lib/gestao/product";

/** `exact`: não fica marcado nas rotas filhas (quando elas têm item próprio). */
export type Zone = "operar" | "crescer" | "construir";
export type MenuItem = { label: string; icon: LucideIcon; href?: string; exact?: boolean; zone?: Zone; children?: MenuItem[]; /** Nome do subgrupo fora da árvore (busca e cabeçalho). */ groupLabel?: string };

/** Zonas do ciclo do negócio, na ordem em que aparecem. Classes inteiras para o Tailwind enxergar. */
export const ZONES: Record<Zone, { label: string; hint: string; text: string; bar: string; active: string }> = {
  operar: { label: "Operar", hint: "hoje", text: "text-emerald-500", bar: "bg-emerald-500 shadow-emerald-500/70", active: "from-emerald-500/20" },
  crescer: { label: "Crescer", hint: "mercado", text: "text-violet-500", bar: "bg-violet-500 shadow-violet-500/70", active: "from-violet-500/20" },
  construir: { label: "Construir", hint: "base", text: "text-sky-500", bar: "bg-sky-500 shadow-sky-500/70", active: "from-sky-500/20" },
};

/** Só o que já foi portado do app Flutter. Cada fase acrescenta os seus itens (e grupos com `children`). */
const ALL: MenuItem[] = [
  { label: "Visão geral", href: "/gestao/visao-geral", icon: TrendingUp },
  {
    label: "Operação",
    zone: "operar",
    icon: Briefcase,
    children: [
      { label: "Suporte", href: "/gestao/suporte", icon: LifeBuoy },
      { label: "Tarefas", href: "/gestao/tarefas", icon: ListChecks },
    ],
  },
  {
    label: "CRM",
    zone: "operar",
    icon: Contact,
    children: [
      { label: "Leads", href: "/gestao/prospeccao", icon: Users },
      { label: "Clientes", href: "/gestao/clientes", icon: Building2 },
      { label: "Usuários", href: "/gestao/usuarios", icon: Users },
    ],
  },
  {
    label: "Planejamento",
    zone: "operar",
    icon: CalendarCheck,
    children: [
      { label: "Relatórios", href: "/gestao/relatorios", icon: FileText },
    ],
  },
  {
    label: "Financeiro",
    zone: "operar",
    icon: Wallet,
    children: [
      { label: "Visão geral", href: "/gestao/financeiro/visao-geral", icon: TrendingUp },
      { label: "Custos", href: "/gestao/financeiro", exact: true, icon: Receipt },
      { label: "Investimentos", href: "/gestao/financeiro/investimentos", icon: PiggyBank },
      { label: "Estoque", href: "/gestao/financeiro/estoque", icon: Boxes },
      { label: "Precificação", href: "/gestao/precificacao", icon: Tag },
    ],
  },
  {
    label: "Estratégia",
    zone: "crescer",
    icon: Flag,
    children: [
      { label: "Odisseia", href: "/gestao/odisseia", icon: MapIcon },
      { label: "Odisseia Completa", href: "/gestao/panorama", icon: Layers },
      { label: "Objetivos, metas e projetos", href: "/gestao/estrategia", icon: Flag },
      { label: "Mapa mental", href: "/gestao/mapa-mental", icon: Network },
      { label: "Funil de vendas", href: "/gestao/funil-de-vendas", icon: Filter },
    ],
  },
  {
    label: "Revisão de Ciclos",
    zone: "crescer",
    icon: RefreshCw,
    children: [
      { label: "Ano", href: "/gestao/revisao/ano", icon: CalendarRange },
      { label: "Trimestre", href: "/gestao/revisao/trimestre", icon: LayoutGrid },
      { label: "Mês", href: "/gestao/revisao/mes", icon: Calendar },
      { label: "Semana", href: "/gestao/revisao/semana", icon: Crosshair },
      { label: "Projetos", href: "/gestao/revisao/projetos", icon: Rocket },
    ],
  },
  {
    label: "Infraestrutura de IA",
    zone: "crescer",
    icon: Sparkles,
    children: [
      {
        label: "Mapeamento",
        icon: Compass,
        children: [
          { label: "Visão", href: "/gestao/mapeamento", icon: Eye },
          { label: "Mercado", href: "/gestao/mercado", icon: Globe },
          { label: "Nichos", href: "/gestao/nichos", icon: Target },
          { label: "Dores", href: "/gestao/dores", icon: Flame },
          { label: "Personas", href: "/gestao/personas", icon: UserRound },
          { label: "Concorrentes", href: "/gestao/concorrentes", icon: Swords },
        ],
      },
      {
        label: "Posicionamento",
        icon: Megaphone,
        children: [
          { label: "Visão", href: "/gestao/posicionamento", icon: Eye },
          { label: "Oferta", href: "/gestao/oferta", icon: Gem },
          { label: "Marca", href: "/gestao/marca", icon: Palette },
          { label: "Manuais", href: "/gestao/manuais", icon: BookOpen },
        ],
      },
    ],
  },
  { label: "Equipe", href: "/gestao/equipe", zone: "crescer", icon: UsersRound },
  {
    label: "Produto",
    zone: "construir",
    icon: Package,
    children: [
      {
        label: "Mapeamento",
        groupLabel: "Produto · Mapeamento",
        icon: Compass,
        children: [
          { label: "Visão", href: "/gestao/produto", exact: true, icon: Eye },
          { label: "Mercado", href: "/gestao/produto/mercado", icon: Globe },
          { label: "Nichos", href: "/gestao/produto/nichos", icon: Target },
          { label: "Dores", href: "/gestao/produto/dores", icon: Flame },
          { label: "Personas", href: "/gestao/produto/personas", icon: UserRound },
          { label: "Concorrentes", href: "/gestao/produto/concorrentes", icon: Swords },
          { label: "Arsenal", href: "/gestao/produto/arsenal", icon: Zap },
          { label: "Jornada", href: "/gestao/produto/jornada", icon: Route },
          { label: "Campo de batalha", href: "/gestao/produto/batalha", icon: Flag },
          { label: "Onde atacar", href: "/gestao/produto/ataque", icon: Crosshair },
        ],
      },
      {
        label: "Posicionamento",
        groupLabel: "Produto · Posicionamento",
        icon: Megaphone,
        children: [
          { label: "Oferta", href: "/gestao/produto/oferta", icon: Gem },
          { label: "Marca", href: "/gestao/produto/marca", icon: Palette },
          { label: "Manuais", href: "/gestao/produto/manuais", icon: BookOpen },
        ],
      },
    ],
  },
  {
    label: "Softwares",
    zone: "construir",
    icon: AppWindow,
    children: [
      ...(P.id === "chefgrowth" ? [{ label: `${P.name} PDV`, href: "/gestao/pdv", icon: Monitor }] : []),
      { label: `${P.name} App`, href: "/gestao/app", icon: Smartphone },
      { label: `${P.name} Web`, href: "/gestao/web", icon: Monitor },
      { label: `${P.name} Sites`, href: "/gestao/sites", icon: Globe },
      { label: "Logs de erros", href: "/gestao/logs-erros", icon: TriangleAlert },
    ],
  },
  {
    label: "Infraestrutura",
    zone: "construir",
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
    label: "Banco de dados",
    zone: "construir",
    icon: Database,
    children: DB_TABLES.map(([key, label]) => ({ label, href: `/gestao/banco-de-dados/${key}`, icon: Table2 })),
  },
];


/** Tela que o produto desta página ainda não tem. */
export const isHidden = (path: string) => P.hidden.some((h) => path === h || path.startsWith(`${h}/`));

const visible = (items: MenuItem[]): MenuItem[] =>
  items.flatMap((item) => {
    if (!item.children) return item.href && isHidden(item.href) ? [] : [item];
    const children = visible(item.children);
    return children.length ? [{ ...item, children }] : [];
  });

export const MENU: MenuItem[] = visible(ALL);

export const hasPath = (item: MenuItem, path: string): boolean =>
  (!!item.href && (item.exact ? path === item.href : path.startsWith(item.href))) || !!item.children?.some((c) => hasPath(c, path));

/** Telas do menu (sem os grupos), com o grupo imediato e a zona de cada uma. */
export type Screen = MenuItem & { href: string; group?: string };
const screensOf = (items: MenuItem[], zone?: Zone, group?: string): Screen[] =>
  items.flatMap((i) => (i.children ? screensOf(i.children, i.zone ?? zone, i.groupLabel ?? i.label) : [{ ...i, href: i.href!, group, zone: i.zone ?? zone }]));
export const SCREENS: Screen[] = screensOf(MENU);
