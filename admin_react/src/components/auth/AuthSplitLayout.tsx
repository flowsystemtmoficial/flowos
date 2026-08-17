import type { ReactNode } from "react";
import { Link } from "wouter";
import { Flame, ShieldCheck, UserPlus, Building2 } from "lucide-react";
import { FightFlowLogo } from "@/components/FightFlowLogo";
import { FadeIn } from "@/components/motion";
import { AuthPremiumBackground } from "./AuthPremiumBackground";
import { cn } from "@/lib/utils";
import heroImg from "@/assets/landing/hero.jpg";

export type AuthSplitVariant = "platform" | "unidade" | "invite";

type AuthSplitLayoutProps = {
  variant?: AuthSplitVariant;
  title: ReactNode;
  subtitle?: ReactNode;
  children: ReactNode;
  footer?: ReactNode;
  formHeader?: ReactNode;
  backLink?: { href: string; label: string };
  primaryColor?: string;
  ctName?: string;
  ctLogo?: string;
  heroImage?: string;
  className?: string;
};

const inviteFeatures = [
  { icon: ShieldCheck, text: "Acesso Seguro & Criptografado", color: "text-orange-500" },
  { icon: UserPlus, text: "Onboarding Personalizado", color: "text-blue-500" },
  { icon: Building2, text: "Gestão Integrada de Unidade", color: "text-emerald-500" },
];

