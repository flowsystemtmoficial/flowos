import { Quote } from "lucide-react";

import { Marquee } from "@/components/aceternity/marquee";
import { SectionTitle } from "@/components/aceternity/text-effects";

const rowOne = [
  { name: "Camila R.", role: "Aluna há 3 anos", text: "Perdi 22kg e ganhei o hábito. O acompanhamento é de outro nível." },
  { name: "Diego M.", role: "Cross Training", text: "Nunca tinha levantado com técnica. Aqui corrigiram tudo em duas semanas." },
  { name: "Fernanda L.", role: "Boxe", text: "Saio de cada aula exausta e feliz. Virou meu terapia semanal." },
];

const rowTwo = [
  { name: "Rafael S.", role: "Musculação", text: "Estrutura impecável e nunca fico esperando equipamento." },
  { name: "Bruna A.", role: "Indoor Cycle", text: "A sala imersiva é surreal, parece show. Vicia." },
  { name: "Marcelo T.", role: "Elite", text: "O personal montou um plano que respeitou minha lesão no ombro." },
];

function Card({ name, role, text }: { name: string; role: string; text: string }) {
  return (
    <figure className="mx-3 w-[320px] shrink-0 border border-border bg-surface p-6 transition-colors duration-300 hover:border-primary/60 sm:w-[380px]">
      <Quote className="size-6 text-primary" />
      <blockquote className="mt-4 text-sm leading-relaxed text-foreground">
        “{text}”
      </blockquote>
      <figcaption className="mt-6 border-t border-border pt-4">
        <span className="block text-sm font-semibold">{name}</span>
        <span className="text-xs tracking-wider text-muted-foreground uppercase">{role}</span>
      </figcaption>
    </figure>
  );
}

export function Depoimentos() {
  return (
    <section className="relative overflow-hidden border-y border-border bg-surface/40 py-24 lg:py-32">
      <div className="mx-auto max-w-7xl px-5 lg:px-10">
        <SectionTitle kicker="Quem treina, fala" title="Resultado tem nome e rosto" />
      </div>

      <div className="mt-14 space-y-6 [mask-image:linear-gradient(to_right,transparent,black_12%,black_88%,transparent)]">
        <Marquee speed={44}>
          {rowOne.map((item) => (
            <Card key={item.name} {...item} />
          ))}
        </Marquee>
        <Marquee speed={52} reverse>
          {rowTwo.map((item) => (
            <Card key={item.name} {...item} />
          ))}
        </Marquee>
      </div>
    </section>
  );
}
