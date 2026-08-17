import { ArrowRight, Check, Sparkles } from "lucide-react";
import { Button } from "@/components/ui/button";
import { useLocation } from "wouter";
import { scrollToMainLandingSection } from "@/lib/mainLandingNav";
import { PublicHeroEnter, LandingCTA } from "@/components/public";
import { navigateToAppFlutter } from "@/lib/appFlutterUrl";

export function Hero() {
  const [, setLocation] = useLocation();

  return (
    <section
      id="top"
      className="relative overflow-hidden pt-32 pb-20 md:pt-40 md:pb-32 bg-background"
    >
      <div className="absolute inset-0 grid-bg opacity-30 pointer-events-none" aria-hidden />

      <div className="absolute -right-[10%] top-[10%] w-[120%] max-w-[1200px] rotate-[-8deg] opacity-60 pointer-events-none lg:w-[80%]">
        <img src="/hero.svg" alt="" className="w-full h-auto rounded-[3rem] shadow-2xl " />
        <div className="absolute inset-0 bg-gradient-to-r from-background via-background/20 to-transparent" />
      </div>

      <div className="relative z-10 mx-auto max-w-7xl px-4 md:px-8">
        <div className="max-w-3xl">
          <PublicHeroEnter>
            <div className="mb-6 inline-flex items-center gap-2 rounded-full border border-primary/10 bg-primary-soft px-3 py-1.5 text-xs font-bold uppercase tracking-wider text-primary backdrop-blur">
              <Sparkles className="h-3.5 w-3.5 text-primary" />
              Plataforma completa para Unidades e academias de luta
            </div>

            <h1
              className="font-bold leading-[1.05] tracking-tight uppercase"
              style={{ fontSize: "clamp(2.4rem, 6vw, 4.5rem)" }}
            >
              DO TATAME AO FINANCEIRO —{" "}
              <span className="text-gradient-primary">TUDO EM UM SÓ SISTEMA</span>
            </h1>

            <p className="mt-6 text-base text-muted-foreground md:text-lg">
              Alunos · financeiro · site · eventos. Automatize a gestão do seu Unidade e foque no
              que importa: o treino.
            </p>

            <div className="mt-8 flex flex-col gap-3 sm:flex-row sm:items-center">
              <LandingCTA
                size="lg"
                className="bg-primary text-black hover:bg-primary-hover btn-glow group h-12 border-0 px-7 text-base font-bold rounded-xl"
                onClick={() => navigateToAppFlutter()}
              >
                Começar Teste Grátis de 14 dias
                <ArrowRight className="ml-2 h-4 w-4 transition-transform group-hover:translate-x-1" />
              </LandingCTA>
              <Button
                variant="ghost"
                size="lg"
                className="h-12 text-base bg-secondary text-foreground hover:bg-card rounded-xl"
                onClick={() => scrollToMainLandingSection("#produto")}
              >
                Ver demonstração
              </Button>
            </div>

            <div className="mt-6 flex flex-wrap items-center gap-x-6 gap-y-2 text-sm text-muted-foreground">
              {["Sem cartão de crédito", "Setup em 5 minutos", "Suporte humano"].map((t) => (
                <div key={t} className="flex items-center gap-1.5 font-medium">
                  <Check className="h-4 w-4 text-success" />
                  {t}
                </div>
              ))}
            </div>
          </PublicHeroEnter>
        </div>

        <div className="mt-20 grid grid-cols-2 gap-4 md:grid-cols-4">
          {[
            { k: "16+", v: "módulos integrados", c: "gestão completa", color: "text-primary" },
            { k: "5min", v: "setup completo", c: "onboarding guiado", color: "text-success" },
            { k: "40%", v: "menos inadimplência", c: "cobrança automática", color: "text-warning" },
            {
              k: "24/7",
              v: "matrículas online",
              c: "link público de cadastro",
              color: "text-info",
            },
          ].map((s) => (
            <div
              key={s.v}
              className="rounded-2xl bg-card p-5 shadow-card transition-all hover:border-primary/30"
            >
              <div className="text-xs font-bold uppercase tracking-[0.05em] text-muted-foreground mb-1">
                {s.v}
              </div>
              <div className={`text-2xl font-extrabold md:text-3xl ${s.color}`}>{s.k}</div>
              <div className="mt-2 text-[11px] font-medium text-muted-foreground/80">{s.c}</div>
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}
