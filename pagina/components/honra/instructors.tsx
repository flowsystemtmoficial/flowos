import { motion } from "framer-motion";
import { SectionHeading } from "@/components/honra/section-heading";
const coach1 = "/images/honra/coach-1.jpg";
const coach2 = "/images/honra/coach-2.jpg";
const coach3 = "/images/honra/coach-3.jpg";

const COACHES = [
  {
    image: coach1,
    name: "Mestre Ricardo Sombra",
    role: "Fundador • Jiu-Jitsu",
    detail: "Faixa preta 5º grau • 30 anos de tatame",
  },
  {
    image: coach2,
    name: "Profª. Larissa Falcão",
    role: "Muay Thai",
    detail: "Ex-campeã nacional • 42 lutas profissionais",
  },
  {
    image: coach3,
    name: "Prof. Caio Ferraz",
    role: "MMA • Boxe",
    detail: "Cartel profissional 14-2 • Head coach de MMA",
  },
];

export function Instructors() {
  return (
    <section id="equipe" className="relative py-24 md:py-36">
      <div className="mx-auto max-w-7xl px-5 md:px-8">
        <SectionHeading
          overline="Os mestres"
          title="Quem te leva"
          highlight="ao próximo nível."
          description="Campeões dentro dos ringues e, acima de tudo, professores obcecados pela evolução de cada aluno."
          align="center"
        />

        <div className="mt-16 grid gap-8 md:grid-cols-3">
          {COACHES.map((coach, i) => (
            <motion.article
              key={coach.name}
              initial={{ opacity: 0, y: 56 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true, margin: "-60px" }}
              transition={{
                duration: 0.75,
                delay: i * 0.15,
                ease: [0.22, 1, 0.36, 1],
              }}
              whileHover={{ y: -10 }}
              className="group relative overflow-hidden rounded-2xl border border-border bg-card transition-all duration-500 hover:border-primary/50 hover:glow-primary"
            >
              <div className="relative h-[380px] overflow-hidden">
                <img
                  src={coach.image}
                  alt={`Retrato de ${coach.name}`}
                  loading="lazy"
                  width={768}
                  height={768}
                  className="h-full w-full object-cover object-top transition-transform duration-700 ease-out group-hover:scale-108"
                />
                <div className="absolute inset-0 bg-gradient-to-t from-card via-transparent to-transparent" />
              </div>
              <div className="relative p-6">
                <span className="absolute top-0 right-6 left-6 h-px origin-left scale-x-0 bg-primary transition-transform duration-500 group-hover:scale-x-100" />
                <p className="text-[10px] font-semibold tracking-[0.3em] text-primary uppercase">
                  {coach.role}
                </p>
                <h3 className="mt-2 font-display text-2xl tracking-wide text-foreground uppercase">
                  {coach.name}
                </h3>
                <p className="mt-1.5 text-sm text-muted-foreground">
                  {coach.detail}
                </p>
              </div>
            </motion.article>
          ))}
        </div>
      </div>
    </section>
  );
}