export function AuthSplitLayout({
  variant = "platform",
  title,
  subtitle,
  children,
  footer,
  formHeader,
  backLink,
  primaryColor = "#F97316",
  ctName,
  ctLogo,
  heroImage,
  className,
}: AuthSplitLayoutProps) {
  return (
    <div
      className={cn(
        "min-h-screen grid lg:grid-cols-2 bg-background overflow-hidden",
        variant === "invite" && "bg-[#050505] text-slate-200",
        className,
      )}
    >
      <div className="relative hidden lg:block overflow-hidden">
        {variant === "unidade" ? (
          <>
            <div className="absolute inset-0 overflow-hidden pointer-events-none bg-[#050505]">
              <div className="absolute top-1/2 left-0 -translate-y-1/2 text-[15vw] font-black text-white/[0.02] select-none tracking-tighter leading-none whitespace-nowrap italic -ml-20">
                FITFLOW
              </div>
              <div
                className="absolute -top-[10%] -right-[10%] w-[50%] h-[50%] blur-[120px] rounded-full"
                style={{ backgroundColor: `${primaryColor}1a` }}
              />
              <div
                className="absolute -bottom-[10%] -left-[10%] w-[40%] h-[40%] blur-[100px] rounded-full"
                style={{ backgroundColor: `${primaryColor}0d` }}
              />
              {heroImage && (
                <div className="absolute inset-0 opacity-20">
                  <img src={heroImage} alt="" className="w-full h-full object-cover grayscale" />
                  <div className="absolute inset-0 bg-black/50" />
                  <div className="absolute inset-0 bg-linear-to-b from-[#050505] via-transparent to-[#050505]" />
                </div>
              )}
            </div>
            <div className="relative z-10 h-full flex flex-col justify-between p-12">
              <div className="flex items-center gap-3">
                <div
                  className="w-10 h-10 flex items-center justify-center rounded-xl shadow-lg"
                  style={{ backgroundColor: primaryColor }}
                >
                  <Flame className="w-6 h-6 text-white" />
                </div>
                <span className="text-xl font-black text-white tracking-tighter uppercase">
                  FitFlow
                </span>
              </div>
              <div className="max-w-xl">
                <h2 className="text-6xl font-black text-white uppercase leading-[1.1] mb-8 tracking-tighter italic">
                  Área do <br />
                  <span
                    className="text-transparent bg-clip-text bg-linear-to-r from-orange-500 to-amber-500 inline-block pr-4"
                    style={{
                      backgroundImage: `linear-gradient(to right, ${primaryColor}, #FF9200)`,
                    }}
                  >
                    Membro
                  </span>
                </h2>
                <div
                  className="w-20 h-1.5 rounded-full mb-8"
                  style={{ backgroundColor: primaryColor }}
                />
                <p className="text-xl text-gray-400 leading-relaxed font-medium max-w-md">
                  Acompanhe seus treinos e mensalidades no {ctName || "seu Unidade"}.
                </p>
              </div>
              <p className="text-[10px] uppercase tracking-[0.3em] text-gray-600 font-bold">
                DESENVOLVIDO POR FLOW SYSTEM
              </p>
            </div>
          </>
        ) : variant === "invite" ? (
          <>
            <img
              src={heroImg}
              alt=""
              className="absolute inset-0 w-full h-full object-cover opacity-40"
            />
            <div className="absolute inset-0 bg-gradient-to-br from-[#050505]/90 via-[#050505]/40 to-[#050505]/95" />
            <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_center,rgba(249,115,22,0.15),transparent_70%)]" />
            <div className="relative z-10 h-full flex flex-col justify-between p-12">
              <div className="space-y-8">
                <FadeIn className="max-w-md">
                  <FightFlowLogo className="h-24 mb-6" />
                  <h1 className="text-4xl font-bold text-white mb-4 leading-tight">
                    A nova era da gestão de lutas chegou.
                  </h1>
                  <p className="text-slate-400 text-lg leading-relaxed">
                    Potencialize seu Unidade com ferramentas pensadas por quem entende do
                    modalidades ativas.
                  </p>
                </FadeIn>
                <div className="grid gap-4">
                  {inviteFeatures.map((item, index) => (
                    <FadeIn key={item.text} delay={0.2 + index * 0.1}>
                      <div className="flex items-center gap-3 bg-[#0F0F0F]/60 backdrop-blur-xl p-4 rounded-2xl border border-white/5 w-fit shadow-2xl">
                        <item.icon className={cn("w-5 h-5", item.color)} />
                        <span className="text-sm font-semibold text-slate-200">{item.text}</span>
                      </div>
                    </FadeIn>
                  ))}
                </div>
              </div>
              <p className="text-[10px] text-slate-500 font-bold uppercase tracking-widest">
                © {new Date().getFullYear()} FitFlow
              </p>
            </div>
          </>
        ) : (
          <>
            <img src={heroImg} alt="" className="absolute inset-0 w-full h-full object-cover" />
            <div className="absolute inset-0 bg-linear-to-br from-background/50 via-background/30 to-background/90" />
            <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_bottom_left,oklch(0.78_0.16_78/0.18),transparent_60%)]" />
            <div className="relative z-10 h-full flex flex-col justify-between p-12 xl:p-16">
              <Link href="/" className="flex items-center gap-2 group w-fit">
                <span className="grid place-items-center w-9 h-9 rounded-md bg-linear-to-br from-primary to-(--gold-glow) text-primary-foreground shadow-glow">
                  <Flame className="w-5 h-5" />
                </span>
                <span className="font-display text-2xl tracking-wider uppercase">
                  Fight<span className="text-gradient-gold">Flow</span>
                </span>
              </Link>
              <FadeIn className="max-w-lg">
                <span className="inline-block text-xs uppercase tracking-[0.3em] text-primary mb-4">
                  Gestão de Combate
                </span>
                <h2 className="font-display text-5xl xl:text-6xl uppercase leading-[0.95]">
                  Sua jornada
                  <br />
                  <span className="text-gradient-gold">continua aqui</span>
                </h2>
                <p className="mt-6 text-muted-foreground text-lg leading-relaxed">
                  Gerencie alunos, planos e financeiro em uma plataforma feita por quem entende de
                  luta.
                </p>
              </FadeIn>
              <p className="text-xs uppercase tracking-widest text-muted-foreground">
                Forjado para o sucesso do seu Unidade
              </p>
            </div>
          </>
        )}
      </div>

      <div
        className={cn(
          "relative flex flex-col overflow-y-auto bg-[#050505]",
          variant === "unidade" ? "min-h-dvh lg:h-full" : "h-full min-h-dvh",
        )}
        style={{ "--auth-primary": primaryColor } as React.CSSProperties}
      >
        <AuthPremiumBackground primaryColor={primaryColor} />

        {backLink && (
          <Link
            href={backLink.href}
            className="absolute top-6 left-6 z-10 inline-flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground transition"
          >
            {backLink.label}
          </Link>
        )}

        <FadeIn
          className={cn(
            "relative z-10 flex flex-1 flex-col max-w-xl mx-auto w-full",
            variant === "unidade"
              ? "justify-center px-6 pt-safe-min-md pb-safe-min-lg sm:p-12 lg:p-16"
              : "justify-center p-6 sm:p-12 lg:p-16",
          )}
        >
          {formHeader ??
            (variant === "unidade" && (ctLogo || ctName) ? (
              <div className="mb-8 flex justify-center lg:mb-10 lg:justify-start">
                {ctLogo ? (
                  <img src={ctLogo} alt={ctName} className="h-20 w-auto object-contain lg:h-24" />
                ) : (
                  <div
                    className="flex h-20 w-20 items-center justify-center rounded-3xl text-white shadow-2xl ring-2 ring-white/10 lg:h-24 lg:w-24 lg:ring-0"
                    style={{
                      background: `linear-gradient(135deg, ${primaryColor} 0%, #FF9200 100%)`,
                      boxShadow: `0 8px 32px ${primaryColor}30`,
                    }}
                  >
                    <Flame className="h-10 w-10 lg:h-12 lg:w-12" />
                  </div>
                )}
              </div>
            ) : variant === "invite" ? (
              <div className="mb-8 flex flex-col items-center lg:hidden">
                <Link href="/">
                  <FightFlowLogo className="auth-logo-glow h-20" />
                </Link>
              </div>
            ) : variant === "platform" ? (
              <div className="mb-8 flex justify-center lg:justify-start">
                <Link href="/">
                  <FightFlowLogo className="auth-logo-glow h-16 sm:h-20" alt="FitFlow" />
                </Link>
              </div>
            ) : null)}

          <div
            className={cn(
              "mb-8 space-y-2",
              (variant === "invite" || variant === "platform") && "text-center lg:text-left",
              variant === "unidade" && "text-center lg:text-left",
            )}
          >
            <h2
              className={cn(
                "text-2xl sm:text-3xl font-black uppercase tracking-tight text-gradient-metallic",
                variant === "unidade" && "text-xl sm:text-2xl md:text-3xl lg:text-4xl",
              )}
            >
              {title}
            </h2>

            {subtitle && (
              <p
                className={cn(
                  "text-sm text-white/60",
                  variant === "invite" && "font-medium",
                  variant === "unidade" && "text-center lg:text-left",
                )}
              >
                {subtitle}
              </p>
            )}
          </div>

          {children}

          {footer && <div className="mt-8">{footer}</div>}
        </FadeIn>
      </div>
    </div>
  );
}
