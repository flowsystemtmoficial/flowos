export type HubSocialLink = {
  platform: string;
  url: string;
};

export type HubTemplateId = "gabrielsantos" | "classic";

export type HubPublicProfile = {
  name: string;
  tagline: string;
  bio: string;
  templateId: HubTemplateId;
  avatarUrl: string | null;
  ogImageUrl: string | null;
  twitterImageUrl: string | null;
  socialLinks: HubSocialLink[];
};

export type HubPublicProduct = {
  _id: string;
  slug: string;
  name: string;
  tagline: string;
  description: string;
  status: "live" | "beta" | "idea";
  publicUrl: string;
  adminUrl: string | null;
  logoUrl: string | null;
  ogImageUrl: string | null;
  twitterImageUrl: string | null;
  sortOrder: number;
  featured: boolean;
  category: string | null;
  summary: string | null;
  problem: string | null;
  solution: string | null;
  highlights: string[];
  results: string[];
  tech: string[];
  githubUrl: string | null;
};

export const DEFAULT_PORTRAIT_URL = "/hub/gabrielsantos/portrait.jpg";

const PRODUCT_FALLBACK_IMAGES: Record<string, string> = {
  fightflow: "/hub/gabrielsantos/fightflow.jpg",
  "corretor-link": "/hub/gabrielsantos/corretor-link.jpg",
  auflow: "/hub/gabrielsantos/auflow.jpg",
};

export const DEFAULT_HUB_PROFILE: HubPublicProfile = {
  name: "Gabriel Santos",
  tagline: "Construindo SaaS que resolvem problemas reais",
  bio: "Especializado na criação de ecossistemas digitais que resolvem problemas operacionais complexos. Transformo fluxos analógicos em interfaces intuitivas, escaláveis e prontas para o mercado.",
  templateId: "gabrielsantos",
  avatarUrl: null,
  ogImageUrl: null,
  twitterImageUrl: null,
  socialLinks: [],
};

export const DEFAULT_HUB_PRODUCTS: HubPublicProduct[] = [
  {
    _id: "fightflow",
    slug: "fightflow",
    name: "Fightflow",
    tagline:
      "Sistema de gestão completo para CTs de artes marciais. Controle de graduações, frequência automatizada via QR Code, contratos digitais e cobrança recorrente.",
    description:
      "Sistema de gestão completo para CTs de artes marciais. Controle de graduações, frequência automatizada via QR Code, contratos digitais e cobrança recorrente — tudo em uma interface pensada para a rotina intensa da academia.",
    status: "live",
    publicUrl: "https://www.fightflowtm.com.br",
    adminUrl: "https://admin.fightflowtm.com.br",
    logoUrl: null,
    ogImageUrl: null,
    twitterImageUrl: null,
    sortOrder: 1,
    featured: true,
    category: "SaaS Operacional",
    summary:
      "SaaS de gestão para academias de artes marciais com graduações, QR Code, contratos digitais e cobrança recorrente.",
    problem: null,
    solution: null,
    highlights: [
      "Check-in de alunos via QR Code com registro automático de frequência",
      "Gestão de graduações e faixas com histórico por aluno",
      "Contratos digitais e cobrança recorrente com Stripe",
      "Dashboard operacional pensado para rotina intensa da academia",
    ],
    results: [],
    tech: ["React", "TypeScript", "Convex", "Stripe"],
    githubUrl: null,
  },
  {
    _id: "corretor-link",
    slug: "corretor-link",
    name: "Corretor Link",
    tagline:
      "Plataforma de vitrine para corretores de imóveis. Cada corretor monta sua página, publica imóveis em segundos e converte leads direto pelo WhatsApp.",
    description:
      "Plataforma de vitrine para corretores de imóveis. Cada corretor monta sua página, publica imóveis em segundos e converte leads direto pelo WhatsApp — com SEO afiado e carregamento instantâneo.",
    status: "live",
    publicUrl: "https://corretorlink.com.br",
    adminUrl: null,
    logoUrl: null,
    ogImageUrl: null,
    twitterImageUrl: null,
    sortOrder: 2,
    featured: true,
    category: "Showcase Digital",
    summary:
      "Plataforma de vitrine imobiliária com páginas personalizadas, SEO otimizado e conversão direta via WhatsApp.",
    problem: null,
    solution: null,
    highlights: [
      "Página personalizada por corretor com URL própria",
      "Publicação de imóveis em fluxo simplificado",
      "SEO otimizado e carregamento instantâneo",
      "Conversão de leads direto pelo WhatsApp",
    ],
    results: [],
    tech: ["React", "TypeScript", "Convex", "Vercel"],
    githubUrl: null,
  },
  {
    _id: "auflow",
    slug: "auflow",
    name: "Auflow",
    tagline:
      "Sistema para revendas de carros e motos organizarem o negócio. Gestão de estoque com FIPE, propostas comerciais e fluxo financeiro.",
    description:
      "Sistema para revendas de carros e motos organizarem o negócio. Gestão de estoque com FIPE, propostas comerciais, fluxo financeiro e acompanhamento de margem por unidade em tempo real.",
    status: "live",
    publicUrl: "https://auflow.com.br",
    adminUrl: null,
    logoUrl: null,
    ogImageUrl: null,
    twitterImageUrl: null,
    sortOrder: 3,
    featured: true,
    category: "ERP Automotivo",
    summary:
      "ERP para revendas automotivas com estoque FIPE, propostas comerciais, financeiro e margem por unidade em tempo real.",
    problem: null,
    solution: null,
    highlights: [
      "Gestão de estoque com integração FIPE",
      "Propostas comerciais geradas no sistema",
      "Fluxo financeiro com acompanhamento de caixa",
      "Margem por unidade calculada em tempo real",
    ],
    results: [],
    tech: ["React", "TypeScript", "Convex", "Stripe"],
    githubUrl: null,
  },
];

export const STACK_GROUPS = [
  {
    title: "Frontend",
    items: [
      "React + TypeScript",
      "Vite",
      "Tailwind CSS + shadcn/ui",
      "Framer Motion",
      "TanStack Query",
    ],
  },
  {
    title: "Backend & Dados",
    items: [
      "Convex (DB + Auth + Realtime)",
      "PostgreSQL",
      "React Hook Form + Zod",
      "Resend (e-mails)",
      "Stripe (pagamentos)",
    ],
  },
  {
    title: "Mídia & Infra",
    items: [
      "jsPDF / pdf-lib / xlsx",
      "Konva / Recharts / Jimp",
      "PWA (Workbox)",
      "Vercel + Analytics",
      "Node 20+, pnpm, Biome",
    ],
  },
];

const statusLabels = {
  live: "Ao vivo",
  beta: "Beta",
  idea: "Ideia",
} as const;

export type EditorialProductCard = HubPublicProduct & {
  index: string;
  categoryLabel: string;
  imageUrl: string;
  reverse: boolean;
  cardDescription: string;
};

export function toEditorialProductCard(product: HubPublicProduct): EditorialProductCard {
  return {
    ...product,
    index: String(product.sortOrder).padStart(2, "0"),
    categoryLabel: product.category ?? statusLabels[product.status],
    imageUrl: product.logoUrl ?? PRODUCT_FALLBACK_IMAGES[product.slug] ?? "",
    reverse: product.sortOrder % 2 === 0,
    cardDescription: product.description || product.tagline,
  };
}
