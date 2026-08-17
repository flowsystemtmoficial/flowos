import { StaggerItem } from "@/components/motion";
import { PublicSection, PublicSectionHeader } from "@/components/public";
import {
  Users,
  Calendar,
  Wallet,
  CreditCard,
  Ticket,
  Globe,
  Paintbrush,
  UserPlus,
  Smartphone,
  GraduationCap,
  Dumbbell,
  HeartHandshake,
  MessageSquareQuote,
  Rocket,
  Bell,
  Download,
  type LucideIcon,
} from "lucide-react";
import { Badge } from "@/components/ui/badge";

type Feature = {
  icon: LucideIcon;
  title: string;
  description: string;
  badge?: "Beta" | "Novo";
  span?: "wide" | "tall";
  accent?: "primary" | "purple" | "success" | "info";
};

const features: Feature[] = [
  {
    icon: Users,
    title: "Gestão de Alunos",
    description: "Matrículas, status, histórico e aprovações em um só lugar.",
    span: "wide",
    accent: "primary",
  },
  {
    icon: Calendar,
    title: "Turmas e Horários",
    description: "Categorias, dias da semana, instrutor e modalidade.",
    accent: "primary",
  },
  {
    icon: Wallet,
    title: "Financeiro",
    description: "Mensalidades, diárias, inadimplentes e cobrança PIX.",
    span: "tall",
    accent: "success",
  },
  {
    icon: CreditCard,
    title: "Pix",
    description: "Pix copia e cola configurado por plano.",
    accent: "success",
  },
  {
    icon: Ticket,
    title: "Cupons",
    description: "Descontos por plano, turma ou evento.",
    accent: "success",
  },
  {
    icon: Globe,
    title: "Site do Unidade",
    description: "Subdomínio gratuito, domínio próprio e SEO.",
    span: "wide",
    accent: "info",
  },
  {
    icon: Paintbrush,
    title: "Editor Visual",
    description: "Edite hero, galeria, contato e modalidades sem código.",
    accent: "info",
  },
  {
    icon: UserPlus,
    title: "Cadastro Público",
    description: "Link de matrícula 24/7 com PIX e cartão.",
    accent: "info",
  },
  {
    icon: Smartphone,
    title: "Autoatendimento",
    description: "Diária, pacote de diárias e mensalidade pelo portal.",
    accent: "primary",
  },
  {
    icon: GraduationCap,
    title: "Portal do Aluno",
    description: "Mensalidades, turmas, eventos e perfil.",
    accent: "primary",
  },
  {
    icon: Dumbbell,
    title: "Portal do Instrutor",
    description: "Turmas atribuídas e visão simplificada.",
    accent: "primary",
  },
  {
    icon: HeartHandshake,
    title: "Patrocinadores",
    description: "Logos, telão TV e planos de apoio.",
    accent: "info",
  },
  {
    icon: MessageSquareQuote,
    title: "Depoimentos",
    description: "Moderação e exibição no site do Unidade.",
    accent: "info",
  },
  {
    icon: Rocket,
    title: "Onboarding",
    description: "Setup guiado em etapas — do zero ao ar em minutos.",
    accent: "primary",
  },
  {
    icon: Bell,
    title: "Notificações",
    description: "Central in-app para avisos importantes.",
    accent: "primary",
  },
  {
    icon: Download,
    title: "PWA",
    description: "Instala como app no celular, sem loja de apps.",
    badge: "Novo",
    accent: "purple",
  },
];

const accentClasses: Record<NonNullable<Feature["accent"]>, string> = {
  primary:
    "bg-primary-soft text-primary group-hover:bg-primary group-hover:text-primary-foreground",
  purple:
    "bg-[var(--purple-soft)] text-[var(--purple)] group-hover:bg-[var(--purple)] group-hover:text-white",
  success:
    "bg-[var(--success-soft)] text-[var(--success)] group-hover:bg-[var(--success)] group-hover:text-black",
  info: "bg-[var(--info-soft)] text-[var(--info)] group-hover:bg-[var(--info)] group-hover:text-white",
};

export function FeatureBento() {
  return (
    <PublicSection id="funcionalidades" className="py-24 md:py-32">
      <PublicSectionHeader
        align="center"
        eyebrow="Funcionalidades"
        title={
          <>
            Tudo que seu Unidade precisa,{" "}
            <span className="text-gradient-primary">sem planilha.</span>
          </>
        }
        description="16 módulos integrados — do financeiro ao site, do aluno ao instrutor."
      />

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4 auto-rows-fr">
        {features.map((f, i) => (
          <StaggerItem
            key={f.title}
            index={i}
            step={0.03}
            className={`group relative overflow-hidden rounded-2xl card-surface p-6 transition-all duration-300 hover:-translate-y-1 hover:border-primary/30 card-hover-glow ${
              f.span === "wide" ? "sm:col-span-2" : ""
            } ${f.span === "tall" ? "sm:row-span-2 flex flex-col justify-between" : ""}`}
          >
            {f.badge && (
              <Badge className="absolute right-4 top-4 border-0 bg-[var(--purple-soft)] text-[var(--purple)] text-[10px] uppercase tracking-wider">
                {f.badge}
              </Badge>
            )}
            <div
              className={`mb-4 inline-flex h-11 w-11 items-center justify-center rounded-xl transition-colors ${
                accentClasses[f.accent ?? "primary"]
              }`}
            >
              <f.icon className="h-5 w-5" strokeWidth={2} />
            </div>
            <h3 className="text-base font-bold">{f.title}</h3>
            <p className="mt-2 text-sm leading-relaxed text-muted-foreground">{f.description}</p>
          </StaggerItem>
        ))}
      </div>
    </PublicSection>
  );
}
