import { motion } from "framer-motion";
import { Star } from "lucide-react";

const items = [
  {
    quote:
      "Reduzi a inadimplência em 45% no primeiro mês. O lembrete automático via WhatsApp foi um divisor de águas.",
    name: "Rafael Souza",
    role: "Dono · Unidade Pantera Negra (BJJ)",
  },
  {
    quote:
      "Em 1 hora meu Unidade estava online com site profissional. Já fechei 7 matrículas vindas do Google.",
    name: "Camila Andrade",
    role: "CEO · Andrade Muay Thai",
  },
  {
    quote:
      "Finalmente entendi de onde vem meu faturamento. Os KPIs me mostraram qual modalidade dá mais lucro.",
    name: "Lucas Mendes",
    role: "Gestor · Elite Fight Center",
  },
];

export function Testimonials() {
  return (
    <section id="depoimentos" className="relative py-24 md:py-32">
      <div className="mx-auto max-w-7xl px-4 md:px-8">
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ duration: 0.5 }}
          className="mx-auto max-w-2xl text-center"
        >
          <h2 className="text-3xl font-bold md:text-5xl">
            Quem usa, <span className="text-gradient-primary">não larga.</span>
          </h2>
          <p className="mt-4 text-muted-foreground md:text-lg">
            Histórias reais de donos de Unidade que recuperaram o controle.
          </p>
        </motion.div>

        <div className="mt-14 grid gap-6 md:grid-cols-3">
          {items.map((t, i) => (
            <motion.div
              key={t.name}
              initial={{ opacity: 0, y: 20 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true, margin: "-60px" }}
              transition={{ duration: 0.5, delay: i * 0.08 }}
              className="rounded-2xl border border-border card-surface p-7"
            >
              <div className="mb-4 flex gap-0.5">
                {Array.from({ length: 5 }).map((_, j) => (
                  <Star key={j} className="h-4 w-4 fill-primary text-primary" />
                ))}
              </div>
              <p className="text-sm italic leading-relaxed text-foreground/90">"{t.quote}"</p>
              <div className="mt-6 border-t border-border pt-4">
                <div className="text-sm font-bold">{t.name}</div>
                <div className="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
                  {t.role}
                </div>
              </div>
            </motion.div>
          ))}
        </div>
      </div>
    </section>
  );
}
