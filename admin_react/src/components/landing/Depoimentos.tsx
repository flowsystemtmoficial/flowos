import { Quote, Star } from "lucide-react";
import { LandingImage } from "./LandingImage";
import { cn } from "@/lib/utils";
import { StaggerItem } from "@/components/motion";
import { PublicSection, PublicSectionHeader } from "@/components/public";

interface DepoimentosProps {
  data?: Array<{
    name: string;
    title?: string;
    text: string;
    role: string;
    image?: string;
    rating?: number;
  }>;
}

export function Depoimentos({ data }: DepoimentosProps) {
  const reviews = data && Array.isArray(data) && data.length > 0 ? data : defaultReviews;

  return (
    <PublicSection className="py-24 lg:py-32 bg-card/40">
      <PublicSectionHeader
        eyebrow="Depoimentos"
        title={
          <>
            Quem treina <span className="text-gradient-gold">recomenda.</span>
          </>
        }
        titleClassName="font-display text-5xl lg:text-7xl uppercase leading-none"
      />

      <div className="grid md:grid-cols-3 gap-6">
        {reviews.map((r, i) => (
          <StaggerItem
            key={`${r.name}-${i}`}
            index={i}
            step={0.1}
            className="relative p-8 rounded-lg border border-border/60 bg-background/40 hover:border-primary/40 transition card-hover-glow"
          >
            <blockquote>
              <Quote className="w-10 h-10 text-primary/30" />

              {r.title && (
                <h3 className="mt-4 font-display text-lg uppercase tracking-tight text-primary">
                  {r.title}
                </h3>
              )}

              <p className={cn("text-foreground/90 leading-relaxed", r.title ? "mt-2" : "mt-4")}>
                "{r.text}"
              </p>
              <footer className="mt-6 pt-6 border-t border-border/60">
                <div className="flex items-center gap-4">
                  {r.image && (
                    <div className="h-12 w-12 rounded-full overflow-hidden border border-primary/20">
                      <LandingImage
                        src={r.image}
                        alt={r.name}
                        className="w-full h-full object-cover"
                      />
                    </div>
                  )}
                  <div>
                    <div className="flex items-center gap-1 mb-1 text-primary">
                      {Array.from({ length: 5 }).map((_, k) => (
                        <Star
                          key={k}
                          className={cn(
                            "w-4 h-4",
                            k < (r.rating || 5) ? "fill-current" : "text-muted opacity-30",
                          )}
                        />
                      ))}
                    </div>
                    <div className="font-display text-lg uppercase tracking-wider">{r.name}</div>
                    <div className="text-xs uppercase tracking-widest text-muted-foreground">
                      {r.role}
                    </div>
                  </div>
                </div>
              </footer>
            </blockquote>
          </StaggerItem>
        ))}
      </div>
    </PublicSection>
  );
}

const defaultReviews: NonNullable<DepoimentosProps["data"]> = [
  {
    name: "Lucas Pereira",
    role: "Aluno · Faixa Roxa BJJ",
    text: "Mudou minha vida. Cheguei sedentário, hoje compito faixa roxa e venho com a família. O ambiente é fora de série.",
  },
  {
    name: "Mariana Costa",
    role: "Aluna · Muay Thai",
    text: "Procurei várias academias antes. A Vanguarda é a única que me fez sentir respeitada e acolhida desde o primeiro dia.",
  },
  {
    name: "Eduardo 'Cabeção'",
    role: "Atleta profissional MMA",
    text: "Ganhei meu primeiro cinturão treinando aqui. A equipe técnica é nível mundial — não troco por nada.",
  },
];
