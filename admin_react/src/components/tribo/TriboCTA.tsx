import { motion } from "framer-motion";
import { Link } from "wouter";
import { ArrowLeft, GraduationCap, Heart, Shield } from "lucide-react";
import { Button } from "@/components/ui/button";
import { getPublicInstructorRegistrationPath, getPublicRegistrationPath } from "@/lib/ct-domain";

const DOORS = [
  {
    icon: GraduationCap,
    title: "Matricular",
    description: "Entre para a tribo e comece a treinar.",
    href: getPublicRegistrationPath(),
    cta: "Quero treinar",
  },
  {
    icon: Shield,
    title: "Ensinar",
    description: "Compartilhe sua experiência como instrutor.",
    href: getPublicInstructorRegistrationPath(),
    cta: "Quero ensinar",
  },
] as const;

export function TriboCTA() {
  return (
    <section className="relative py-16 sm:py-24 lg:py-32 border-t border-border/60 pb-safe-min-lg">
      <div className="container mx-auto px-4 sm:px-6">
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          className="text-center max-w-2xl mx-auto mb-8 sm:mb-12"
        >
          <h2 className="font-display text-3xl sm:text-4xl lg:text-6xl uppercase leading-none">
            Faça parte da <span className="text-gradient-gold">Tribo</span>
          </h2>
          <p className="mt-3 sm:mt-4 text-muted-foreground text-base sm:text-lg">
            Escolha como você quer se conectar com a nossa comunidade.
          </p>
        </motion.div>

        <div className="grid grid-cols-1 md:grid-cols-2 gap-4 sm:gap-6 max-w-3xl mx-auto">
          {DOORS.map((door, i) => (
            <motion.div
              key={door.title}
              initial={{ opacity: 0, y: 24 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true }}
              transition={{ delay: i * 0.1 }}
              className="card-accent-top card-hover-glow rounded-2xl border border-card-border bg-card p-6 sm:p-8 flex flex-col"
            >
              <div className="icon-gradient-orange w-12 h-12 rounded-xl grid place-items-center mb-6">
                <door.icon className="w-6 h-6 text-primary" />
              </div>
              <h3 className="font-display text-2xl uppercase tracking-wider">{door.title}</h3>
              <p className="mt-3 text-sm text-muted-foreground flex-1">{door.description}</p>
              <Button asChild className="mt-6 w-full font-bold uppercase tracking-wider">
                <Link href={door.href}>{door.cta}</Link>
              </Button>
            </motion.div>
          ))}
        </div>

        <div className="text-center mt-12">
          <Button asChild variant="ghost" className="gap-2 text-muted-foreground">
            <Link href="/">
              <ArrowLeft className="w-4 h-4" />
              Voltar ao site
            </Link>
          </Button>
        </div>
      </div>
    </section>
  );
}
