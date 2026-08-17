import { Check } from "lucide-react";
import { Button } from "@/components/ui/button";
import { StaggerItem, FadeIn } from "@/components/motion";
import { PublicSection, PublicSectionHeader } from "@/components/public";

interface PlanosProps {
  data?: Array<{
    name: string;
    price: string | number;
    description: string;
    features?: string[];
    highlight?: boolean;
    type?: "monthly" | "daily";
  }>;
}

export function Planos({ data }: PlanosProps) {
  const items =
    data && Array.isArray(data) && data.length > 0
      ? data
      : [
          {
            name: "Iniciante",
            price: "189",
            description: "Para quem está começando.",
            features: [
              "1 modalidade à escolha",
              "Até 3 treinos/semana",
              "Avaliação física inicial",
              "Sem fidelidade",
            ],
            type: "monthly" as const,
          },
          {
            name: "Completo",
            price: "289",
            description: "O preferido dos nossos alunos.",
            features: [
              "Todas as modalidades",
              "Treinos ilimitados",
              "Acompanhamento técnico",
              "Acesso à sala de força",
              "Brinde kit Vanguarda",
            ],
            highlight: true,
            type: "monthly" as const,
          },
          {
            name: "Competidor",
            price: "459",
            description: "Time de competição.",
            features: [
              "Todas as modalidades",
              "Treinos privados (2x/mês)",
              "Plano de força & condicionamento",
              "Suporte em campeonatos",
              "Camp pré-luta",
            ],
            type: "monthly" as const,
          },
        ];

  return (
    <PublicSection id="planos" className="py-24 lg:py-32">
      <PublicSectionHeader
        align="center"
        eyebrow="Planos"
        title={
          <>
            Escolha seu <span className="text-gradient-gold">caminho</span>
          </>
        }
        description="Sem taxa de matrícula. Cancele quando quiser."
        titleClassName="font-display text-5xl lg:text-7xl uppercase leading-none"
        descriptionClassName="text-lg"
      />

      <div className="grid md:grid-cols-3 gap-6 max-w-6xl mx-auto">
        {items.map((p, i) => (
          <StaggerItem
            key={p.name}
            index={i}
            step={0.1}
            className={`relative p-8 rounded-2xl border transition card-hover-glow card-accent-top ${
              p.highlight
                ? "border-primary bg-gradient-to-b from-primary/10 to-transparent shadow-glow lg:scale-105"
                : "border-border/60 bg-card/40 hover:border-primary/40"
            }`}
          >
            {p.highlight && (
              <span className="absolute -top-3 left-1/2 -translate-x-1/2 px-4 py-1 bg-primary text-primary-foreground text-xs font-bold uppercase tracking-widest rounded-full">
                Mais escolhido
              </span>
            )}
            <div className="flex justify-between items-start">
              <h3 className="font-display text-3xl uppercase tracking-wider">{p.name}</h3>
              {p.type && (
                <span
                  className={`text-[10px] font-black uppercase tracking-widest px-1.5 py-0.5 rounded ${
                    p.type === "daily"
                      ? "bg-blue-500/10 text-blue-400 border border-blue-500/20"
                      : "bg-primary/10 text-primary border border-primary/20"
                  }`}
                >
                  {p.type === "daily" ? "Diário" : "Mensal"}
                </span>
              )}
            </div>
            <p className="mt-1 text-sm text-muted-foreground">{p.description}</p>

            <div className="mt-6 flex items-baseline gap-2">
              <span className="text-sm text-muted-foreground">R$</span>
              <span className="font-display text-6xl text-gradient-gold leading-none">
                {p.price}
              </span>
              <span className="text-sm text-muted-foreground">
                /{p.type === "daily" ? "dia" : "mês"}
              </span>
            </div>

            <ul className="mt-8 space-y-3">
              {p.features?.map((f) => (
                <li key={f} className="flex items-start gap-3 text-sm">
                  <Check className="w-4 h-4 text-primary mt-0.5 shrink-0" />
                  <span>{f}</span>
                </li>
              ))}
            </ul>
          </StaggerItem>
        ))}
      </div>

      <FadeIn delay={0.3} className="mt-16 flex justify-center">
        <Button
          asChild
          size="lg"
          className="h-14 px-12 text-lg font-bold shadow-glow btn-primary-glow group"
        >
          <a href="#cta" className="flex items-center gap-2">
            Começar agora
          </a>
        </Button>
      </FadeIn>
    </PublicSection>
  );
}
