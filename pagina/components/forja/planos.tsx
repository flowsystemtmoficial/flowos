import { motion } from "motion/react";
import { Check } from "lucide-react";

import { SectionTitle } from "@/components/aceternity/text-effects";
import { cn } from "@/lib/utils";

const plans = [
  {
    name: "Base",
    price: "119",
    tag: "Para começar",
    features: ["Musculação livre", "Avaliação física inicial", "App de treino", "Horário comercial"],
  },
  {
    name: "Forja",
    price: "189",
    tag: "Mais escolhido",
    featured: true,
    features: [
      "Acesso total 24h",
      "Todas as modalidades",
      "Periodização individual",
      "Reavaliação a cada 8 semanas",
      "Acompanhamento nutricional",
    ],
  },
  {
    name: "Elite",
    price: "329",
    tag: "Alta performance",
    features: [
      "Tudo do plano Forja",
      "2 sessões personal / semana",
      "Fisioterapia preventiva",
      "Sauna e recovery ilimitado",
    ],
  },
];

export function Planos() {
  return (
    <section id="planos" className="relative py-24 lg:py-32">
      <div className="mx-auto max-w-7xl px-5 lg:px-10">
        <SectionTitle kicker="Planos" title="Sem taxa. Sem letra miúda." />

        <div className="mt-16 grid gap-6 lg:grid-cols-3">
          {plans.map((plan, i) => (
            <motion.div
              key={plan.name}
              initial={{ opacity: 0, y: 70 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true, margin: "-60px" }}
              transition={{ duration: 0.7, delay: i * 0.12, ease: [0.16, 1, 0.3, 1] }}
              whileHover={{ y: -10 }}
              className={cn(
                "relative flex flex-col border p-8",
                plan.featured
                  ? "border-primary bg-surface-strong lg:-mt-6 lg:pb-14"
                  : "border-border bg-surface",
              )}
              style={{ boxShadow: plan.featured ? "var(--glow-primary)" : "none" }}
            >
              {plan.featured ? (
                <span className="absolute -top-3 left-8 bg-primary px-3 py-1 text-[0.6rem] font-bold tracking-[0.2em] text-primary-foreground uppercase">
                  {plan.tag}
                </span>
              ) : (
                <span className="text-[0.6rem] font-bold tracking-[0.25em] text-muted-foreground uppercase">
                  {plan.tag}
                </span>
              )}

              <h3 className="mt-4 font-display text-4xl">{plan.name}</h3>
              <p className="mt-4 flex items-end gap-1">
                <span className="text-sm text-muted-foreground">R$</span>
                <span className="font-display text-6xl leading-none text-primary">
                  {plan.price}
                </span>
                <span className="mb-1 text-sm text-muted-foreground">/mês</span>
              </p>

              <ul className="mt-8 flex-1 space-y-3">
                {plan.features.map((feature) => (
                  <li key={feature} className="flex items-start gap-3 text-sm">
                    <Check className="mt-0.5 size-4 shrink-0 text-primary" />
                    <span className="text-muted-foreground">{feature}</span>
                  </li>
                ))}
              </ul>

              <a
                href="#contato"
                className={cn(
                  "mt-8 block py-4 text-center text-xs font-bold tracking-[0.2em] uppercase transition-transform hover:scale-[1.03]",
                  plan.featured
                    ? "bg-primary text-primary-foreground"
                    : "border border-border hover:border-primary hover:text-primary",
                )}
              >
                Quero esse
              </a>
            </motion.div>
          ))}
        </div>
      </div>
    </section>
  );
}
