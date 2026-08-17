import { FIGHTFLOW_SUPPORT_WHATSAPP } from "@/lib/fightflowSupport";

export type LandingPlanId = "starter" | "pro" | "white-label";

export type LandingPlan = {
  id: LandingPlanId;
  name: string;
  tagline: string;
  monthlyPrice: string;
  setupPrice?: string;
  highlight: boolean;
  ctaLabel: string;
  ctaType: "login" | "whatsapp";
  footnote?: string;
};

export type ComparisonCell = boolean | string;

export type ComparisonRow = {
  feature: string;
  beta?: boolean;
  starter: ComparisonCell;
  pro: ComparisonCell;
  whiteLabel: ComparisonCell;
};

export type ComparisonGroup = {
  label: string;
  rows: ComparisonRow[];
};

export type PricingAddon = {
  name: string;
  price: string;
  note?: string;
};

export const LANDING_PLANS: LandingPlan[] = [
  {
    id: "starter",
    name: "FitFlow Starter",
    tagline: "Sai do caderno sem gastar muito.",
    monthlyPrice: "R$ 67",
    highlight: false,
    ctaLabel: "Começar teste grátis de 14 dias",
    ctaType: "login",
    footnote: "14 dias grátis · Sem cartão · Cancele quando quiser",
  },
  {
    id: "pro",
    name: "FitFlow Pro",
    tagline: "Tudo que seu Unidade precisa para crescer.",
    monthlyPrice: "R$ 147",
    highlight: true,
    ctaLabel: "Começar teste grátis de 14 dias",
    ctaType: "login",
    footnote: "14 dias grátis · Sem cartão · Cancele quando quiser",
  },
  {
    id: "white-label",
    name: "FitFlow White-label",
    tagline: "O app na gaveta é da sua academia.",
    monthlyPrice: "R$ 447",
    setupPrice: "R$ 2.990",
    highlight: false,
    ctaLabel: "Falar com especialista",
    ctaType: "whatsapp",
    footnote: "Setup único · Contrato mínimo de 12 meses",
  },
];

export const PRICING_COMPARISON_GROUPS: ComparisonGroup[] = [
  {
    label: "Gestão do Unidade",
    rows: [
      { feature: "Alunos", starter: "Até 80", pro: "Ilimitados", whiteLabel: "Ilimitados" },
      { feature: "Turmas e horários", starter: true, pro: true, whiteLabel: true },
      { feature: "Planos e modalidades", starter: true, pro: true, whiteLabel: true },
      { feature: "Instrutores", starter: "Até 2", pro: "Ilimitados", whiteLabel: "Ilimitados" },
      { feature: "Onboarding guiado", starter: true, pro: true, whiteLabel: "Call de implantação" },
      { feature: "KPIs e relatórios", starter: "Básico", pro: "Completo", whiteLabel: "Completo" },
      {
        feature: "Eventos (graduação, torneio)",
        beta: true,
        starter: false,
        pro: true,
        whiteLabel: true,
      },
      {
        feature: "Presença facial (kiosk)",
        beta: true,
        starter: false,
        pro: true,
        whiteLabel: true,
      },
      {
        feature: "Loja online do Unidade",
        beta: true,
        starter: false,
        pro: true,
        whiteLabel: true,
      },
      { feature: "Patrocinadores e telão TV", starter: false, pro: true, whiteLabel: true },
    ],
  },
  {
    label: "Financeiro",
    rows: [
      { feature: "Pix integrado", starter: true, pro: true, whiteLabel: true },
      { feature: "Controle de inadimplentes", starter: true, pro: true, whiteLabel: true },
      { feature: "Cupons de desconto", starter: false, pro: true, whiteLabel: true },
      { feature: "Lembretes WhatsApp", starter: false, pro: true, whiteLabel: true },
      { feature: "PIX e cartão automáticos", starter: false, pro: true, whiteLabel: true },
    ],
  },
  {
    label: "Site, marca e app",
    rows: [
      { feature: "Site automático do Unidade", starter: true, pro: true, whiteLabel: true },
      {
        feature: "Editor visual da landing",
        starter: "Básico",
        pro: "Completo",
        whiteLabel: "Completo",
      },
      { feature: "Subdomínio fightflowtm.com.br", starter: true, pro: true, whiteLabel: true },
      { feature: "Domínio customizado", starter: false, pro: true, whiteLabel: true },
      { feature: "Cadastro público 24/7", starter: true, pro: true, whiteLabel: true },
      { feature: "PWA instalável (logo do Unidade)", starter: true, pro: true, whiteLabel: true },
      {
        feature: "APK Android (ícone e nome do Unidade)",
        starter: false,
        pro: false,
        whiteLabel: true,
      },
      {
        feature: "Rebuild de APK (logo/nome)",
        starter: false,
        pro: false,
        whiteLabel: "1×/ano incluso",
      },
      {
        feature: "Marca FitFlow no app",
        starter: "Visível",
        pro: "Discreta",
        whiteLabel: "Mínima",
      },
    ],
  },
  {
    label: "Portais e suporte",
    rows: [
      { feature: "Portal do aluno", starter: true, pro: true, whiteLabel: true },
      { feature: "Portal do instrutor", starter: false, pro: true, whiteLabel: true },
      {
        feature: "Autoatendimento (diária/mensalidade)",
        starter: true,
        pro: true,
        whiteLabel: true,
      },
      { feature: "Notificações in-app", starter: true, pro: true, whiteLabel: true },
      {
        feature: "Suporte",
        starter: "E-mail (48h úteis)",
        pro: "E-mail + chat (24h)",
        whiteLabel: "Prioritário WhatsApp (8h)",
      },
    ],
  },
];

