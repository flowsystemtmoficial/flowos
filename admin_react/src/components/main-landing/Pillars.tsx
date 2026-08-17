import { motion } from "framer-motion";
import { BarChart3, Globe, MessageCircle, type LucideIcon } from "lucide-react";

type Pillar = {
  icon: LucideIcon;
  title: string;
  description: string;
  metric: string;
};

const pillars: Pillar[] = [
  {
    icon: MessageCircle,
    title: "Fim da Inadimplência",
    description:
      "Lembretes automáticos via WhatsApp para mensalidades em aberto. Seus alunos pagam no prazo, você para de cobrar pelo grupo.",
    metric: "−40% de atrasos",
  },
  {
    icon: Globe,
    title: "Site Automático",
    description:
      "Seu Unidade online em 5 minutos com editor visual, domínio customizado e landing premium. Vende matrícula 24/7 — sem precisar contratar designer.",
    metric: "Pronto em 5min",
  },
  {
    icon: BarChart3,
    title: "Inteligência em Dados",
    description:
      "Faturamento, churn, ticket médio e crescimento em tempo real. Decisões baseadas em dados, não em achismo.",
    metric: "KPIs em tempo real",
  },
];

export function Pillars() {
  return (
    <section className="relative py-24 md:py-32">
      <div className="mx-auto max-w-7xl px-4 md:px-8">
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, margin: "-80px" }}
          transition={{ duration: 0.5 }}
          className="mx-auto max-w-2xl text-center"
        >
          <div className="mb-4 inline-block rounded-full bg-card/60 px-3 py-1 text-xs font-medium uppercase tracking-wider text-primary">
            Diferenciais
          </div>
          <h2 className="text-3xl font-bold leading-tight md:text-5xl">
            Tudo o que falta no seu Unidade, em{" "}
            <span className="text-gradient-primary">um só lugar.</span>
          </h2>
          <p className="mt-4 text-muted-foreground md:text-lg">
            Pare de juntar planilha, WhatsApp e caderninho. O FitFlow centraliza sua operação
            inteira.
          </p>
        </motion.div>

        <div className="mt-16 grid gap-6 md:grid-cols-3">
          {pillars.map((p, i) => (
            <motion.div
              key={p.title}
              initial={{ opacity: 0, y: 24 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true, margin: "-60px" }}
              transition={{ duration: 0.5, delay: i * 0.08 }}
              className="group relative overflow-hidden rounded-2xl card-surface p-8 transition-all duration-300 hover:-translate-y-1 hover:border-primary/60"
            >
              <div
                className="pointer-events-none absolute inset-x-0 top-0 h-px opacity-0 transition-opacity group-hover:opacity-100"
                style={{
                  background: "linear-gradient(90deg, transparent, var(--primary), transparent)",
                }}
              />
              <div className="mb-6 inline-flex h-12 w-12 items-center justify-center rounded-full bg-primary-soft text-primary transition-colors group-hover:bg-primary group-hover:text-primary-foreground">
                <p.icon className="h-6 w-6" strokeWidth={2} />
              </div>
              <h3 className="text-xl font-bold">{p.title}</h3>
              <p className="mt-3 text-sm leading-relaxed text-muted-foreground">{p.description}</p>
              <div className="mt-6 inline-flex items-center gap-2 rounded-full border border-primary/10 bg-primary-soft px-3 py-1 text-xs font-bold uppercase tracking-wider text-primary">
                {p.metric}
              </div>
            </motion.div>
          ))}
        </div>
      </div>
    </section>
  );
}
