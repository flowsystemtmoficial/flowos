import { AppWindow, BookOpen, Boxes, Brain, Briefcase, Building2, Cable, Calendar, CalendarCheck, CalendarRange, Contact, Crosshair, LayoutGrid, RefreshCw, Rocket, Compass, Database, Eye, FileText, Filter, Flag, Flame, Gem, Globe, HardDriveDownload, Layers, LifeBuoy, ListChecks, Map as MapIcon, MapPin, Megaphone, MessagesSquare, Monitor, Network, Package, Palette, PiggyBank, Receipt, Route, Settings, ShieldCheck, Smartphone, Sparkles, Swords, Table2, Tag, Target, TrendingUp, UserRound, Users, UsersRound, Wallet, Workflow, Zap, type LucideIcon } from "lucide-react";
import { DB_TABLES } from "@/lib/gestao/database";
import { P } from "@/lib/gestao/product";

/** `exact`: não fica marcado nas rotas filhas (quando elas têm item próprio). */
export type Zone = "empresa" | "operar" | "crescer" | "construir";
export type MenuItem = { label: string; icon: LucideIcon; href?: string; exact?: boolean; zone?: Zone; children?: MenuItem[]; /** Nome do grupo fora da árvore (busca e cabeçalho). */ groupLabel?: string; /** Item de um produto: clicar o seleciona. */ productId?: string };

/** Zonas do ciclo do negócio, na ordem em que aparecem. Classes inteiras para o Tailwind enxergar. */
export const ZONES: Record<Zone, { label: string; hint: string; text: string; bar: string; active: string }> = {
  empresa: { label: "Empresa", hint: "negócio", text: "text-amber-500", bar: "bg-amber-500 shadow-amber-500/70", active: "from-amber-500/20" },
  operar: { label: "Operar", hint: "hoje", text: "text-emerald-500", bar: "bg-emerald-500 shadow-emerald-500/70", active: "from-emerald-500/20" },
  crescer: { label: "Crescer", hint: "mercado", text: "text-violet-500", bar: "bg-violet-500 shadow-violet-500/70", active: "from-violet-500/20" },
  construir: { label: "Construir", hint: "base", text: "text-sky-500", bar: "bg-sky-500 shadow-sky-500/70", active: "from-sky-500/20" },
};

/** No ChefGrowth o grupo é "Produtos" e a tela Web se chama "Plataforma Web", que também é um produto. */
export const PRODUCTS_GROUP = P.id === "chefgrowth" ? "Produtos" : "Produto";
export const WEB_LABEL = P.id === "chefgrowth" ? "Plataforma Web" : `${P.name} Web`;

/** Telas próprias de um produto: no ChefGrowth, cada uma fica dentro do seu (achado pelo nome), com o rótulo `as`. */
const CONTROL = "Sala de Controle";
const VERSIONS = "Versões & Distribuição";
const CONTROL_ROOMS: { name: RegExp; as: string; item: MenuItem }[] = P.id === "chefgrowth" ? [
  { name: /\bpdv\b/i, as: CONTROL, item: { label: CONTROL, groupLabel: `${PRODUCTS_GROUP} · PDV`, href: "/gestao/pdv", exact: true, icon: Monitor } },
  // Sem o produto cadastrado fica solta, por isso o nome próprio; dentro dele vale o `as`.
  { name: /\bpdv\b/i, as: VERSIONS, item: { label: "Versões do PDV", groupLabel: `${PRODUCTS_GROUP} · PDV`, href: "/gestao/pdv/versoes", icon: HardDriveDownload } },
  { name: /\bapp\b/i, as: CONTROL, item: { label: CONTROL, groupLabel: `${PRODUCTS_GROUP} · App`, href: "/gestao/app", exact: true, icon: Smartphone } },
  { name: /\bapp\b/i, as: VERSIONS, item: { label: "Versões do App", groupLabel: `${PRODUCTS_GROUP} · App`, href: "/gestao/app/versoes", icon: HardDriveDownload } },
  { name: /\bweb\b/i, as: CONTROL, item: { label: WEB_LABEL, groupLabel: `${PRODUCTS_GROUP} · Web`, href: "/gestao/web", icon: Monitor } },
  { name: /\bsites?\b/i, as: CONTROL, item: { label: "Site", groupLabel: `${PRODUCTS_GROUP} · Site`, href: "/gestao/sites", icon: Globe } },
] : [];

