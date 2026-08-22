import { useRef } from "react";
import { motion, useScroll, useTransform } from "framer-motion";
import { Flame, Shield, Trophy, Users } from "lucide-react";
import { SectionHeading } from "@/components/honra/section-heading";
const aboutGym = "/images/honra/about-gym.jpg";

const VALUES = [
  {
    icon: Shield,
    title: "Respeito acima de tudo",
    text: "O tatame é sagrado. Aqui, ego fica na porta e hierarquia se conquista com suor.",
  },
  {
    icon: Flame,
    title: "Intensidade diária",
    text: "Cada treino é uma batalha contra a sua versão de ontem. Ninguém sai o mesmo.",
  },
  {
    icon: Users,
    title: "Irmandade",
    text: "Quem treina junto, sangra junto, vence junto. Sua equipe é sua segunda família.",
  },
  {
    icon: Trophy,
    title: "Mentalidade campeã",
    text: "Títulos são consequência. O que construímos é a cabeça de quem nunca desiste.",
  },
];

export function About() {
  const ref = useRef<HTMLElement>(null);
  const { scrollYProgress } = useScroll({
    target: ref,
    offset: ["start end", "end start"],
  });
  const imgY = useTransform(scrollYProgress, [0, 1], [70, -70]);

  return (
    <section
      id="sobre"
      ref={ref}
      className="relative overflow-hidden border-t border-border bg-secondary/30 py-24 md:py-36"
    >
      <span
        aria-hidden
        className="text-outline pointer-events-none absolute top-10 right-0 hidden text-[14rem] leading-none font-bold select-none xl:block"
      >
        道場
      </span>

      <div className="mx-auto grid max-w-7xl items-center gap-14 px-5 md:px-8 lg:grid-cols-2 lg:gap-20">
        {/* Parallax image */}
        <motion.div
          initial={{ opacity: 0, x: -48 }}
          whileInView={{ opacity: 1, x: 0 }}
          viewport={{ once: true, margin: "-100px" }}
          transition={{ duration: 0.9, ease: [0.22, 1, 0.36, 1] }}
          className="relative"
        >
          <div className="absolute -top-4 -left-4 h-full w-full rounded-2xl border border-primary/40" />
          <div className="relative h-[420px] overflow-hidden rounded-2xl md:h-[540px]">
            <motion.img
              src={aboutGym}
              alt="Interior do HONRA CT com sacos de pancada sob luz vermelha"
              loading="lazy"
              width={1280}
              height={900}
              style={{ y: imgY }}
              className="h-[120%] w-full scale-110 object-cover"
            />
            <div className="absolute inset-0 bg-gradient-to-t from-background/60 to-transparent" />
          </div>
          <div className="absolute -bottom-6 -right-4 rounded-xl border border-border bg-card px-6 py-4 glow-primary md:right-8">
            <p className="font-display text-3xl text-primary">2009</p>
            <p className="text-[10px] tracking-[0.25em] text-muted-foreground uppercase">
              Fundação em Fortaleza
            </p>
          </div>
        </motion.div>

        {/* Copy */}
        <div>
          <SectionHeading
            overline="O dojo"
            title="Mais que uma academia,"
            highlight="uma família."
          />
          <motion.p
            initial={{ opacity: 0, y: 24 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true, margin: "-80px" }}
            transition={{ duration: 0.6, delay: 0.2 }}
            className="mt-6 leading-relaxed text-muted-foreground"
          >
            Fundado em 2009 no coração de Fortaleza, o HONRA CT nasceu de um
            tatame alugado e de uma certeza: artes marciais transformam vidas.
            Hoje são 800m² de estrutura, ringue, octógono e uma equipe de
            mestres que já subiu nos maiores palcos do país — mas o ritual
            continua o mesmo do primeiro dia.
          </motion.p>

          <div className="mt-10 grid gap-6 sm:grid-cols-2">
            {VALUES.map((value, i) => (
              <motion.div
                key={value.title}
                initial={{ opacity: 0, y: 28 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true, margin: "-60px" }}
                transition={{ duration: 0.55, delay: 0.1 + i * 0.1 }}
                className="group rounded-xl border border-border bg-card/60 p-5 transition-colors duration-300 hover:border-primary/40"
              >
                <value.icon className="h-6 w-6 text-primary transition-transform duration-300 group-hover:scale-110" />
                <h3 className="mt-3 font-display text-base tracking-wider text-foreground uppercase">
                  {value.title}
                </h3>
                <p className="mt-1.5 text-sm leading-relaxed text-muted-foreground">
                  {value.text}
                </p>
              </motion.div>
            ))}
          </div>
        </div>
      </div>
    </section>
  );
}
