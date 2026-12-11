import { motion } from "motion/react";

const boxe = "/images/forja/mod-boxe.jpg";
const crossfit = "/images/forja/mod-crossfit.jpg";
const cycle = "/images/forja/mod-cycle.jpg";
const musculacao = "/images/forja/mod-musculacao.jpg";
import { CardSpotlight } from "@/components/aceternity/spotlight";
import { SectionTitle, TextGenerate } from "@/components/aceternity/text-effects";

const items = [
  {
    image: musculacao,
    title: "Musculação",
    text: "Periodização individual, avaliação a cada 8 semanas e acompanhamento em sala.",
  },
  {
    image: crossfit,
    title: "Cross Training",
    text: "Aulas em turmas pequenas, WOD diário e progressão técnica de levantamento.",
  },
  {
    image: boxe,
    title: "Boxe & Muay Thai",
    text: "Do fundamento ao sparring. Condicionamento brutal com técnica de verdade.",
  },
  {
    image: cycle,
    title: "Indoor Cycle",
    text: "Sala imersiva, potência medida em watts e playlists que não deixam parar.",
  },
];

export function Modalidades() {
  return (
    <section id="modalidades" className="relative py-24 lg:py-32">
      <div className="mx-auto max-w-7xl px-5 lg:px-10">
        <div className="flex flex-col gap-8 lg:flex-row lg:items-end lg:justify-between">
          <SectionTitle kicker="O que rola aqui" title={"Escolha o seu\ncampo de batalha"} />
          <p className="max-w-sm text-sm text-muted-foreground">
            <TextGenerate text="Quatro modalidades, um só padrão: técnica acima de tudo e um coach olhando para você em cada série." />
          </p>
        </div>

        <div className="mt-16 grid gap-5 sm:grid-cols-2 lg:grid-cols-4">
          {items.map((item, i) => (
            <motion.div
              key={item.title}
              initial={{ opacity: 0, y: 60 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true, margin: "-60px" }}
              transition={{ duration: 0.7, delay: i * 0.1, ease: [0.16, 1, 0.3, 1] }}
            >
              <CardSpotlight className="h-full">
                <div className="relative aspect-4/5 overflow-hidden">
                  <img
                    src={item.image}
                    alt={`Área de ${item.title} da academia`}
                    loading="lazy"
                    width={1024}
                    height={1280}
                    className="size-full scale-105 object-cover transition-transform duration-[1.2s] ease-out group-hover:scale-125"
                  />
                  <div className="absolute inset-0 bg-gradient-to-t from-background via-background/30 to-transparent" />
                  <div className="absolute inset-x-0 bottom-0 z-20 p-6">
                    <span className="font-display text-xs tracking-[0.3em] text-primary">
                      0{i + 1}
                    </span>
                    <h3 className="mt-2 font-display text-2xl">{item.title}</h3>
                    <p className="mt-3 max-h-0 overflow-hidden text-sm text-muted-foreground opacity-0 transition-all duration-500 group-hover:max-h-32 group-hover:opacity-100">
                      {item.text}
                    </p>
                  </div>
                </div>
              </CardSpotlight>
            </motion.div>
          ))}
        </div>
      </div>
    </section>
  );
}
