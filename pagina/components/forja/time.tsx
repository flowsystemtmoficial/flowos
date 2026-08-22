import { motion } from "motion/react";

const coach1 = "/images/forja/coach-1.jpg";
const coach2 = "/images/forja/coach-2.jpg";
const coach3 = "/images/forja/coach-3.jpg";
import { SectionTitle } from "@/components/aceternity/text-effects";

const coaches = [
  { image: coach1, name: "Léo Andrade", role: "Head coach · Força", cref: "CREF 018342-G/SP" },
  { image: coach2, name: "Nina Duarte", role: "Cross & Condicionamento", cref: "CREF 024118-G/SP" },
  { image: coach3, name: "Ivan Costa", role: "Boxe & Muay Thai", cref: "CREF 031007-G/SP" },
];

export function Time() {
  return (
    <section id="time" className="relative py-24 lg:py-32">
      <div className="mx-auto max-w-7xl px-5 lg:px-10">
        <SectionTitle kicker="Time técnico" title="Quem vai puxar você" />

        <div className="mt-16 grid gap-6 md:grid-cols-3">
          {coaches.map((coach, i) => (
            <motion.article
              key={coach.name}
              initial={{ opacity: 0, y: 80, rotate: i % 2 ? 1.5 : -1.5 }}
              whileInView={{ opacity: 1, y: 0, rotate: 0 }}
              viewport={{ once: true, margin: "-70px" }}
              transition={{ duration: 0.8, delay: i * 0.14, ease: [0.16, 1, 0.3, 1] }}
              className="group relative overflow-hidden border border-border"
            >
              <img
                src={coach.image}
                alt={`${coach.name}, ${coach.role}`}
                loading="lazy"
                width={768}
                height={1024}
                className="aspect-3/4 w-full object-cover grayscale transition-all duration-700 group-hover:scale-105 group-hover:grayscale-0"
              />
              <div className="absolute inset-0 bg-gradient-to-t from-background via-transparent to-transparent" />
              <div className="absolute inset-x-0 bottom-0 p-6">
                <h3 className="font-display text-2xl">{coach.name}</h3>
                <p className="text-sm text-primary">{coach.role}</p>
                <p className="mt-1 text-[0.65rem] tracking-[0.2em] text-muted-foreground uppercase">
                  {coach.cref}
                </p>
              </div>
            </motion.article>
          ))}
        </div>
      </div>
    </section>
  );
}
