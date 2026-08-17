import { motion } from "framer-motion";
import { Shield, CreditCard, Smartphone, Zap } from "lucide-react";

const badges = [
  { icon: CreditCard, label: "Pix integrado" },
  { icon: Shield, label: "Conformidade LGPD" },
  { icon: Smartphone, label: "PWA instalável" },
  { icon: Zap, label: "Setup em 5 minutos" },
];

const modalities = ["BJJ", "Muay Thai", "MMA", "Judo", "Karatê", "Boxe"];

export function SocialProof() {
  return (
    <section className="border-y border-border bg-card/30 py-8">
      <div className="mx-auto max-w-7xl px-4 md:px-8">
        <motion.div
          initial={{ opacity: 0 }}
          whileInView={{ opacity: 1 }}
          viewport={{ once: true }}
          transition={{ duration: 0.5 }}
          className="flex flex-col items-center gap-6 md:flex-row md:justify-between"
        >
          <div className="flex flex-wrap items-center justify-center gap-2">
            <span className="text-xs font-medium uppercase tracking-wider text-muted-foreground mr-2">
              Para Unidades de
            </span>
            {modalities.map((m) => (
              <span
                key={m}
                className="rounded-full border border-border bg-secondary px-3 py-1 text-xs font-semibold text-foreground/80"
              >
                {m}
              </span>
            ))}
          </div>

          <div className="flex flex-wrap items-center justify-center gap-4 md:gap-6">
            {badges.map(({ icon: Icon, label }) => (
              <div
                key={label}
                className="flex items-center gap-2 text-xs font-medium text-muted-foreground"
              >
                <Icon className="h-4 w-4 text-primary" />
                {label}
              </div>
            ))}
          </div>
        </motion.div>
      </div>
    </section>
  );
}
