import { motion } from "framer-motion";
import { Clock, Info } from "lucide-react";
import { SectionHeading } from "@/components/honra/section-heading";

const SCHEDULE = [
  {
    modalidade: "Jiu-Jitsu",
    dias: ["Seg", "Qua", "Sex"],
    horarios: ["07:00", "19:00", "20:30"],
  },
  {
    modalidade: "Muay Thai",
    dias: ["Ter", "Qui", "Sáb"],
    horarios: ["06:30", "18:00", "19:30"],
  },
  {
    modalidade: "Boxe",
    dias: ["Seg", "Qua", "Sex"],
    horarios: ["18:00", "19:30"],
  },
  {
    modalidade: "MMA",
    dias: ["Ter", "Qui"],
    horarios: ["20:00"],
  },
  {
    modalidade: "Kids (6–12 anos)",
    dias: ["Ter", "Qui"],
    horarios: ["17:00"],
  },
];

export function Schedule() {
  return (
    <section id="horarios" className="relative py-24 md:py-36">
      <div className="mx-auto max-w-5xl px-5 md:px-8">
        <SectionHeading
          overline="Grade semanal"
          title="Escolha seu"
          highlight="horário de guerra."
          description="Turmas separadas por nível: iniciante, intermediário e competição. Chegue 15 minutos antes para o alongamento."
        />

        <div className="mt-14 overflow-hidden rounded-2xl border border-border">
          {SCHEDULE.map((row, i) => (
            <motion.div
              key={row.modalidade}
              initial={{ opacity: 0, x: -32 }}
              whileInView={{ opacity: 1, x: 0 }}
              viewport={{ once: true, margin: "-40px" }}
              transition={{ duration: 0.55, delay: i * 0.08 }}
              className="group grid items-center gap-4 border-b border-border bg-card/50 px-6 py-6 transition-colors duration-300 last:border-b-0 hover:bg-accent/60 md:grid-cols-[1fr_auto_auto] md:px-8"
            >
              <h3 className="font-display text-xl tracking-wider text-foreground uppercase transition-colors duration-300 group-hover:text-primary md:text-2xl">
                {row.modalidade}
              </h3>
              <div className="flex flex-wrap gap-1.5">
                {row.dias.map((dia) => (
                  <span
                    key={dia}
                    className="rounded-md border border-border bg-background/70 px-2.5 py-1 text-[10px] font-semibold tracking-[0.15em] text-muted-foreground uppercase"
                  >
                    {dia}
                  </span>
                ))}
              </div>
              <div className="flex flex-wrap items-center gap-2 text-sm text-foreground/85">
                <Clock className="h-4 w-4 text-primary" />
                {row.horarios.join("  •  ")}
              </div>
            </motion.div>
          ))}
        </div>

        <motion.p
          initial={{ opacity: 0 }}
          whileInView={{ opacity: 1 }}
          viewport={{ once: true }}
          transition={{ duration: 0.6, delay: 0.4 }}
          className="mt-6 flex items-center justify-center gap-2 text-center text-sm text-muted-foreground"
        >
          <Info className="h-4 w-4 shrink-0 text-primary" />
          Primeira aula experimental gratuita em qualquer modalidade — sem
          compromisso.
        </motion.p>
      </div>
    </section>
  );
}