export const PRICING_ADDONS: PricingAddon[] = [
  { name: "Alunos extras (Starter: +50)", price: "+R$ 29/mês" },
  { name: "Domínio customizado (Starter)", price: "+R$ 39/mês" },
  { name: "Rebuild extra de APK (White-label)", price: "R$ 490/unidade" },
  { name: "Publicação Play Store (setup)", price: "R$ 1.500", note: "Conta Google do cliente" },
  { name: "App iOS white-label (setup)", price: "R$ 3.500", note: "Conta Apple do cliente" },
  { name: "Migração de planilha / outro sistema", price: "R$ 1.200 – R$ 3.000" },
];

export const FAQ_WHITE_LABEL_ANSWER =
  "O White-label inclui tudo do Pro, mais um APK Android com ícone e nome da sua academia na gaveta do celular. Há um setup único de R$ 2.990 e contrato mínimo de 12 meses. Um rebuild de marca por ano está incluso; publicação na Play Store e App Store são opcionais.";

export const FAQ_PLAN_UPGRADE_ANSWER =
  "Sim. Você pode começar no Starter e migrar para o Pro ou White-label quando quiser, sem perder alunos, histórico ou configurações do Unidade.";

export const FAQ_CUSTOM_DOMAIN_ANSWER =
  "O subdomínio gratuito (seuct.fightflowtm.com.br) está em todos os planos. Domínio próprio (ex.: seuct.com.br) está incluso no Pro e White-label. No Starter, está disponível como add-on de R$ 39/mês.";

export const FAQ_SUPPORT_ANSWER =
  "Starter: suporte por e-mail em até 48h úteis. Pro: e-mail e chat em até 24h úteis. White-label: suporte prioritário via WhatsApp em até 8h úteis.";

const WHITE_LABEL_WHATSAPP_MESSAGE = "Olá! Tenho interesse no plano White-label do FitFlow.";

const SPECIALIST_WHATSAPP_MESSAGE = "Olá! Gostaria de falar com um especialista sobre o FitFlow.";

function buildWhatsAppHref(message: string): string | null {
  if (!FIGHTFLOW_SUPPORT_WHATSAPP) return null;
  const digits = FIGHTFLOW_SUPPORT_WHATSAPP.replace(/\D/g, "");
  return `https://wa.me/${digits}?text=${encodeURIComponent(message)}`;
}

export function getWhiteLabelWhatsAppHref(): string | null {
  return buildWhatsAppHref(WHITE_LABEL_WHATSAPP_MESSAGE);
}

export function getSpecialistWhatsAppHref(): string | null {
  return buildWhatsAppHref(SPECIALIST_WHATSAPP_MESSAGE);
}

export function getPlanById(id: LandingPlanId): LandingPlan {
  const plan = LANDING_PLANS.find((p) => p.id === id);
  if (!plan) throw new Error(`Unknown plan: ${id}`);
  return plan;
}
