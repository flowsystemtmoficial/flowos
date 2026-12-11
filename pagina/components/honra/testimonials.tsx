import { SectionHeading } from "@/components/honra/section-heading";
import { InfiniteMovingCards } from "@/components/ui/infinite-moving-cards";

const TESTIMONIALS = [
  {
    quote:
      "Entrei para perder peso e encontrei uma família. Perdi 18kg e ganhei uma disciplina que carrego para minha vida inteira.",
    name: "Rafael Mota",
    title: "Aluno de Muay Thai há 3 anos",
  },
  {
    quote:
      "O nível técnico dos professores é absurdo. Cada aula é um detalhe novo que muda o seu jogo completamente.",
    name: "Juliana Freitas",
    title: "Faixa roxa de Jiu-Jitsu",
  },
  {
    quote:
      "Meu filho tinha vergonha até de falar em público. Hoje lidera a turma kids e só tira nota boa na escola.",
    name: "Carla Nogueira",
    title: "Mãe de aluno do programa kids",
  },
  {
    quote:
      "Já treinei em vários CTs pelo Brasil. A estrutura e o ambiente do HONRA são de outro planeta.",
    name: "Diego Sales",
    title: "Aluno de MMA",
  },
  {
    quote:
      "Aos 42 anos achei que era tarde para começar. Os mestres me provam o contrário todos os dias.",
    name: "André Lima",
    title: "Aluno de Boxe há 2 anos",
  },
  {
    quote:
      "Aqui não se formam apenas lutadores, se formam pessoas melhores. O nome do CT faz jus ao que se vive aqui dentro.",
    name: "Beatriz Rocha",
    title: "Aluna de Jiu-Jitsu",
  },
];

export function Testimonials() {
  return (
    <section
      id="depoimentos"
      className="relative overflow-hidden border-t border-border bg-secondary/30 py-24 md:py-36"
    >
      <div className="mx-auto max-w-7xl px-5 md:px-8">
        <SectionHeading
          overline="Vozes do tatame"
          title="Quem treina,"
          highlight="recomenda."
          align="center"
        />
      </div>
      <div className="mt-14">
        <InfiniteMovingCards items={TESTIMONIALS} speed="slow" />
      </div>
    </section>
  );
}
