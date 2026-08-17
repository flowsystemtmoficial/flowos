import { motion } from "framer-motion";
import { ArrowRight, CreditCard, Globe, UserPlus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { useLocation } from "wouter";

const steps = [
  {
    step: "01",
    icon: UserPlus,
    title: "Crie sua conta",
    description: "Cadastro em 5 minutos. Sem cartão de crédito, 14 dias grátis.",
  },
  {
    step: "02",
    icon: CreditCard,
    title: "Configure planos e pagamentos",
    description: "Defina mensalidades, turmas, modalidades e configure o Pix nos planos.",
  },
  {
    step: "03",
    icon: Globe,
    title: "Publique e venda matrículas",
    description: "Seu site vai ao ar automaticamente. Compartilhe o link de matrícula.",
  },
];

export function HowItWorks() {
  const [, setLocation] = useLocation();

  return (
    <section id="como-funciona" className="relative py-24 md:py-32 bg-card/20">
      <div className="mx-auto max-w-7xl px-4 md:px-8">
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ duration: 0.5 }}
          className="mx-auto max-w-2xl text-center"
        >
          <div className="mb-4 inline-block rounded-full bg-primary-soft px-3 py-1 text-xs font-bold uppercase tracking-wider text-primary">
            Como funciona
          </div>
          <h2 className="text-3xl font-bold md:text-5xl">
            Do cadastro ao ar em <span className="text-gradient-primary">3 passos.</span>
          </h2>
          <p className="mt-4 text-muted-foreground md:text-lg">
            Onboarding guiado — você não fica perdido no meio do caminho.
          </p>
        </motion.div>

        <div className="mt-14 grid gap-8 md:grid-cols-3">
          {steps.map((s, i) => (
            <motion.div
              key={s.step}
              initial={{ opacity: 0, y: 24 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true, margin: "-60px" }}
              transition={{ duration: 0.5, delay: i * 0.1 }}
              className="relative rounded-2xl card-surface p-8"
            >
              <div className="mb-4 text-4xl font-extrabold text-primary/20">{s.step}</div>
              <div className="mb-4 inline-flex h-11 w-11 items-center justify-center rounded-xl bg-primary-soft text-primary">
                <s.icon className="h-5 w-5" />
              </div>
              <h3 className="text-lg font-bold">{s.title}</h3>
              <p className="mt-2 text-sm leading-relaxed text-muted-foreground">{s.description}</p>
            </motion.div>
          ))}
        </div>

        <motion.div
          initial={{ opacity: 0, y: 16 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ duration: 0.5, delay: 0.3 }}
          className="mt-12 text-center"
        >
          <Button
            size="lg"
            className="bg-primary text-black hover:bg-primary-hover btn-glow group h-12 border-0 px-7 font-bold rounded-xl"
            onClick={() => setLocation("/login")}
          >
            Começar agora — é grátis
            <ArrowRight className="ml-2 h-4 w-4 transition-transform group-hover:translate-x-1" />
          </Button>
        </motion.div>
      </div>
    </section>
  );
}
