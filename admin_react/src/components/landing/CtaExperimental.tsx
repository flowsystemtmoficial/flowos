import { motion } from "framer-motion";
import { WhatsAppIcon } from "@/components/icons/WhatsAppIcon";
import { Button } from "@/components/ui/button";
import { buildWaMeUrl } from "@/lib/whatsappLink";
import heroImg from "@/assets/landing/hero.jpg";

interface CtaExperimentalProps {
  phone?: string;
  ctName?: string;
}

export function CtaExperimental({ phone, ctName }: CtaExperimentalProps) {
  const handleWhatsAppClick = () => {
    const message = `Olá! Gostaria de agendar minha primeira aula experimental gratuita no ${ctName || "Unidade"}.`;
    const resolvedPhone = phone?.trim() || "559999999999";
    window.open(buildWaMeUrl(resolvedPhone, message), "_blank", "noopener,noreferrer");
  };

  return (
    <section id="cta" className="relative py-24 lg:py-32 overflow-hidden">
      <img
        src={heroImg}
        alt=""
        aria-hidden
        loading="lazy"
        className="absolute inset-0 w-full h-full object-cover opacity-25"
      />
      <div className="absolute inset-0 bg-gradient-to-b from-background via-background/85 to-background" />

      <div className="relative container mx-auto px-6">
        <motion.div
          initial={{ opacity: 0, y: 30 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ duration: 0.6 }}
          className="max-w-3xl mx-auto text-center mb-12"
        >
          <span className="text-xs uppercase tracking-[0.3em] text-primary">Aula experimental</span>
          <h2 className="font-display text-5xl lg:text-7xl mt-3 uppercase leading-none">
            Sua primeira aula é <span className="text-gradient-gold">grátis.</span>
          </h2>
          <p className="mt-6 text-muted-foreground text-lg">
            Sem compromisso. Apareça, treine, sinta a energia. Depois você decide.
          </p>
        </motion.div>

        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ duration: 0.6, delay: 0.15 }}
          className="text-center"
        >
          <Button
            onClick={handleWhatsAppClick}
            size="lg"
            className="h-14 text-base font-semibold shadow-glow bg-[#25D366] hover:bg-[#20BD5A] text-white"
          >
            <WhatsAppIcon className="mr-2 h-5 w-5" />
            Agendar pelo WhatsApp
          </Button>
        </motion.div>
      </div>
    </section>
  );
}
