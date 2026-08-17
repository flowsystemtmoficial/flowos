import { motion } from "framer-motion";
import { ArrowRight } from "lucide-react";
import { Button } from "@/components/ui/button";
import { useLocation } from "wouter";
import { getSpecialistWhatsAppHref } from "@/lib/mainLandingPricing";
import { navigateToAppFlutter } from "@/lib/appFlutterUrl";

export function FinalCTA() {
  const [, setLocation] = useLocation();

  const handleSpecialistClick = () => {
    const href = getSpecialistWhatsAppHref();
    if (href) {
      window.open(href, "_blank", "noopener,noreferrer");
      return;
    }
    navigateToAppFlutter("/login");
  };

  return (
    <section className="relative py-24 md:py-32">
      <div className="mx-auto max-w-5xl px-4 md:px-8">
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ duration: 0.6 }}
          className="relative overflow-hidden rounded-3xl card-surface p-10 text-center md:p-16"
        >
          <div
            className="pointer-events-none absolute inset-0 -z-10 opacity-30"
            style={{ background: "var(--gradient-hero)" }}
          />
          <div
            className="pointer-events-none absolute -inset-1 -z-20 rounded-3xl blur-3xl opacity-30"
            style={{ background: "var(--gradient-primary)" }}
          />

          <h2 className="mx-auto max-w-2xl text-3xl font-bold leading-tight md:text-5xl">
            Pronto para levar seu Unidade ao{" "}
            <span className="text-gradient-primary">próximo nível?</span>
          </h2>
          <p className="mx-auto mt-4 max-w-xl text-muted-foreground md:text-lg">
            Planos a partir de R$ 67/mês · 14 dias grátis no Starter e Pro
          </p>

          <div className="mt-8 flex flex-col items-center justify-center gap-3 sm:flex-row">
            <Button
              size="lg"
              className="bg-primary text-black hover:bg-primary-hover btn-glow group h-12 border-0 px-8 text-base font-bold rounded-xl"
              onClick={() => navigateToAppFlutter()}
            >
              Começar Teste Grátis de 14 dias
              <ArrowRight className="ml-2 h-4 w-4 transition-transform group-hover:translate-x-1" />
            </Button>
            <Button
              variant="ghost"
              size="lg"
              className="h-12 bg-secondary text-foreground hover:bg-card rounded-xl font-medium"
              onClick={handleSpecialistClick}
            >
              Falar com especialista
            </Button>
          </div>

          <p className="mt-5 text-xs text-muted-foreground">
            Sem cartão no trial · Starter e Pro sem fidelidade · White-label com contrato de 12
            meses
          </p>
        </motion.div>
      </div>
    </section>
  );
}