/** Só o que já foi portado do app Flutter. Cada fase acrescenta os seus itens (e grupos com `children`). */
const ALL: MenuItem[] = [
  { label: "Visão geral", href: "/gestao/visao-geral", icon: TrendingUp },
  { label: "Visão", href: "/gestao/mapeamento", zone: "empresa", icon: Eye },
  { label: "Mercado", href: "/gestao/mercado", zone: "empresa", icon: Globe },
  { label: "Nichos", href: "/gestao/nichos", zone: "empresa", icon: Target },
  { label: "Dores", href: "/gestao/dores", zone: "empresa", icon: Flame },
  { label: "Personas", href: "/gestao/personas", zone: "empresa", icon: UserRound },
  { label: "Concorrentes", href: "/gestao/concorrentes", zone: "empresa", icon: Swords },
  ...(P.id === "chefgrowth" ? [{ label: "Região", href: "/gestao/regiao", zone: "empresa" as const, icon: MapPin }] : []),
  { label: "Equipe", href: "/gestao/equipe", zone: "empresa", icon: UsersRound },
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
  {
    label: PRODUCTS_GROUP,
    zone: "construir",
    icon: Package,
    children: [
      ...CONTROL_ROOMS.map((r) => r.item),
      {
        label: "Mapeamento",
        groupLabel: `${PRODUCTS_GROUP} · Mapeamento`,
        icon: Compass,
        children: [
          { label: "Visão", href: "/gestao/produto", exact: true, icon: Eye },
          { label: "Arsenal", href: "/gestao/produto/arsenal", icon: Zap },
          { label: "Jornada", href: "/gestao/produto/jornada", icon: Route },
          { label: "Campo de batalha", href: "/gestao/produto/batalha", icon: Flag },
          { label: "Onde atacar", href: "/gestao/produto/ataque", icon: Crosshair },
        ],
      },
      {
        label: "Posicionamento",
        groupLabel: `${PRODUCTS_GROUP} · Posicionamento`,
        icon: Megaphone,
        children: [
          { label: "Oferta", href: "/gestao/produto/oferta", icon: Gem },
          { label: "Marca", href: "/gestao/produto/marca", icon: Palette },
          { label: "Manuais", href: "/gestao/produto/manuais", icon: BookOpen },
        ],
      },
      ...(P.id === "chefgrowth" ? [{
        label: "Funcionalidades",
        groupLabel: `${PRODUCTS_GROUP} · Funcionalidades`,
        icon: ListChecks,
        children: [
          { label: `${P.name} PDV`, href: "/gestao/produto/funcionalidades", exact: true, icon: Monitor },
          { label: `${P.name} App`, href: "/gestao/produto/funcionalidades/app", icon: Smartphone },
          { label: `${P.name} Web`, href: "/gestao/produto/funcionalidades/web", icon: AppWindow },
          { label: `${P.name} Site`, href: "/gestao/produto/funcionalidades/site", icon: Globe },
        ],
      }] : []),
      { label: "Configuração", href: "/gestao/produto/configuracao", icon: Settings },
    ],
  },
  {
    label: "Softwares",
    zone: "construir",
    icon: AppWindow,
    children: [
      ...(P.id === "chefgrowth" ? [] : [{ label: `${P.name} App`, href: "/gestao/app", icon: Smartphone }]),
      ...(P.id === "chefgrowth" ? [] : [{ label: WEB_LABEL, href: "/gestao/web", icon: Monitor }]),
      ...(P.id === "chefgrowth" ? [] : [{ label: `${P.name} Sites`, href: "/gestao/sites", icon: Globe }]),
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

/** Como `hasPath`, mas o item de um produto só vale com ele selecionado: os dois usam as mesmas rotas. */
export const isHere = (item: MenuItem, path: string, selected: string): boolean => {
  const other = !!item.productId && item.productId !== selected;
  if (!item.children) return !other && hasPath(item, path);
  // As Funcionalidades têm rota própria, então marcam o grupo mesmo sem o produto selecionado.
  return item.children.some((c) => (!other || !c.productId) && isHere(c, path, selected));
};

/** Telas de Funcionalidades, escolhidas pelo nome do produto. */
const FEATURES: [RegExp, string][] = [
  [/\bpdv\b/i, "/gestao/produto/funcionalidades"],
  [/\bapp\b/i, "/gestao/produto/funcionalidades/app"],
  [/\bweb\b/i, "/gestao/produto/funcionalidades/web"],
  [/\bsites?\b/i, "/gestao/produto/funcionalidades/site"],
];

const ofProduct = (item: MenuItem, productId: string): MenuItem =>
  ({ ...item, productId, children: item.children?.map((c) => ofProduct(c, productId)) });

/** O grupo de produtos reorganizado: um subgrupo por produto cadastrado. */
export function productMenu(group: MenuItem, products: { id: string; nome: string }[]): MenuItem {
  const screens = group.children!.filter((c) => c.children && c.label !== "Funcionalidades");
  // Sem produto com o nome esperado, a Sala de Controle continua solta em "Produto".
  const rooms = CONTROL_ROOMS.map((r) => ({ ...r, productId: products.find((p) => r.name.test(p.nome))?.id }));
  const moved = new Set(rooms.filter((r) => r.productId).map((r) => r.item.href));
  const rest = group.children!.filter((c) => !c.children && !moved.has(c.href));
  return {
    ...group,
    children: [
      ...products.map((p): MenuItem => {
        const href = FEATURES.find(([name]) => name.test(p.nome))?.[1];
        const features: MenuItem[] = href ? [{ label: "Funcionalidades", href, exact: true, icon: ListChecks }] : [];
        const control = rooms.filter((r) => r.productId === p.id).map((r) => ({ ...r.item, label: r.as }));
        return { label: p.nome, icon: Package, productId: p.id, children: [...control, ...screens.map((s) => ofProduct(s, p.id)), ...features] };
      }),
      ...rest,
    ],
  };
}

/** Telas do menu (sem os grupos), com o grupo imediato e a zona de cada uma. */
export type Screen = MenuItem & { href: string; group?: string };
const screensOf = (items: MenuItem[], zone?: Zone, group?: string): Screen[] =>
  items.flatMap((i) => (i.children ? screensOf(i.children, i.zone ?? zone, i.groupLabel ?? i.label) : [{ ...i, href: i.href!, group: i.groupLabel ?? group, zone: i.zone ?? zone }]));
export const SCREENS: Screen[] = screensOf(MENU);
